using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;

namespace LiaoAdmin.Api.Contracts;

public sealed record UserDto(string DiscordId, string Username, string DisplayName, string? AvatarHash, bool IsOwner, bool IsAdmin);

public sealed class AuthStartRequest
{
    [Required]
    [RegularExpression("^(windows|android)$", ErrorMessage = "Platform must be windows or android.")]
    public string Platform { get; set; } = "windows";
}

public sealed record AuthStartResponse(string FlowId, string AuthUrl, DateTime ExpiresAtUtc);

public sealed class AuthPollRequest
{
    [Required, StringLength(128, MinimumLength = 8)]
    public string FlowId { get; set; } = "";
}

public sealed record AuthPollResponse(
    string Status,
    string? Token,
    DateTime? ExpiresAtUtc,
    UserDto? User,
    string? ErrorCode,
    string? ErrorMessage);

public sealed record TranslationPairDto(string Key, bool Enabled, bool ServiceAvailable);

public sealed record TranslationStateDto(
    string Provider,
    IReadOnlyList<string> AvailableProviders,
    bool ServiceAvailable,
    DateTime? CheckedAtUtc,
    IReadOnlyList<TranslationPairDto> Pairs);

public sealed class SetTranslationProviderRequest
{
    [Required, StringLength(64)]
    public string Provider { get; set; } = "";
}

public sealed class TogglePairRequest
{
    public bool Enabled { get; set; }
}

public sealed record NapCatServiceDto(bool Running, string Status, string? ContainerId, DateTime? StartedAtUtc);

public sealed record QqAccountDto(bool Online, bool IsLogin, bool IsOffline, string? Nickname, string? Uin, string? Message);

public sealed record InteropStateDto(
    [property: JsonPropertyName("napcat")] NapCatServiceDto NapCat,
    QqAccountDto Qq,
    bool QqDiscordEnabled,
    bool DiscordInterconnectEnabled,
    DateTime CheckedAtUtc);

public sealed class ToggleRequest
{
    public bool Enabled { get; set; }
}

public sealed record InteropActionResultDto(bool Success, string Message, InteropStateDto State);

public sealed record QrSessionDto(string Url, DateTime ExpiresAtUtc);

public sealed record QrTicketStatusDto(string Status, string? ImageDataUrl, string? Message);

public sealed record OctoberStateDto(
    bool Available,
    bool CitizenActive,
    bool CitizenEnabled,
    bool DailyTimerActive,
    bool DailyTimerEnabled,
    bool TownWatchEnabled,
    bool TownWatchActive,
    bool ReportEnabled,
    bool ReportActive,
    bool ResponderEnabled,
    bool ResponderActive,
    IReadOnlyList<string> TownWatchList,
    IReadOnlyList<string> Nations);

public sealed class OctoberToggleRequest
{
    public bool Enabled { get; set; }
}

public sealed class TownWatchListRequest
{
    [Required]
    public List<string>? Towns { get; set; }
}

public sealed class NationWatchListRequest
{
    [Required]
    public List<string>? Nations { get; set; }
}

public sealed record RenewalInfoDto(string? ExpiryDate, decimal? AmountCny, decimal? AmountUsd, bool? Paid);

public sealed record SettingsDto(RenewalInfoDto Renewal, string ApiVersion);

public sealed class UpdateRenewalRequest
{
    [RegularExpression(@"^\d{4}-\d{2}-\d{2}$", ErrorMessage = "ExpiryDate must use yyyy-MM-dd.")]
    public string? ExpiryDate { get; set; }

    [Range(typeof(decimal), "0", "1000000000", ErrorMessage = "AmountCny must be non-negative.")]
    public decimal? AmountCny { get; set; }

    [Range(typeof(decimal), "0", "1000000000", ErrorMessage = "AmountUsd must be non-negative.")]
    public decimal? AmountUsd { get; set; }

    public bool? Paid { get; set; }
}

public sealed record UpdateAssetDto(string Name, string DownloadUrl, long Size);

public sealed record UpdateCheckDto(
    bool Configured,
    bool UpdateAvailable,
    string CurrentVersion,
    string? LatestVersion,
    string? ReleaseName,
    string? ReleaseNotes,
    DateTime? PublishedAtUtc,
    string? DownloadUrl,
    string? ReleaseUrl,
    string? Platform,
    string? Message,
    bool ForceUpdate,
    IReadOnlyList<UpdateAssetDto> Assets);

public sealed record ApiHealthDto(bool Ok, string Mode, string Version, DateTime UtcNow);

public sealed record ServerPowerStatusDto(
    bool Online,
    bool ServiceActive,
    bool DesiredOnline,
    bool ControllerOnline,
    string State,
    DateTime CheckedAtUtc);

public sealed record PowerActionResultDto(bool Success, bool Online, string Message, string State);
