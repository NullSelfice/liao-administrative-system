using System.Collections.Concurrent;
using System.Globalization;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public interface INapCatService
{
    Task<NapCatServiceDto> GetContainerStatusAsync(CancellationToken cancellationToken = default);
    Task<NapCatServiceDto> StartContainerAsync(CancellationToken cancellationToken = default);
    Task<QqAccountDto> GetQqStatusAsync(CancellationToken cancellationToken = default);
    Task<bool> TryQuickLoginAsync(CancellationToken cancellationToken = default);
    Task<string?> GetQrImageAsync(CancellationToken cancellationToken = default);
    Task<string?> GetLoginErrorAsync(CancellationToken cancellationToken = default);
}

public sealed class NapCatService : INapCatService
{
    private readonly IProcessRunner _processRunner;
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IOptionsMonitor<NapCatOptions> _options;
    private readonly IOptionsMonitor<PathsOptions> _paths;
    private readonly IClock _clock;
    private readonly ILogger<NapCatService> _logger;
    private readonly SemaphoreSlim _authGate = new(1, 1);
    private string? _credential;
    private DateTime _credentialExpiresAtUtc = DateTime.MinValue;

    public NapCatService(
        IProcessRunner processRunner,
        IHttpClientFactory httpClientFactory,
        IOptionsMonitor<NapCatOptions> options,
        IOptionsMonitor<PathsOptions> paths,
        IClock clock,
        ILogger<NapCatService> logger)
    {
        _processRunner = processRunner;
        _httpClientFactory = httpClientFactory;
        _options = options;
        _paths = paths;
        _clock = clock;
        _logger = logger;
    }

    public async Task<NapCatServiceDto> GetContainerStatusAsync(CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var result = await _processRunner.RunAsync(
            o.DockerPath,
            new[] { "inspect", "--format", "{{.Id}}|{{.State.Status}}|{{.State.StartedAt}}", o.ContainerName },
            TimeSpan.FromSeconds(8),
            cancellationToken);

        if (result.ExitCode != 0)
        {
            var status = result.StdErr.Contains("No such", StringComparison.OrdinalIgnoreCase) ? "not_found" : "unknown";
            return new NapCatServiceDto(false, status, null, null);
        }

        var parts = result.StdOut.Trim().Split('|', 3);
        var id = parts.Length > 0 ? NullIfEmpty(parts[0]) : null;
        var state = parts.Length > 1 ? parts[1].Trim() : "unknown";
        DateTime? started = null;
        if (parts.Length > 2 && DateTime.TryParse(parts[2].Trim(), CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out var startedAt))
        {
            started = startedAt;
        }
        return new NapCatServiceDto(string.Equals(state, "running", StringComparison.OrdinalIgnoreCase), state, id, started);
    }

    public async Task<NapCatServiceDto> StartContainerAsync(CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var before = await GetContainerStatusAsync(cancellationToken);
        if (before.Running) return before;

        var result = await _processRunner.RunAsync(o.DockerPath, new[] { "start", o.ContainerName }, TimeSpan.FromSeconds(30), cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("Failed to start napcat: {Err}", result.StdErr);
            throw new ApiException(502, "NAPCAT_START_FAILED", "NapCat service could not be started.");
        }

        for (var i = 0; i < 10; i++)
        {
            await Task.Delay(TimeSpan.FromMilliseconds(700), cancellationToken);
            var status = await GetContainerStatusAsync(cancellationToken);
            if (status.Running) return status;
        }
        return await GetContainerStatusAsync(cancellationToken);
    }

