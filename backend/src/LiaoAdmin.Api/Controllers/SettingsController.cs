using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class SettingsController : ApiControllerBase
{
    private readonly ISettingsService _settings;
    private readonly IAuditService _audit;
    private readonly IOptionsMonitor<ServerOptions> _serverOptions;

    public SettingsController(ISettingsService settings, IAuditService audit, IOptionsMonitor<ServerOptions> serverOptions)
    {
        _settings = settings;
        _audit = audit;
        _serverOptions = serverOptions;
    }

    [HttpGet("api/settings")]
    public async Task<ActionResult<SettingsDto>> Get(CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        var snapshot = await _settings.GetAsync(cancellationToken);
        return Ok(ToDto(snapshot));
    }

    [HttpPut("api/settings/renewal")]
    public async Task<ActionResult<SettingsDto>> UpdateRenewal([FromBody] UpdateRenewalRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var snapshot = await _settings.SetRenewalAsync(request, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "settings.renewal", "ok",
            $"expiry={snapshot.Renewal.ExpiryDate} cny={snapshot.Renewal.AmountCny} usd={snapshot.Renewal.AmountUsd} paid={snapshot.Renewal.Paid}", ClientIp, cancellationToken);
        return Ok(ToDto(snapshot));
    }

    private SettingsDto ToDto(AdminSettingsSnapshot snapshot)
    {
        var r = snapshot.Renewal;
        return new SettingsDto(new RenewalInfoDto(r.ExpiryDate, r.AmountCny, r.AmountUsd, r.Paid), _serverOptions.CurrentValue.Version);
    }
}
