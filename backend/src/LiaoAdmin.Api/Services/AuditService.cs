using LiaoAdmin.Api.Data;

namespace LiaoAdmin.Api.Services;

public interface IAuditService
{
    Task LogAsync(string? actorDiscordId, string action, string result, string? details, string? ip, CancellationToken cancellationToken = default);
}

public sealed class AuditService : IAuditService
{
    private readonly AppDbContext _db;
    private readonly IClock _clock;

    public AuditService(AppDbContext db, IClock clock)
    {
        _db = db;
        _clock = clock;
    }

    public async Task LogAsync(string? actorDiscordId, string action, string result, string? details, string? ip, CancellationToken cancellationToken = default)
    {
        _db.AuditLogs.Add(new AuditLog
        {
            ActorDiscordId = actorDiscordId,
            Action = action,
            Result = result,
            Details = details,
            Ip = ip,
            CreatedAtUtc = _clock.UtcNow
        });
        await _db.SaveChangesAsync(cancellationToken);
    }
}
