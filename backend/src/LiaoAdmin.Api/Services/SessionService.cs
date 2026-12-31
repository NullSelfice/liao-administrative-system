using System.Security.Cryptography;
using System.Text;
using LiaoAdmin.Api.Data;
using LiaoAdmin.Api.Options;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record AuthenticatedUser(
    int UserId,
    string DiscordId,
    string Username,
    string DisplayName,
    string? AvatarHash,
    bool IsOwner,
    bool IsAdmin,
    long SessionId);

public interface ISessionService
{
    Task<(string Token, DateTime ExpiresAtUtc)> CreateSessionAsync(AdminUser user, string? ip, CancellationToken cancellationToken = default);
    Task<AuthenticatedUser?> ValidateAsync(string token, CancellationToken cancellationToken = default);
    Task RevokeAsync(string token, CancellationToken cancellationToken = default);
    string? GetBearerToken(Microsoft.AspNetCore.Http.HttpRequest request);
}

public sealed class SessionService : ISessionService
{
    private readonly AppDbContext _db;
    private readonly IDiscordService _discord;
    private readonly IClock _clock;
    private readonly IOptionsMonitor<DiscordOptions> _discordOptions;
    private readonly IOptionsMonitor<ControlOptions> _controlOptions;
    private readonly ILogger<SessionService> _logger;

    public SessionService(
        AppDbContext db,
        IDiscordService discord,
        IClock clock,
        IOptionsMonitor<DiscordOptions> discordOptions,
        IOptionsMonitor<ControlOptions> controlOptions,
        ILogger<SessionService> logger)
    {
        _db = db;
        _discord = discord;
        _clock = clock;
        _discordOptions = discordOptions;
        _controlOptions = controlOptions;
        _logger = logger;
    }

    public string? GetBearerToken(Microsoft.AspNetCore.Http.HttpRequest request)
    {
        var header = request.Headers.Authorization.ToString();
        if (!header.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        var token = header[7..].Trim();
        return token.Length == 0 ? null : token;
    }

    public async Task<(string Token, DateTime ExpiresAtUtc)> CreateSessionAsync(AdminUser user, string? ip, CancellationToken cancellationToken = default)
    {
        var token = TokenHelper.RandomToken(32);
        var now = _clock.UtcNow;
        var expires = now.AddDays(Math.Max(1, _controlOptions.CurrentValue.SessionDays));
        _db.Sessions.Add(new AdminSession
        {
            UserId = user.Id,
            TokenHash = TokenHelper.Hash(token),
            CreatedAtUtc = now,
            ExpiresAtUtc = expires,
            LastUsedAtUtc = now,
            LastRoleCheckAtUtc = now,
            Ip = ip
        });
        await _db.SaveChangesAsync(cancellationToken);
        return (token, expires);
    }

    public async Task<AuthenticatedUser?> ValidateAsync(string token, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(token)) return null;
        var hash = TokenHelper.Hash(token);
        var session = await _db.Sessions.Include(x => x.User).FirstOrDefaultAsync(x => x.TokenHash == hash, cancellationToken);
        if (session is null) return null;

        var now = _clock.UtcNow;
        if (session.RevokedAtUtc is not null || session.ExpiresAtUtc <= now) return null;

        var recheckInterval = TimeSpan.FromMinutes(Math.Max(1, _controlOptions.CurrentValue.RoleRecheckMinutes));
        if (now - session.LastRoleCheckAtUtc >= recheckInterval)
        {
            try
            {
                var member = await _discord.GetGuildMemberAsync(session.User.DiscordId, cancellationToken);
                var roleId = _discordOptions.CurrentValue.RequiredRoleId;
                if (!member.IsMember || !member.Roles.Contains(roleId, StringComparer.Ordinal))
                {
                    session.RevokedAtUtc = now;
                    session.LastRoleCheckAtUtc = now;
                    await _db.SaveChangesAsync(cancellationToken);
                    return null;
                }
                if (!string.IsNullOrWhiteSpace(member.Nick)) session.User.GuildNick = member.Nick;
                session.LastRoleCheckAtUtc = now;
                session.User.UpdatedAtUtc = now;
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                _logger.LogWarning(ex, "Discord role recheck failed for user {UserId}; keeping session temporarily", session.User.DiscordId);
                session.LastRoleCheckAtUtc = now;
            }
        }

        if (now - session.LastUsedAtUtc > TimeSpan.FromMinutes(1))
        {
            session.LastUsedAtUtc = now;
        }
        await _db.SaveChangesAsync(cancellationToken);

        var user = session.User;
        var displayName = !string.IsNullOrWhiteSpace(user.GuildNick)
            ? user.GuildNick!
            : (!string.IsNullOrWhiteSpace(user.GlobalName) ? user.GlobalName! : user.Username);
        var isOwner = string.Equals(user.DiscordId, _discordOptions.CurrentValue.OwnerUserId, StringComparison.Ordinal);
        // Every session is issued only after the Discord guild + required admin
        // role check, and that check is repeated here on a schedule.
        return new AuthenticatedUser(user.Id, user.DiscordId, user.Username, displayName, user.AvatarHash, isOwner, true, session.Id);
    }

    public async Task RevokeAsync(string token, CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(token)) return;
        var hash = TokenHelper.Hash(token);
        var session = await _db.Sessions.FirstOrDefaultAsync(x => x.TokenHash == hash, cancellationToken);
        if (session is null || session.RevokedAtUtc is not null) return;
        session.RevokedAtUtc = _clock.UtcNow;
        await _db.SaveChangesAsync(cancellationToken);
    }
}

public static class TokenHelper
{
    public static string RandomToken(int bytes = 32)
    {
        return Convert.ToBase64String(RandomNumberGenerator.GetBytes(bytes))
            .Replace("+", "-").Replace("/", "_").TrimEnd('=');
    }

    public static string Hash(string value)
    {
        var bytes = SHA256.HashData(Encoding.UTF8.GetBytes(value));
        return Convert.ToHexString(bytes).ToLowerInvariant();
    }
}