    public async Task<QqAccountDto> GetQqStatusAsync(CancellationToken cancellationToken = default)
    {
        try
        {
            var status = await CallWebUiAsync("QQLogin/CheckLoginStatus", new { }, cancellationToken);
            var data = status.ValueKind == JsonValueKind.Object && status.TryGetProperty("data", out var d) ? d : default;
            if (data.ValueKind != JsonValueKind.Object)
            {
                return new QqAccountDto(false, false, true, null, null, "NAPCAT_INVALID_RESPONSE");
            }
            var isLogin = data.TryGetProperty("isLogin", out var il) && il.ValueKind == JsonValueKind.True;
            var isOffline = data.TryGetProperty("isOffline", out var off) && off.ValueKind == JsonValueKind.True;
            var loginError = data.TryGetProperty("loginError", out var le) && le.ValueKind == JsonValueKind.String ? le.GetString() : null;

            string? nickname = null;
            string? uin = null;
            if (isLogin && !isOffline)
            {
                try
                {
                    var info = await CallWebUiAsync("QQLogin/GetQQLoginInfo", new { }, cancellationToken);
                    if (info.ValueKind == JsonValueKind.Object && info.TryGetProperty("data", out var infoData) && infoData.ValueKind == JsonValueKind.Object)
                    {
                        if (infoData.TryGetProperty("nick", out var nick) && nick.ValueKind == JsonValueKind.String) nickname = nick.GetString();
                        if (infoData.TryGetProperty("uin", out var uinEl) && uinEl.ValueKind == JsonValueKind.String) uin = uinEl.GetString();
                        if (infoData.TryGetProperty("online", out var onlineEl) && onlineEl.ValueKind == JsonValueKind.False && isLogin)
                        {
                            isOffline = true;
                        }
                    }
                }
                catch (Exception ex) when (ex is not OperationCanceledException)
                {
                    _logger.LogDebug(ex, "Unable to read NapCat login info");
                }
            }
            return new QqAccountDto(isLogin && !isOffline, isLogin, isOffline, nickname, uin, NullIfEmpty(loginError));
        }
        catch (ApiException ex)
        {
            return new QqAccountDto(false, false, true, null, null, ex.Code);
        }
    }

    public async Task<bool> TryQuickLoginAsync(CancellationToken cancellationToken = default)
    {
        var container = await GetContainerStatusAsync(cancellationToken);
        if (!container.Running)
        {
            throw new ApiException(409, "NAPCAT_NOT_RUNNING", "NapCat service is not running. Start NapCat first.");
        }

        var current = await GetQqStatusAsync(cancellationToken);
        if (current.Online) return true;

        var o = _options.CurrentValue;
        var result = await _processRunner.RunAsync(o.DockerPath, new[] { "restart", o.ContainerName }, TimeSpan.FromSeconds(40), cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("Failed to restart napcat for quick login: {Err}", result.StdErr);
            throw new ApiException(502, "QQ_LOGIN_ATTEMPT_FAILED", "NapCat could not be restarted to attempt QQ login.");
        }

        var deadline = _clock.UtcNow.AddSeconds(Math.Max(10, o.LoginTimeoutSeconds));
        while (_clock.UtcNow < deadline)
        {
            await Task.Delay(TimeSpan.FromSeconds(2), cancellationToken);
            var status = await GetQqStatusAsync(cancellationToken);
            if (status.Online) return true;
        }
        return false;
    }

