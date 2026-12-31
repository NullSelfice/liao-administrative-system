using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.RegularExpressions;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public interface IUpdateService
{
    Task<UpdateCheckDto> CheckAsync(string currentVersion, string platform, CancellationToken cancellationToken = default);
}

public sealed class UpdateService : IUpdateService
{
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IOptionsMonitor<UpdateOptions> _options;
    private readonly ILogger<UpdateService> _logger;

    public UpdateService(IHttpClientFactory httpClientFactory, IOptionsMonitor<UpdateOptions> options, ILogger<UpdateService> logger)
    {
        _httpClientFactory = httpClientFactory;
        _options = options;
        _logger = logger;
    }

    public async Task<UpdateCheckDto> CheckAsync(string currentVersion, string platform, CancellationToken cancellationToken = default)
    {
        platform = (platform ?? "").Trim().ToLowerInvariant();
        if (platform != "windows" && platform != "android")
        {
            throw new ApiException(400, "INVALID_PLATFORM", "Platform must be windows or android.");
        }
        if (string.IsNullOrWhiteSpace(currentVersion) || !SemVerLike.IsValid(currentVersion))
        {
            currentVersion = "0.0.0";
        }

        var o = _options.CurrentValue;
        if (string.IsNullOrWhiteSpace(o.GitHubRepo) || !Regex.IsMatch(o.GitHubRepo, @"^[\w.-]+/[\w.-]+$"))
        {
            return new UpdateCheckDto(false, false, currentVersion, null, null, null, null, null, null, platform,
                "UPDATE_REPO_NOT_CONFIGURED", false, Array.Empty<UpdateAssetDto>());
        }

        using var request = new HttpRequestMessage(HttpMethod.Get, $"{o.ApiBase.TrimEnd('/')}/repos/{o.GitHubRepo}/releases/latest");
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
        request.Headers.UserAgent.ParseAdd(string.IsNullOrWhiteSpace(o.UserAgent) ? "LiaoAdministrativeSystem" : o.UserAgent);
        if (!string.IsNullOrWhiteSpace(o.GitHubToken))
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", o.GitHubToken.Trim());
        }

        var client = _httpClientFactory.CreateClient("github");
        HttpResponseMessage response;
        try
        {
            response = await client.SendAsync(request, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogWarning(ex, "GitHub update check failed");
            throw new ApiException(502, "UPDATE_CHECK_FAILED", "Unable to reach GitHub for the latest release.");
        }

        using (response)
        {
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            if (response.StatusCode == System.Net.HttpStatusCode.NotFound)
            {
                return new UpdateCheckDto(true, false, currentVersion, null, null, null, null, null, null, platform,
                    "NO_RELEASES_FOUND", false, Array.Empty<UpdateAssetDto>());
            }
            if (!response.IsSuccessStatusCode)
            {
                _logger.LogWarning("GitHub update check failed: {Status} {Body}", (int)response.StatusCode, body.Length > 400 ? body[..400] : body);
                throw new ApiException(502, "UPDATE_CHECK_FAILED", "GitHub returned an error while checking releases.");
            }

            try
            {
                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                var tag = root.TryGetProperty("tag_name", out var t) ? t.GetString() ?? "" : "";
                var latestVersion = tag.TrimStart('v', 'V');
                var releaseName = root.TryGetProperty("name", out var n) ? n.GetString() : null;
                var notes = root.TryGetProperty("body", out var b) ? b.GetString() : null;
                var htmlUrl = root.TryGetProperty("html_url", out var h) ? h.GetString() : null;
                DateTime? publishedAt = null;
                if (root.TryGetProperty("published_at", out var p) && p.ValueKind == JsonValueKind.String &&
                    DateTime.TryParse(p.GetString(), null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out var pub))
                {
                    publishedAt = pub;
                }
                var assets = new List<UpdateAssetDto>();
                if (root.TryGetProperty("assets", out var assetEl) && assetEl.ValueKind == JsonValueKind.Array)
                {
                    foreach (var asset in assetEl.EnumerateArray())
                    {
                        var name = asset.TryGetProperty("name", out var an) ? an.GetString() : null;
                        var url = asset.TryGetProperty("browser_download_url", out var au) ? au.GetString() : null;
                        var size = asset.TryGetProperty("size", out var asz) && asz.TryGetInt64(out var sv) ? sv : 0;
                        if (!string.IsNullOrWhiteSpace(name) && !string.IsNullOrWhiteSpace(url))
                        {
                            assets.Add(new UpdateAssetDto(name!, url!, size));
                        }
                    }
                }

                string? downloadUrl = null;
                var extension = platform == "windows" ? ".exe" : ".apk";
                var match = assets.FirstOrDefault(a => a.Name.EndsWith(extension, StringComparison.OrdinalIgnoreCase));
                if (match is not null) downloadUrl = match.DownloadUrl;
                if (downloadUrl is null) downloadUrl = htmlUrl;

                var updateAvailable = SemVerLike.IsValid(latestVersion) && SemVerLike.Compare(latestVersion, currentVersion) > 0;
                var forceUpdate = updateAvailable && UpdateReleaseNotes.IsForceUpdate(notes);
                var visibleNotes = UpdateReleaseNotes.StripMarker(notes);
                return new UpdateCheckDto(true, updateAvailable, currentVersion, latestVersion, releaseName, visibleNotes, publishedAt,
                    downloadUrl, htmlUrl, platform, null, forceUpdate, assets);
            }
            catch (Exception ex) when (ex is JsonException or InvalidOperationException)
            {
                _logger.LogWarning(ex, "GitHub release response was invalid");
                throw new ApiException(502, "UPDATE_CHECK_FAILED", "GitHub returned an invalid release payload.");
            }
        }
    }
}

