using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record DiscordOAuthUser(string Id, string Username, string? GlobalName, string? Avatar);
public sealed record DiscordTokenResult(string AccessToken, string TokenType, long ExpiresIn);
public sealed record DiscordGuildMember(bool IsMember, string? Nick, IReadOnlyList<string> Roles);

public interface IDiscordService
{
    string BuildAuthorizeUrl(string state, string codeChallenge);
    Task<DiscordTokenResult> ExchangeCodeAsync(string code, string codeVerifier, CancellationToken cancellationToken);
    Task<DiscordOAuthUser> GetCurrentUserAsync(string accessToken, CancellationToken cancellationToken);
    Task<DiscordGuildMember> GetGuildMemberAsync(string userId, CancellationToken cancellationToken);
}

public sealed class DiscordService : IDiscordService
{
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IOptionsMonitor<DiscordOptions> _options;
    private readonly ILogger<DiscordService> _logger;

    public DiscordService(IHttpClientFactory httpClientFactory, IOptionsMonitor<DiscordOptions> options, ILogger<DiscordService> logger)
    {
        _httpClientFactory = httpClientFactory;
        _options = options;
        _logger = logger;
    }

    public string BuildAuthorizeUrl(string state, string codeChallenge)
    {
        var o = _options.CurrentValue;
        if (string.IsNullOrWhiteSpace(o.ClientId)) throw new ApiException(500, "OAUTH_NOT_CONFIGURED", "Discord OAuth client id is not configured.");
        if (string.IsNullOrWhiteSpace(o.RedirectUri)) throw new ApiException(500, "OAUTH_NOT_CONFIGURED", "Discord OAuth redirect uri is not configured.");

        var query = new Dictionary<string, string>
        {
            ["response_type"] = "code",
            ["client_id"] = o.ClientId,
            ["scope"] = string.IsNullOrWhiteSpace(o.Scope) ? "identify" : o.Scope,
            ["redirect_uri"] = o.RedirectUri,
            ["state"] = state,
            ["code_challenge"] = codeChallenge,
            ["code_challenge_method"] = "S256"
        };
        var queryString = string.Join("&", query.Select(kv => $"{Uri.EscapeDataString(kv.Key)}={Uri.EscapeDataString(kv.Value)}"));
        return o.AuthorizeUrl.TrimEnd('?') + "?" + queryString;
    }

