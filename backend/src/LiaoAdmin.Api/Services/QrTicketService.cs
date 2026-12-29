using System.Collections.Concurrent;

namespace LiaoAdmin.Api.Services;

public sealed record QrTicketEntry(string Ticket, string CreatedByDiscordId, DateTime ExpiresAtUtc);

public interface IQrTicketService
{
    QrTicketEntry Create(string createdByDiscordId);
    QrTicketEntry? Get(string ticket);
    bool IsValid(string ticket);
}

public sealed class QrTicketService : IQrTicketService
{
    private static readonly TimeSpan Lifetime = TimeSpan.FromMinutes(10);
    private readonly ConcurrentDictionary<string, QrTicketEntry> _tickets = new(StringComparer.Ordinal);
    private readonly IClock _clock;

    public QrTicketService(IClock clock)
    {
        _clock = clock;
    }

    public QrTicketEntry Create(string createdByDiscordId)
    {
        var now = _clock.UtcNow;
        foreach (var pair in _tickets)
        {
            if (pair.Value.ExpiresAtUtc <= now) _tickets.TryRemove(pair.Key, out _);
        }
        var entry = new QrTicketEntry(TokenHelper.RandomToken(24), createdByDiscordId, now.Add(Lifetime));
        _tickets[entry.Ticket] = entry;
        return entry;
    }

    public QrTicketEntry? Get(string ticket)
    {
        if (string.IsNullOrWhiteSpace(ticket) || !_tickets.TryGetValue(ticket, out var entry)) return null;
        if (entry.ExpiresAtUtc <= _clock.UtcNow)
        {
            _tickets.TryRemove(ticket, out _);
            return null;
        }
        return entry;
    }

    public bool IsValid(string ticket) => Get(ticket) is not null;
}
