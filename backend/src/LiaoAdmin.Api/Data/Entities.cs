namespace LiaoAdmin.Api.Data;

public sealed class AdminUser
{
    public int Id { get; set; }
    public string DiscordId { get; set; } = "";
    public string Username { get; set; } = "";
    public string? GlobalName { get; set; }
    public string? GuildNick { get; set; }
    public string? AvatarHash { get; set; }
    public DateTime CreatedAtUtc { get; set; }
    public DateTime UpdatedAtUtc { get; set; }
    public DateTime LastLoginAtUtc { get; set; }
    public List<AdminSession> Sessions { get; set; } = new();
}

public sealed class AdminSession
{
    public long Id { get; set; }
    public int UserId { get; set; }
    public AdminUser User { get; set; } = null!;
    public string TokenHash { get; set; } = "";
    public DateTime CreatedAtUtc { get; set; }
    public DateTime ExpiresAtUtc { get; set; }
    public DateTime LastUsedAtUtc { get; set; }
    public DateTime LastRoleCheckAtUtc { get; set; }
    public DateTime? RevokedAtUtc { get; set; }
    public string? Ip { get; set; }
}

public sealed class AuthFlow
{
    public string Id { get; set; } = "";
    public string State { get; set; } = "";
    public string CodeVerifier { get; set; } = "";
    public string Platform { get; set; } = "";
    public string? Ip { get; set; }
    public DateTime CreatedAtUtc { get; set; }
    public DateTime ExpiresAtUtc { get; set; }
    public DateTime? CompletedAtUtc { get; set; }
    public DateTime? ConsumedAtUtc { get; set; }
    public string Status { get; set; } = "pending";
    public string? AuthorizedDiscordUserId { get; set; }
    public string? Username { get; set; }
    public string? GlobalName { get; set; }
    public string? GuildNick { get; set; }
    public string? AvatarHash { get; set; }
    public string? ErrorCode { get; set; }
    public string? ErrorMessage { get; set; }
}

public sealed class SettingEntry
{
    public string Key { get; set; } = "";
    public string Value { get; set; } = "";
    public DateTime UpdatedAtUtc { get; set; }
    public string? UpdatedBy { get; set; }
}

public sealed class AuditLog
{
    public long Id { get; set; }
    public string? ActorDiscordId { get; set; }
    public string Action { get; set; } = "";
    public string? Details { get; set; }
    public string Result { get; set; } = "ok";
    public string? Ip { get; set; }
    public DateTime CreatedAtUtc { get; set; }
}
