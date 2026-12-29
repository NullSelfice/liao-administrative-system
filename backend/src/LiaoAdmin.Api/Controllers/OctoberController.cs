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
        var state = await _october.SetEnabledAsync(request.Enabled, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "october.toggle", state.Available == request.Enabled ? "ok" : "mismatch", $"requested={request.Enabled} available={state.Available}", ClientIp, cancellationToken);
        return Ok(state);
    }
}
