using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Domain;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class TranslationController : ApiControllerBase
{
    private readonly ISettingsService _settings;
    private readonly ITranslationHealthService _health;
    private readonly IAuditService _audit;

    public TranslationController(ISettingsService settings, ITranslationHealthService health, IAuditService audit)
    {
        _settings = settings;
        _health = health;
        _audit = audit;
    }

    [HttpGet("api/translation")]
    public async Task<ActionResult<TranslationStateDto>> Get(CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        var state = await BuildStateAsync(await _settings.GetAsync(cancellationToken), cancellationToken);
        return Ok(state);
    }

    [HttpPatch("api/translation/pairs/{pair}")]
    public async Task<ActionResult<TranslationStateDto>> SetPair(string pair, [FromBody] TogglePairRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        var snapshot = await _settings.SetTranslationPairAsync(pair, request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "translation.pair." + pair.ToLowerInvariant(), "ok", $"enabled={request.Enabled}", ClientIp, cancellationToken);
        return Ok(await BuildStateAsync(snapshot, cancellationToken));
    }

    [HttpPatch("api/translation/provider")]
    public async Task<ActionResult<TranslationStateDto>> SetProvider([FromBody] SetTranslationProviderRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        var snapshot = await _settings.SetTranslationProviderAsync(request.Provider, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "translation.provider", "ok", $"provider={snapshot.TranslationProvider}", ClientIp, cancellationToken);
        return Ok(await BuildStateAsync(snapshot, cancellationToken));
    }

    private async Task<TranslationStateDto> BuildStateAsync(AdminSettingsSnapshot snapshot, CancellationToken cancellationToken)
    {
        var health = await _health.GetHealthAsync(snapshot.TranslationProvider, cancellationToken);
        var pairs = AppConstants.TranslationPairs
            .Select(p => new TranslationPairDto(p, snapshot.TranslationPairs.TryGetValue(p, out var enabled) && enabled, health.Available))
            .ToList();
        return new TranslationStateDto(
            snapshot.TranslationProvider,
            AppConstants.TranslationProviders,
            health.Available,
            health.CheckedAtUtc,
            pairs);
    }
}
