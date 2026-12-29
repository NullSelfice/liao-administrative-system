using System.Globalization;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Data;
using LiaoAdmin.Api.Domain;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record RenewalInfo(string? ExpiryDate, decimal? AmountCny, decimal? AmountUsd, bool? Paid);

public sealed record AdminSettingsSnapshot(
    string TranslationProvider,
    IReadOnlyDictionary<string, bool> TranslationPairs,
    bool QqDiscordEnabled,
    bool DiscordInterconnectEnabled,
    RenewalInfo Renewal,
    bool ServerDesiredOnline);

public interface ISettingsService
{
    Task<AdminSettingsSnapshot> GetAsync(CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetTranslationPairAsync(string pair, bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetTranslationProviderAsync(string provider, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetInteropEnabledAsync(bool qqDiscordEnabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetDiscordInterconnectEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetRenewalAsync(UpdateRenewalRequest request, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<AdminSettingsSnapshot> SetServerDesiredOnlineAsync(bool online, string actorDiscordId, CancellationToken cancellationToken = default);
    Task SyncRuntimeFileAsync(CancellationToken cancellationToken = default);
}

public sealed class SettingsService : ISettingsService
{
    private readonly AppDbContext _db;
    private readonly IRuntimeStateWriter _runtime;
    private readonly IClock _clock;
    private readonly IOptionsMonitor<PathsOptions> _paths;
    private readonly ILogger<SettingsService> _logger;
    private readonly SemaphoreSlim _gate = new(1, 1);

    public SettingsService(
        AppDbContext db,
        IRuntimeStateWriter runtime,
        IClock clock,
        IOptionsMonitor<PathsOptions> paths,
        ILogger<SettingsService> logger)
    {
        _db = db;
        _runtime = runtime;
        _clock = clock;
        _paths = paths;
        _logger = logger;
    }

    public async Task<AdminSettingsSnapshot> GetAsync(CancellationToken cancellationToken = default)
    {
        var rows = await _db.Settings.AsNoTracking().ToDictionaryAsync(x => x.Key, x => x.Value, StringComparer.Ordinal, cancellationToken);
        return BuildSnapshot(rows);
    }

    public async Task SyncRuntimeFileAsync(CancellationToken cancellationToken = default)
    {
        var snapshot = await GetAsync(cancellationToken);
        await _runtime.WriteAsync(ToRuntimeState(snapshot), cancellationToken);
    }

    public async Task<AdminSettingsSnapshot> SetTranslationPairAsync(string pair, bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        pair = (pair ?? "").Trim().ToLowerInvariant();
        if (!AppConstants.IsValidPair(pair))
        {
            throw new ApiException(400, "INVALID_TRANSLATION_PAIR", "Unknown translation pair.");
        }

        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.PairSettingKey(pair), enabled ? "true" : "false", actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            var snapshot = await GetAsync(cancellationToken);
            await _runtime.WriteAsync(ToRuntimeState(snapshot), cancellationToken);
            return snapshot;
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<AdminSettingsSnapshot> SetTranslationProviderAsync(string provider, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        provider = (provider ?? "").Trim().ToLowerInvariant();
        if (!AppConstants.IsValidProvider(provider))
        {
            throw new ApiException(400, "INVALID_TRANSLATION_PROVIDER", "Unknown translation provider.");
        }

        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.SettingTranslationProvider, provider, actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            var snapshot = await GetAsync(cancellationToken);
            await _runtime.WriteAsync(ToRuntimeState(snapshot), cancellationToken);
            return snapshot;
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<AdminSettingsSnapshot> SetInteropEnabledAsync(bool qqDiscordEnabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.SettingQqDiscordEnabled, qqDiscordEnabled ? "true" : "false", actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            var snapshot = await GetAsync(cancellationToken);
            await _runtime.WriteAsync(ToRuntimeState(snapshot), cancellationToken);
            return snapshot;
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<AdminSettingsSnapshot> SetDiscordInterconnectEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.SettingDiscordInterconnectEnabled, enabled ? "true" : "false", actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            var snapshot = await GetAsync(cancellationToken);
            await _runtime.WriteAsync(ToRuntimeState(snapshot), cancellationToken);
            return snapshot;
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<AdminSettingsSnapshot> SetRenewalAsync(UpdateRenewalRequest request, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        if (!string.IsNullOrWhiteSpace(request.ExpiryDate) &&
            !DateOnly.TryParseExact(request.ExpiryDate, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out _))
        {
            throw new ApiException(400, "INVALID_EXPIRY_DATE", "ExpiryDate must be a valid date in yyyy-MM-dd format.");
        }
        if (request.AmountCny is < 0 || request.AmountUsd is < 0)
        {
            throw new ApiException(400, "INVALID_AMOUNT", "Amounts must be non-negative.");
        }

        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.SettingRenewalExpiryDate, request.ExpiryDate?.Trim() ?? "", actorDiscordId, cancellationToken);
            await UpsertAsync(AppConstants.SettingRenewalAmountCny, request.AmountCny?.ToString(CultureInfo.InvariantCulture) ?? "", actorDiscordId, cancellationToken);
            await UpsertAsync(AppConstants.SettingRenewalAmountUsd, request.AmountUsd?.ToString(CultureInfo.InvariantCulture) ?? "", actorDiscordId, cancellationToken);
            await UpsertAsync(AppConstants.SettingRenewalPaid, request.Paid.HasValue ? (request.Paid.Value ? "true" : "false") : "", actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            return await GetAsync(cancellationToken);
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<AdminSettingsSnapshot> SetServerDesiredOnlineAsync(bool online, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        await _gate.WaitAsync(cancellationToken);
        try
        {
            await UpsertAsync(AppConstants.SettingServerDesiredOnline, online ? "true" : "false", actorDiscordId, cancellationToken);
            await _db.SaveChangesAsync(cancellationToken);
            return await GetAsync(cancellationToken);
        }
        finally
        {
            _gate.Release();
        }
    }

    private async Task UpsertAsync(string key, string value, string actorDiscordId, CancellationToken cancellationToken)
    {
        var entry = await _db.Settings.FirstOrDefaultAsync(x => x.Key == key, cancellationToken);
        var now = _clock.UtcNow;
        if (entry is null)
        {
            _db.Settings.Add(new SettingEntry { Key = key, Value = value, UpdatedAtUtc = now, UpdatedBy = actorDiscordId });
        }
        else
        {
            entry.Value = value;
            entry.UpdatedAtUtc = now;
            entry.UpdatedBy = actorDiscordId;
        }
    }

    private static AdminSettingsSnapshot BuildSnapshot(IReadOnlyDictionary<string, string> rows)
    {
        string Get(string key) => rows.TryGetValue(key, out var value) ? value : "";
        bool GetBool(string key, bool fallback) => bool.TryParse(Get(key), out var value) ? value : fallback;

        var pairs = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
        foreach (var pair in AppConstants.TranslationPairs)
        {
            pairs[pair] = GetBool(AppConstants.PairSettingKey(pair), true);
        }

        var provider = Get(AppConstants.SettingTranslationProvider).Trim().ToLowerInvariant();
        if (!AppConstants.IsValidProvider(provider)) provider = "auto";

        decimal? GetDecimal(string key) =>
            decimal.TryParse(Get(key), NumberStyles.Number, CultureInfo.InvariantCulture, out var value) ? value : null;

        bool? GetNullableBool(string key)
        {
            var raw = Get(key).Trim();
            if (raw.Length == 0) return null;
            return bool.TryParse(raw, out var value) ? value : null;
        }

        var expiry = Get(AppConstants.SettingRenewalExpiryDate).Trim();
        var renewal = new RenewalInfo(
            expiry.Length == 0 ? null : expiry,
            GetDecimal(AppConstants.SettingRenewalAmountCny),
            GetDecimal(AppConstants.SettingRenewalAmountUsd),
            GetNullableBool(AppConstants.SettingRenewalPaid));

        return new AdminSettingsSnapshot(
            provider,
            pairs,
            GetBool(AppConstants.SettingQqDiscordEnabled, true),
            GetBool(AppConstants.SettingDiscordInterconnectEnabled, true),
            renewal,
            GetBool(AppConstants.SettingServerDesiredOnline, true));
    }

    private static RuntimeState ToRuntimeState(AdminSettingsSnapshot snapshot)
    {
        return new RuntimeState(
            1,
            DateTime.UtcNow,
            new RuntimeTranslationState(
                snapshot.TranslationPairs.ToDictionary(x => x.Key, x => x.Value, StringComparer.OrdinalIgnoreCase),
                snapshot.TranslationProvider),
            new RuntimeInteropState(snapshot.QqDiscordEnabled, snapshot.DiscordInterconnectEnabled));
    }
}
