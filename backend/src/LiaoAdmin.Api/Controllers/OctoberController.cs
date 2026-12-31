using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class OctoberController : ApiControllerBase
{
    private readonly IOctoberService _october;
    private readonly IAuditService _audit;

    public OctoberController(IOctoberService october, IAuditService audit)
    {
        _october = october;
        _audit = audit;
    }

    [HttpGet("api/october")]
    public async Task<ActionResult<OctoberStateDto>> Get(CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        return Ok(await _october.GetStatusAsync(cancellationToken));
    }

    [HttpPost("api/october/toggle")]
    public async Task<ActionResult<OctoberStateDto>> Toggle([FromBody] OctoberToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.toggle", state.Available == request.Enabled ? "ok" : "mismatch", $"requested={request.Enabled} available={state.Available}", ClientIp, cancellationToken);
        return Ok(state);
    }

    [HttpPost("api/october/town-watch/toggle")]
    public async Task<ActionResult<OctoberStateDto>> ToggleTownWatch([FromBody] OctoberToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetTownWatchEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.townwatch.toggle", state.TownWatchEnabled == request.Enabled ? "ok" : "mismatch", $"requested={request.Enabled}", ClientIp, cancellationToken);
        return Ok(state);
    }

    [HttpPost("api/october/report/toggle")]
    public async Task<ActionResult<OctoberStateDto>> ToggleReport([FromBody] OctoberToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetReportEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.report.toggle", state.ReportEnabled == request.Enabled ? "ok" : "mismatch", $"requested={request.Enabled}", ClientIp, cancellationToken);
        return Ok(state);
    }

    [HttpPost("api/october/responder/toggle")]
    public async Task<ActionResult<OctoberStateDto>> ToggleResponder([FromBody] OctoberToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetResponderEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.responder.toggle", state.ResponderEnabled == request.Enabled ? "ok" : "mismatch", $"requested={request.Enabled}", ClientIp, cancellationToken);
        return Ok(state);
    }

    [HttpPut("api/october/town-watch/list")]
    public async Task<ActionResult<OctoberStateDto>> UpdateTownWatchList([FromBody] TownWatchListRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetTownWatchListAsync(request.Towns, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.townwatch.list", "ok", $"count={state.TownWatchList.Count}", ClientIp, cancellationToken);
        return Ok(state);
    }

    [HttpPut("api/october/nations")]
    public async Task<ActionResult<OctoberStateDto>> UpdateNations([FromBody] NationWatchListRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireOwnerAsync(cancellationToken);
        var state = await _october.SetNationsListAsync(request.Nations, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.nations.list", "ok", $"count={state.Nations.Count}", ClientIp, cancellationToken);
        return Ok(state);
    }
}