    public async Task<string?> GetQrImageAsync(CancellationToken cancellationToken = default)
    {
        var data = await CallWebUiDataAsync("QQLogin/CheckLoginStatus", new { }, cancellationToken);
        if (data is null) return null;
        var dataEl = data.Value;
        if (!dataEl.TryGetProperty("qrcodeurl", out var qr) || qr.ValueKind != JsonValueKind.String) return null;
        var raw = qr.GetString();
        if (string.IsNullOrWhiteSpace(raw)) return null;
        if (raw.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return raw;

        if (Uri.TryCreate(raw, UriKind.Absolute, out var uri) && (uri.Scheme == Uri.UriSchemeHttp || uri.Scheme == Uri.UriSchemeHttps))
        {
            try
            {
                var client = _httpClientFactory.CreateClient("napcat");
                var bytes = await client.GetByteArrayAsync(uri, cancellationToken);
                var contentType = "image/png";
                if (raw.Contains(".jpg", StringComparison.OrdinalIgnoreCase) || raw.Contains(".jpeg", StringComparison.OrdinalIgnoreCase)) contentType = "image/jpeg";
                return $"data:{contentType};base64,{Convert.ToBase64String(bytes)}";
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                _logger.LogDebug(ex, "Failed to fetch NapCat QR image");
            }
        }
        return raw;
    }

    public async Task<string?> GetLoginErrorAsync(CancellationToken cancellationToken = default)
    {
        var data = await CallWebUiDataAsync("QQLogin/CheckLoginStatus", new { }, cancellationToken);
        if (data is null) return null;
        var dataEl = data.Value;
        if (dataEl.TryGetProperty("loginError", out var le) && le.ValueKind == JsonValueKind.String)
        {
            return NullIfEmpty(le.GetString());
        }
        return null;
    }

    private async Task<JsonElement> CallWebUiAsync(string path, object body, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        var client = _httpClientFactory.CreateClient("napcat");
        for (var attempt = 0; attempt < 2; attempt++)
        {
            var credential = await GetCredentialAsync(attempt == 1, cancellationToken);
            using var request = new HttpRequestMessage(HttpMethod.Post, $"{o.BaseUrl.TrimEnd('/')}/api/{path}")
            {
                Content = new StringContent(JsonSerializer.Serialize(body), Encoding.UTF8, "application/json")
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", credential);
            request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
            var response = await client.SendAsync(request, cancellationToken);
            var text = await response.Content.ReadAsStringAsync(cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                if (attempt == 0 && (int)response.StatusCode == 401) continue;
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI request failed.");
            }
            using var doc = JsonDocument.Parse(text);
            var root = doc.RootElement;
            if (root.TryGetProperty("code", out var code) && code.ValueKind == JsonValueKind.Number && code.GetInt32() != 0)
            {
                if (attempt == 0 && code.GetInt32() == -1)
                {
                    await Task.Delay(100, cancellationToken);
                    continue;
                }
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI returned an error.");
            }
            return root.Clone();
        }
        throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI authentication failed.");
    }

    private async Task<JsonElement?> CallWebUiDataAsync(string path, object body, CancellationToken cancellationToken)
    {
        var root = await CallWebUiAsync(path, body, cancellationToken);
        if (root.ValueKind == JsonValueKind.Object && root.TryGetProperty("data", out var data) && data.ValueKind == JsonValueKind.Object)
        {
            return data;
        }
        return null;
    }

    private async Task<string> GetCredentialAsync(bool forceRefresh, CancellationToken cancellationToken)
    {
        if (!forceRefresh && _credential is not null && _credentialExpiresAtUtc > _clock.UtcNow) return _credential;

        await _authGate.WaitAsync(cancellationToken);
        try
        {
            if (!forceRefresh && _credential is not null && _credentialExpiresAtUtc > _clock.UtcNow) return _credential;
            var tokenFile = _paths.CurrentValue.NapCatWebUiTokenFile;
            if (string.IsNullOrWhiteSpace(tokenFile) || !File.Exists(tokenFile))
            {
                throw new ApiException(502, "NAPCAT_WEBUI_NOT_CONFIGURED", "NapCat WebUI token file was not found.");
            }
            string token;
            try
            {
                using var doc = JsonDocument.Parse(await File.ReadAllTextAsync(tokenFile, cancellationToken));
                token = doc.RootElement.TryGetProperty("token", out var t) ? t.GetString() ?? "" : "";
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                throw new ApiException(502, "NAPCAT_WEBUI_NOT_CONFIGURED", "NapCat WebUI token file could not be parsed.", ex.Message);
            }
            if (token.Length == 0) throw new ApiException(502, "NAPCAT_WEBUI_NOT_CONFIGURED", "NapCat WebUI token is empty.");

            var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token + ".napcat"))).ToLowerInvariant();
            var o = _options.CurrentValue;
            var client = _httpClientFactory.CreateClient("napcat");
            using var request = new HttpRequestMessage(HttpMethod.Post, $"{o.BaseUrl.TrimEnd('/')}/api/auth/login")
            {
                Content = new StringContent(JsonSerializer.Serialize(new { hash }), Encoding.UTF8, "application/json")
            };
            request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
            var response = await client.SendAsync(request, cancellationToken);
            var text = await response.Content.ReadAsStringAsync(cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI authentication failed.");
            }
            try
            {
                using var doc = JsonDocument.Parse(text);
                var root = doc.RootElement;
                if (root.TryGetProperty("code", out var code) && code.GetInt32() != 0) throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI rejected the token.");
                var credential = root.TryGetProperty("data", out var d) && d.TryGetProperty("Credential", out var c) ? c.GetString() : null;
                if (string.IsNullOrWhiteSpace(credential)) throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI did not return a credential.");
                _credential = credential;
                _credentialExpiresAtUtc = _clock.UtcNow.AddMinutes(20);
                return credential!;
            }
            catch (ApiException) { throw; }
            catch (Exception)
            {
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI returned an invalid response.");
            }
        }
        finally
        {
            _authGate.Release();
        }
    }

    private static string? NullIfEmpty(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
