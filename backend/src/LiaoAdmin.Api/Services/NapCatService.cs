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
    Task<QrTicketStatusDto> GetQrStatusAsync(CancellationToken cancellationToken = default);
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
    private DateTime _authBackoffUntilUtc = DateTime.MinValue;
    private sealed record WebUiResponse(int Code, string Message, JsonElement Root);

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
        var account = (o.Account ?? "").Trim();
        if (account.Length == 0)
        {
            throw new ApiException(500, "NAPCAT_ACCOUNT_NOT_CONFIGURED", "NapCat account is not configured.");
        }

        // Use NapCat's own quick-login request. Restarting the container on every
        // attempt drops the OneBot WebSocket and can leave QQ in a half-logged-in
        // state (getQQLoginStatus()==true while core.selfInfo.online==false).
        var response = await PostWebUiAsync("QQLogin/SetQuickLogin", new { uin = account }, cancellationToken);
        if (response.Code != 0)
        {
            _logger.LogWarning("NapCat quick login request failed: {Message}", response.Message);
            return false;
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

    public async Task<QrTicketStatusDto> GetQrStatusAsync(CancellationToken cancellationToken = default)
    {
        var check = await PostWebUiAsync("QQLogin/CheckLoginStatus", new { }, cancellationToken);
        if (check.Code != 0)
        {
            throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat login status request failed: " + check.Message);
        }
        var data = GetDataElement(check.Root);
        if (data is null) return new QrTicketStatusDto("error", null, "NAPCAT_INVALID_RESPONSE");

        var isLogin = ReadBool(data.Value, "isLogin");
        var isOffline = ReadBool(data.Value, "isOffline");
        string? raw = ReadString(data.Value, "qrcodeurl");
        string? message = NullIfEmpty(ReadString(data.Value, "loginError"));
        if (isLogin && !isOffline) return new QrTicketStatusDto("success", null, null);

        // NapCat keeps the last QR URL cached even after it expires. A non-empty
        // qrcodeurl therefore does NOT mean the QR is usable: trust loginError
        // and force RefreshQRcode when it says expired/invalid, discarding the
        // stale link instead of rendering it again forever.
        if (string.IsNullOrWhiteSpace(raw) || IsQrExpired(message))
        {
            raw = null;
            var refresh = await PostWebUiAsync("QQLogin/RefreshQRcode", new { }, cancellationToken);
            if (refresh.Code == 0)
            {
                // NapCat fetches the login QR from Tencent asynchronously; observed
                // to take ~2-3 seconds. Poll briefly so we don't refresh it again on
                // the next page poll before it has been generated.
                for (var i = 0; i < 10; i++)
                {
                    await Task.Delay(500, cancellationToken);
                    var second = await PostWebUiAsync("QQLogin/CheckLoginStatus", new { }, cancellationToken);
                    if (second.Code != 0) continue;
                    var secondData = GetDataElement(second.Root);
                    if (secondData is null) continue;
                    isLogin = ReadBool(secondData.Value, "isLogin");
                    isOffline = ReadBool(secondData.Value, "isOffline");
                    if (isLogin && !isOffline) return new QrTicketStatusDto("success", null, null);
                    var candidate = ReadString(secondData.Value, "qrcodeurl");
                    var candidateError = NullIfEmpty(ReadString(secondData.Value, "loginError"));
                    if (!string.IsNullOrWhiteSpace(candidate) && !IsQrExpired(candidateError))
                    {
                        raw = candidate;
                        message = candidateError;
                        break;
                    }
                    message = candidateError ?? message;
                }
                if (string.IsNullOrWhiteSpace(raw))
                {
                    var qr = await PostWebUiAsync("QQLogin/GetQQLoginQrcode", new { }, cancellationToken);
                    if (qr.Code == 0)
                    {
                        var qrData = GetDataElement(qr.Root);
                        var freshQr = qrData is not null ? ReadString(qrData.Value, "qrcode") : null;
                        if (!string.IsNullOrWhiteSpace(freshQr))
                        {
                            raw = freshQr;
                            message = null;
                        }
                    }
                    else if (message is null || IsQrExpired(message))
                    {
                        message = "NAPCAT_QR_REFRESH_FAILED";
                    }
                }
            }
            else
            {
                message = refresh.Message.Contains("QQ Is Logined", StringComparison.OrdinalIgnoreCase)
                    ? "NAPCAT_LOGIN_STATE_STUCK"
                    : refresh.Message;
            }
        }

        var image = NormalizeQrImageAsync(raw);
        if (!string.IsNullOrWhiteSpace(image))
        {
            return new QrTicketStatusDto("pending", image, message);
        }
        var status = message is not null ? "error" : "pending";
        return new QrTicketStatusDto(status, null, message);
    }

    private string? NormalizeQrImageAsync(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return null;
        if (raw.StartsWith("data:", StringComparison.OrdinalIgnoreCase)) return raw;

        // NapCat's qrcodeurl is the CONTENT to encode (a https://txz.qq.com/...
        // login link), not an image URL. Render it as a QR PNG ourselves.
        try
        {
            using var generator = new QRCoder.QRCodeGenerator();
            using var data = generator.CreateQrCode(raw, QRCoder.QRCodeGenerator.ECCLevel.M);
            using var png = new QRCoder.PngByteQRCode(data);
            var bytes = png.GetGraphic(10);
            return "data:image/png;base64," + Convert.ToBase64String(bytes);
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "Failed to render NapCat QR code");
            return null;
        }
    }

    private async Task<JsonElement> CallWebUiAsync(string path, object body, CancellationToken cancellationToken)
    {
        var response = await PostWebUiAsync(path, body, cancellationToken);
        if (response.Code != 0)
        {
            throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI returned an error: " + response.Message);
        }
        return response.Root;
    }

    private async Task<WebUiResponse> PostWebUiAsync(string path, object body, CancellationToken cancellationToken)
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
            var root = doc.RootElement.Clone();
            var code = root.TryGetProperty("code", out var codeEl) && codeEl.ValueKind == JsonValueKind.Number ? codeEl.GetInt32() : 0;
            var message = root.TryGetProperty("message", out var messageEl) && messageEl.ValueKind == JsonValueKind.String ? messageEl.GetString() ?? "" : "";
            if (code == -1 && attempt == 0 && message.Contains("Unauthorized", StringComparison.OrdinalIgnoreCase))
            {
                await Task.Delay(100, cancellationToken);
                continue;
            }
            return new WebUiResponse(code, message, root);
        }
        throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI authentication failed.");
    }

    private async Task<JsonElement?> CallWebUiDataAsync(string path, object body, CancellationToken cancellationToken)
    {
        var root = await CallWebUiAsync(path, body, cancellationToken);
        return GetDataElement(root)?.Clone();
    }

    private static JsonElement? GetDataElement(JsonElement root)
    {
        if (root.ValueKind == JsonValueKind.Object && root.TryGetProperty("data", out var data) && data.ValueKind == JsonValueKind.Object)
        {
            return data;
        }
        return null;
    }

    private static string? ReadString(JsonElement element, string name)
        => element.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    private static bool ReadBool(JsonElement element, string name)
        => element.TryGetProperty(name, out var value) && value.ValueKind == JsonValueKind.True;

    private static bool IsQrExpired(string? loginError)
        => !string.IsNullOrWhiteSpace(loginError)
           && (loginError.Contains("过期", StringComparison.Ordinal) || loginError.Contains("失效", StringComparison.Ordinal));

    private async Task<string> GetCredentialAsync(bool forceRefresh, CancellationToken cancellationToken)
    {
        if (!forceRefresh && _credential is not null && _credentialExpiresAtUtc > _clock.UtcNow) return _credential;

        await _authGate.WaitAsync(cancellationToken);
        var failed = false;
        try
        {
            if (!forceRefresh && _credential is not null && _credentialExpiresAtUtc > _clock.UtcNow) return _credential;
            if (_clock.UtcNow < _authBackoffUntilUtc)
            {
                throw new ApiException(502, "NAPCAT_AUTH_BACKOFF", "NapCat WebUI authentication is cooling down.");
            }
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
                failed = true;
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI authentication failed.");
            }
            try
            {
                using var doc = JsonDocument.Parse(text);
                var root = doc.RootElement;
                var code = root.TryGetProperty("code", out var codeEl) && codeEl.ValueKind == JsonValueKind.Number ? codeEl.GetInt32() : 0;
                var message = root.TryGetProperty("message", out var msgEl) && msgEl.ValueKind == JsonValueKind.String ? msgEl.GetString() ?? "" : "";
                if (code != 0)
                {
                    failed = true;
                    throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI rejected the token: " + message);
                }
                var credential = root.TryGetProperty("data", out var d) && d.TryGetProperty("Credential", out var c) ? c.GetString() : null;
                if (string.IsNullOrWhiteSpace(credential))
                {
                    failed = true;
                    throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI did not return a credential.");
                }
                _credential = credential;
                _credentialExpiresAtUtc = _clock.UtcNow.AddMinutes(20);
                _authBackoffUntilUtc = DateTime.MinValue;
                return credential!;
            }
            catch (ApiException) { throw; }
            catch (Exception)
            {
                failed = true;
                throw new ApiException(502, "NAPCAT_UNAVAILABLE", "NapCat WebUI returned an invalid response.");
            }
        }
        finally
        {
            if (failed) _authBackoffUntilUtc = _clock.UtcNow.AddSeconds(20);
            _authGate.Release();
        }
    }

    private static string? NullIfEmpty(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
