using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class UpdateController : ApiControllerBase
{
    private readonly IUpdateService _updates;

    public UpdateController(IUpdateService updates)
    {
        _updates = updates;
    }

    [HttpGet("api/update/check")]
    public async Task<ActionResult<UpdateCheckDto>> Check([FromQuery] string? currentVersion, [FromQuery] string? platform, CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        var result = await _updates.CheckAsync(currentVersion ?? "", platform ?? "", cancellationToken);
        return Ok(result);
    }
}