/// <summary>
/// Release bodies may mark an update as mandatory. Both a visible metadata
/// line and an invisible HTML comment are accepted so maintainers can choose:
///   Force-Update: true
///   <!-- liao-admin: force-update=true -->
/// </summary>
public static class UpdateReleaseNotes
{
    private static readonly Regex ForceMarker = new(
        @"(?im)^[ \t]*(?:[-*][ \t]+)?(?:force[-_ ]?update|强制更新)[ \t]*[:：][ \t]*(?:true|yes|on|1|是)[ \t]*$|<!--[ \t]*(?:(?:liao-admin|liao admin)[ \t]*[:：]?[ \t]*)?force[-_ ]?update[ \t]*[=:][ \t]*true[ \t]*-->",
        RegexOptions.Compiled);

    public static bool IsForceUpdate(string? notes) => !string.IsNullOrWhiteSpace(notes) && ForceMarker.IsMatch(notes);

    public static string? StripMarker(string? notes)
    {
        if (string.IsNullOrWhiteSpace(notes)) return null;
        var cleaned = ForceMarker.Replace(notes, string.Empty).Trim();
        return cleaned.Length == 0 ? null : cleaned;
    }
}

public static partial class SemVerLike
{
    private static readonly Regex Pattern = new(@"^[vV]?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:[-+].*)?$", RegexOptions.Compiled);

    public static bool IsValid(string value) => Pattern.IsMatch(value ?? "");

    public static int Compare(string a, string b)
    {
        var pa = Parse(a);
        var pb = Parse(b);
        for (var i = 0; i < 3; i++)
        {
            var cmp = pa[i].CompareTo(pb[i]);
            if (cmp != 0) return cmp;
        }
        return 0;
    }

    private static int[] Parse(string value)
    {
        var match = Pattern.Match(value ?? "");
        if (!match.Success) return new[] { 0, 0, 0 };
        return new[]
        {
            int.TryParse(match.Groups[1].Value, out var major) ? major : 0,
            match.Groups[2].Success && int.TryParse(match.Groups[2].Value, out var minor) ? minor : 0,
            match.Groups[3].Success && int.TryParse(match.Groups[3].Value, out var patch) ? patch : 0
        };
    }
}
