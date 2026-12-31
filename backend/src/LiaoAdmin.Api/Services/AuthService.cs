using System.Security.Cryptography;
using System.Text;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Data;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record AuthCallbackResult(string Status, string? ErrorCode, string? ErrorMessage, string? DisplayName);

public interface IAuthService
{
    Task<AuthStartResponse> StartAsync(string platform, string? ip, CancellationToken cancellationToken = default);
    Task<AuthCallbackResult> HandleCallbackAsync(string? code, string? state, CancellationToken cancellationToken = default);
    Task<AuthPollResponse> PollAsync(string flowId, string? ip, CancellationToken cancellationToken = default);
}

public sealed class AuthService : IAuthService
{
    private static readonly TimeSpan FlowLifetime = TimeSpan.FromMinutes(10);
    private readonly AppDbContext _db;
    private readonly IDiscordService _discord;
    private readonly ISessionService _sessions;
    private readonly IClock _clock;
    private readonly IOptionsMonitor<DiscordOptions> _discordOptions;
    private readonly ILogger<AuthService> _logger;
    private readonly SemaphoreSlim _pollGate = new(1, 1);

    public AuthService(
        AppDbContext db,
        IDiscordService discord,
        ISessionService sessions,
        IClock clock,
        IOptionsMonitor<DiscordOptions> discordOptions,
        ILogger<AuthService> logger)
    {
        _db = db;
        _discord = discord;
        _sessions = sessions;
        _clock = clock;
        _discordOptions = discordOptions;
        _logger = logger;
    }