    public async Task<DiscordTokenResult> ExchangeCodeAsync(string code, string codeVerifier, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        var form = new Dictionary<string, string>
        {
            ["client_id"] = o.ClientId,
            ["grant_type"] = "authorization_code",
            ["code"] = code,
            ["redirect_uri"] = o.RedirectUri,
            ["code_verifier"] = codeVerifier
        };
        if (!string.IsNullOrWhiteSpace(o.ClientSecret)) form["client_secret"] = o.ClientSecret;

        using var request = new HttpRequestMessage(HttpMethod.Post, $"{o.ApiBase.TrimEnd('/')}/oauth2/token")
        {
            Content = new FormUrlEncodedContent(form)
        };
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.UserAgent.ParseAdd("LiaoAdministrativeSystem/1.0");

        var client = _httpClientFactory.CreateClient("discord");
        var response = await client.SendAsync(request, cancellationToken);
        var body = await response.Content.ReadAsStringAsync(cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            _logger.LogWarning("Discord token exchange failed: {Status} {Body}", (int)response.StatusCode, Truncate(body, 500));
            throw new ApiException(502, "DISCORD_OAUTH_FAILED", "Discord authorization code exchange failed.");
        }

        try
        {
            using var doc = JsonDocument.Parse(body);
            var root = doc.RootElement;
            var access = root.TryGetProperty("access_token", out var at) ? at.GetString() : null;
            var tokenType = root.TryGetProperty("token_type", out var tt) ? tt.GetString() ?? "Bearer" : "Bearer";
            long expires = root.TryGetProperty("expires_in", out var ei) && ei.TryGetInt64(out var ev) ? ev : 0;
            if (string.IsNullOrWhiteSpace(access)) throw new JsonException("Missing access_token");
            return new DiscordTokenResult(access!, tokenType, expires);
        }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException)
        {
            _logger.LogWarning(ex, "Discord token response was not valid JSON");
            throw new ApiException(502, "DISCORD_OAUTH_FAILED", "Discord returned an invalid token response.");
        }
    }

    public async Task<DiscordOAuthUser> GetCurrentUserAsync(string accessToken, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        using var request = new HttpRequestMessage(HttpMethod.Get, $"{o.ApiBase.TrimEnd('/')}/users/@me");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.UserAgent.ParseAdd("LiaoAdministrativeSystem/1.0");

        var client = _httpClientFactory.CreateClient("discord");
        var response = await client.SendAsync(request, cancellationToken);
        var body = await response.Content.ReadAsStringAsync(cancellationToken);
        if (response.StatusCode == HttpStatusCode.Unauthorized)
        {
            throw new ApiException(502, "DISCORD_OAUTH_FAILED", "Discord rejected the OAuth token.");
        }
        if (!response.IsSuccessStatusCode)
        {
            _logger.LogWarning("Discord /users/@me failed: {Status} {Body}", (int)response.StatusCode, Truncate(body, 500));
            throw new ApiException(502, "DISCORD_API_ERROR", "Unable to read the Discord user profile.");
        }

        try
        {
            using var doc = JsonDocument.Parse(body);
            var root = doc.RootElement;
            var id = root.GetProperty("id").GetString() ?? "";
            var username = root.GetProperty("username").GetString() ?? "";
            var globalName = root.TryGetProperty("global_name", out var gn) && gn.ValueKind == JsonValueKind.String ? gn.GetString() : null;
            var avatar = root.TryGetProperty("avatar", out var av) && av.ValueKind == JsonValueKind.String ? av.GetString() : null;
            if (id.Length == 0 || username.Length == 0) throw new JsonException("Missing user identity fields");
            return new DiscordOAuthUser(id, username, globalName, avatar);
        }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException)
        {
            _logger.LogWarning(ex, "Discord user response was invalid");
            throw new ApiException(502, "DISCORD_API_ERROR", "Discord returned an invalid user profile.");
        }
    }

    public async Task<DiscordGuildMember> GetGuildMemberAsync(string userId, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        if (string.IsNullOrWhiteSpace(o.BotToken))
        {
            throw new ApiException(500, "DISCORD_BOT_NOT_CONFIGURED", "Discord bot token is not configured.");
        }

        using var request = new HttpRequestMessage(HttpMethod.Get, $"{o.ApiBase.TrimEnd('/')}/guilds/{Uri.EscapeDataString(o.GuildId)}/members/{Uri.EscapeDataString(userId)}");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bot", o.BotToken);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.UserAgent.ParseAdd("LiaoAdministrativeSystem/1.0");

        var client = _httpClientFactory.CreateClient("discord");
        var response = await client.SendAsync(request, cancellationToken);
        var body = await response.Content.ReadAsStringAsync(cancellationToken);
        if (response.StatusCode == HttpStatusCode.NotFound)
        {
            return new DiscordGuildMember(false, null, Array.Empty<string>());
        }
        if (!response.IsSuccessStatusCode)
        {
            _logger.LogWarning("Discord guild member lookup failed: {Status} {Body}", (int)response.StatusCode, Truncate(body, 500));
            throw new ApiException(502, "DISCORD_API_ERROR", "Unable to check Discord guild membership.");
        }

        try
        {
            using var doc = JsonDocument.Parse(body);
            var root = doc.RootElement;
            var nick = root.TryGetProperty("nick", out var nk) && nk.ValueKind == JsonValueKind.String ? nk.GetString() : null;
            var roles = new List<string>();
            if (root.TryGetProperty("roles", out var rs) && rs.ValueKind == JsonValueKind.Array)
            {
                foreach (var role in rs.EnumerateArray())
                {
                    var value = role.GetString();
                    if (!string.IsNullOrWhiteSpace(value)) roles.Add(value!);
                }
            }
            return new DiscordGuildMember(true, nick, roles);
        }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException)
        {
            _logger.LogWarning(ex, "Discord guild member response was invalid");
            throw new ApiException(502, "DISCORD_API_ERROR", "Discord returned an invalid guild member.");
        }
    }

    private static string Truncate(string value, int max) => value.Length <= max ? value : value[..max];
}
