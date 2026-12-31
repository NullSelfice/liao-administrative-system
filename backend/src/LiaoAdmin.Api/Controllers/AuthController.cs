using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
[EnableRateLimiting("auth")]
public sealed class AuthController : ApiControllerBase
{
    private readonly IAuthService _auth;
    private readonly ISessionService _sessions;
    private readonly IClock _clock;
    private readonly IOptionsMonitor<ServerOptions> _serverOptions;
    private readonly ILogger<AuthController> _logger;

    public AuthController(IAuthService auth, ISessionService sessions, IClock clock, IOptionsMonitor<ServerOptions> serverOptions, ILogger<AuthController> logger)
    {
        _auth = auth;
        _sessions = sessions;
        _clock = clock;
        _serverOptions = serverOptions;
        _logger = logger;
    }

    [HttpPost("auth/start")]
    public async Task<ActionResult<AuthStartResponse>> Start([FromBody] AuthStartRequest request, CancellationToken cancellationToken)
    {
        var result = await _auth.StartAsync(request.Platform, ClientIp, cancellationToken);
        return Ok(result);
    }

    [HttpGet("auth/callback")]
    public async Task<IActionResult> Callback([FromQuery] string? code, [FromQuery] string? state, [FromQuery] string? error, [FromQuery] string? error_description, CancellationToken cancellationToken)
    {
        if (!string.IsNullOrWhiteSpace(error))
        {
            _logger.LogInformation("OAuth callback returned error {Error}", error);
            // Still close the pending flow so the app stops polling immediately
            // when the user cancels the Discord consent screen.
            await _auth.HandleCallbackAsync(null, state, cancellationToken);
            var page = HtmlPages.CallbackPage("error", "OAUTH_CANCELLED", error_description ?? error, null);
            return Content(page, "text/html; charset=utf-8");
        }

        var result = await _auth.HandleCallbackAsync(code, state, cancellationToken);
        var html = HtmlPages.CallbackPage(result.Status, result.ErrorCode, result.ErrorMessage, result.DisplayName);
        return Content(html, "text/html; charset=utf-8");
    }

    [HttpPost("auth/poll")]
    public async Task<ActionResult<AuthPollResponse>> Poll([FromBody] AuthPollRequest request, CancellationToken cancellationToken)
    {
        var result = await _auth.PollAsync(request.FlowId, ClientIp, cancellationToken);
        return Ok(result);
    }

    [HttpPost("auth/logout")]
    public async Task<IActionResult> Logout(CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        var token = _sessions.GetBearerToken(Request);
        if (token is not null) await _sessions.RevokeAsync(token, cancellationToken);
        return Ok(new { ok = true });
    }

    [HttpGet("me")]
    public async Task<ActionResult<UserDto>> Me(CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        return Ok(ToUserDto(user));
    }

    [HttpGet("health")]
    public ActionResult<ApiHealthDto> Health()
    {
        return Ok(new ApiHealthDto(true, "api", _serverOptions.CurrentValue.Version, _clock.UtcNow));
    }

    private static UserDto ToUserDto(AuthenticatedUser user)
        => new(user.DiscordId, user.Username, user.DisplayName, user.AvatarHash, user.IsOwner, user.IsAdmin);
}