    public async Task<AuthStartResponse> StartAsync(string platform, string? ip, CancellationToken cancellationToken = default)
    {
        platform = (platform ?? "").Trim().ToLowerInvariant();
        if (!platform.Equals("windows") && !platform.Equals("android"))
        {
            throw new ApiException(400, "INVALID_PLATFORM", "Platform must be windows or android.");
        }

        var verifier = TokenHelper.RandomToken(64);
        var challenge = Base64Url(SHA256.HashData(Encoding.ASCII.GetBytes(verifier)));
        var state = TokenHelper.RandomToken(32);
        var authUrl = _discord.BuildAuthorizeUrl(state, challenge);

        var now = _clock.UtcNow;
        var expires = now.Add(FlowLifetime);
        var flowId = TokenHelper.RandomToken(32);
        _db.AuthFlows.Add(new AuthFlow
        {
            Id = flowId,
            State = state,
            CodeVerifier = verifier,
            Platform = platform,
            Ip = ip,
            CreatedAtUtc = now,
            ExpiresAtUtc = expires,
            Status = "pending"
        });
        await _db.SaveChangesAsync(cancellationToken);

        try
        {
            var staleBefore = now.AddDays(-1);
            await _db.AuthFlows.Where(x => x.ExpiresAtUtc < staleBefore).ExecuteDeleteAsync(cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogDebug(ex, "Stale auth flow cleanup failed");
        }

        return new AuthStartResponse(flowId, authUrl, expires);
    }

    public async Task<AuthCallbackResult> HandleCallbackAsync(string? code, string? state, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(state))
        {
            return new AuthCallbackResult("error", "OAUTH_STATE_MISSING", "Missing OAuth state.", null);
        }

        var flow = await _db.AuthFlows.FirstOrDefaultAsync(x => x.State == state, cancellationToken);
        if (flow is null)
        {
            return new AuthCallbackResult("error", "OAUTH_STATE_INVALID", "OAuth state is invalid.", null);
        }

        var now = _clock.UtcNow;
        if (flow.CompletedAtUtc is not null || flow.ConsumedAtUtc is not null)
        {
            return new AuthCallbackResult("error", "OAUTH_STATE_USED", "This login request has already been completed.", null);
        }
        if (flow.ExpiresAtUtc <= now)
        {
            flow.Status = "error";
            flow.ErrorCode = "OAUTH_STATE_EXPIRED";
            flow.ErrorMessage = "The login request has expired.";
            flow.CompletedAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);
            return new AuthCallbackResult("error", flow.ErrorCode, flow.ErrorMessage, null);
        }
        if (string.IsNullOrWhiteSpace(code))
        {
            flow.Status = "error";
            flow.ErrorCode = "OAUTH_CODE_MISSING";
            flow.ErrorMessage = "Discord did not return an authorization code.";
            flow.CompletedAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);
            return new AuthCallbackResult("error", flow.ErrorCode, flow.ErrorMessage, null);
        }

        try
        {
            var token = await _discord.ExchangeCodeAsync(code!, flow.CodeVerifier, cancellationToken);
            var user = await _discord.GetCurrentUserAsync(token.AccessToken, cancellationToken);
            var member = await _discord.GetGuildMemberAsync(user.Id, cancellationToken);
            var requiredRole = _discordOptions.CurrentValue.RequiredRoleId;

            flow.AuthorizedDiscordUserId = user.Id;
            flow.Username = user.Username;
            flow.GlobalName = user.GlobalName;
            flow.AvatarHash = user.Avatar;
            flow.GuildNick = member.Nick;
            flow.CompletedAtUtc = now;

            if (!member.IsMember)
            {
                flow.Status = "denied";
                flow.ErrorCode = "NOT_IN_GUILD";
                flow.ErrorMessage = "The Discord account is not a member of the required guild.";
            }
            else if (!member.Roles.Contains(requiredRole, StringComparer.Ordinal))
            {
                flow.Status = "denied";
                flow.ErrorCode = "MISSING_ROLE";
                flow.ErrorMessage = "The Discord account does not have the required role.";
            }
            else
            {
                flow.Status = "authorized";
                flow.ErrorCode = null;
                flow.ErrorMessage = null;
            }
            await _db.SaveChangesAsync(cancellationToken);

            var display = !string.IsNullOrWhiteSpace(member.Nick) ? member.Nick : (!string.IsNullOrWhiteSpace(user.GlobalName) ? user.GlobalName : user.Username);
            return new AuthCallbackResult(flow.Status, flow.ErrorCode, flow.ErrorMessage, display);
        }
        catch (ApiException ex)
        {
            _logger.LogWarning(ex, "OAuth callback failed with {Code}", ex.Code);
            flow.Status = "error";
            flow.ErrorCode = ex.Code;
            flow.ErrorMessage = ex.Message;
            flow.CompletedAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);
            return new AuthCallbackResult("error", flow.ErrorCode, flow.ErrorMessage, null);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "Unexpected OAuth callback failure");
            flow.Status = "error";
            flow.ErrorCode = "OAUTH_CALLBACK_FAILED";
            flow.ErrorMessage = "Discord login failed. Please try again.";
            flow.CompletedAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);
            return new AuthCallbackResult("error", flow.ErrorCode, flow.ErrorMessage, null);
        }
    }

    public async Task<AuthPollResponse> PollAsync(string flowId, string? ip, CancellationToken cancellationToken = default)
    {
        await _pollGate.WaitAsync(cancellationToken);
        try
        {
            var flow = await _db.AuthFlows.FirstOrDefaultAsync(x => x.Id == flowId, cancellationToken);
            if (flow is null)
            {
                throw new ApiException(404, "AUTH_FLOW_NOT_FOUND", "Login request was not found.");
            }
            if (flow.ConsumedAtUtc is not null || flow.Status == "consumed")
            {
                throw new ApiException(409, "AUTH_FLOW_CONSUMED", "Login request has already been completed.");
            }

            var now = _clock.UtcNow;
            if (flow.Status == "pending" && flow.ExpiresAtUtc <= now)
            {
                flow.Status = "error";
                flow.ErrorCode = "AUTH_FLOW_EXPIRED";
                flow.ErrorMessage = "The login request has expired.";
                flow.CompletedAtUtc = now;
                await _db.SaveChangesAsync(cancellationToken);
                return new AuthPollResponse("expired", null, null, null, flow.ErrorCode, flow.ErrorMessage);
            }

            if (flow.Status == "pending")
            {
                return new AuthPollResponse("pending", null, null, null, null, null);
            }

            if (flow.Status == "denied")
            {
                return new AuthPollResponse("denied", null, null, null, flow.ErrorCode ?? "ACCESS_DENIED", flow.ErrorMessage ?? "Access denied.");
            }

            if (flow.Status != "authorized")
            {
                return new AuthPollResponse("error", null, null, null, flow.ErrorCode ?? "OAUTH_ERROR", flow.ErrorMessage ?? "Discord login failed.");
            }

            var discordId = flow.AuthorizedDiscordUserId;
            if (string.IsNullOrWhiteSpace(discordId))
            {
                throw new ApiException(500, "AUTH_FLOW_INVALID", "Login request is missing the Discord user.");
            }

            var user = await _db.Users.FirstOrDefaultAsync(x => x.DiscordId == discordId, cancellationToken);
            if (user is null)
            {
                user = new AdminUser
                {
                    DiscordId = discordId!,
                    Username = flow.Username ?? "",
                    GlobalName = flow.GlobalName,
                    GuildNick = flow.GuildNick,
                    AvatarHash = flow.AvatarHash,
                    CreatedAtUtc = now
                };
                _db.Users.Add(user);
            }
            else
            {
                user.Username = flow.Username ?? user.Username;
                user.GlobalName = flow.GlobalName;
                user.GuildNick = flow.GuildNick;
                user.AvatarHash = flow.AvatarHash;
            }
            user.UpdatedAtUtc = now;
            user.LastLoginAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);

            var (sessionToken, expiresAt) = await _sessions.CreateSessionAsync(user, ip, cancellationToken);
            flow.Status = "consumed";
            flow.ConsumedAtUtc = now;
            await _db.SaveChangesAsync(cancellationToken);

            var display = !string.IsNullOrWhiteSpace(user.GuildNick)
                ? user.GuildNick!
                : (!string.IsNullOrWhiteSpace(user.GlobalName) ? user.GlobalName! : user.Username);
            var isOwner = string.Equals(user.DiscordId, _discordOptions.CurrentValue.OwnerUserId, StringComparison.Ordinal);
            var dto = new UserDto(user.DiscordId, user.Username, display, user.AvatarHash, isOwner, true);
            return new AuthPollResponse("authorized", sessionToken, expiresAt, dto, null, null);
        }
        finally
        {
            _pollGate.Release();
        }
    }

    private static string Base64Url(byte[] bytes)
    {
        return Convert.ToBase64String(bytes).Replace("+", "-").Replace("/", "_").TrimEnd('=');
    }
}
