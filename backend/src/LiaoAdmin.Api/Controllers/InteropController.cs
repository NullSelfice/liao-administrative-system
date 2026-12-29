using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class InteropController : ApiControllerBase
{
    private readonly ISettingsService _settings;
    private readonly INapCatService _napcat;
    private readonly IQrTicketService _qrTickets;
    private readonly IAuditService _audit;
    private readonly IClock _clock;
    private readonly IOptionsMonitor<ServerOptions> _serverOptions;

    public InteropController(
        ISettingsService settings,
        INapCatService napcat,
        IQrTicketService qrTickets,
        IAuditService audit,
        IClock clock,
        IOptionsMonitor<ServerOptions> serverOptions)
    {
        _settings = settings;
        _napcat = napcat;
        _qrTickets = qrTickets;
        _audit = audit;
        _clock = clock;
        _serverOptions = serverOptions;
    }

    [HttpGet("api/interop")]
    public async Task<ActionResult<InteropStateDto>> Get(CancellationToken cancellationToken)
    {
        await RequireUserAsync(cancellationToken);
        return Ok(await BuildStateAsync(cancellationToken));
    }

    [HttpPost("api/interop/napcat/start")]
    public async Task<ActionResult<InteropActionResultDto>> StartNapCat(CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        var before = await _napcat.GetContainerStatusAsync(cancellationToken);
        await _napcat.StartContainerAsync(cancellationToken);
        var state = await BuildStateAsync(cancellationToken);
        var message = before.Running ? "already_running" : "started";
        await _audit.LogAsync(user.DiscordId, "interop.napcat.start", state.NapCat.Running ? "ok" : "failed", message, ClientIp, cancellationToken);
        return Ok(new InteropActionResultDto(state.NapCat.Running, message, state));
    }

    [HttpPost("api/interop/qq/login")]
    public async Task<ActionResult<InteropActionResultDto>> TryQqLogin(CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        var success = await _napcat.TryQuickLoginAsync(cancellationToken);
        var state = await BuildStateAsync(cancellationToken);
        var message = success ? "login_success" : "login_failed";
        await _audit.LogAsync(user.DiscordId, "interop.qq.login", success ? "ok" : "failed", message, ClientIp, cancellationToken);
        return Ok(new InteropActionResultDto(success, message, state));
    }

    [HttpPost("api/interop/qq/qr")]
    public async Task<ActionResult<QrSessionDto>> CreateQrSession(CancellationToken cancellationToken)
    {
        // The QR login page is owner-only: the browser link carries a one-time
        // ticket, so the server must refuse ticket creation for every other
        // admin account (and the page/status endpoints re-check the owner too).
        var user = await RequireOwnerAsync(cancellationToken);
        var ticket = _qrTickets.Create(user.DiscordId);
        var baseUrl = _serverOptions.CurrentValue.PublicBaseUrl.TrimEnd('/');
        return Ok(new QrSessionDto($"{baseUrl}/qr/{ticket.Ticket}", ticket.ExpiresAtUtc));
    }

    [HttpPatch("api/interop/qq-discord")]
    public async Task<ActionResult<InteropStateDto>> SetQqDiscord([FromBody] ToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        await _settings.SetInteropEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "interop.qqDiscord", "ok", $"enabled={request.Enabled}", ClientIp, cancellationToken);
        return Ok(await BuildStateAsync(cancellationToken));
    }

    [HttpPatch("api/interop/discord-interconnect")]
    public async Task<ActionResult<InteropStateDto>> SetDiscordInterconnect([FromBody] ToggleRequest request, CancellationToken cancellationToken)
    {
        var user = await RequireUserAsync(cancellationToken);
        await _settings.SetDiscordInterconnectEnabledAsync(request.Enabled, user.DiscordId, cancellationToken);
        await _audit.LogAsync(user.DiscordId, "interop.discordInterconnect", "ok", $"enabled={request.Enabled}", ClientIp, cancellationToken);
        return Ok(await BuildStateAsync(cancellationToken));
    }

    private async Task<InteropStateDto> BuildStateAsync(CancellationToken cancellationToken)
    {
        var settings = await _settings.GetAsync(cancellationToken);
        var container = await _napcat.GetContainerStatusAsync(cancellationToken);
        var qq = container.Running
            ? await _napcat.GetQqStatusAsync(cancellationToken)
            : new QqAccountDto(false, false, true, null, null, "NAPCAT_NOT_RUNNING");
        return new InteropStateDto(container, qq, settings.QqDiscordEnabled, settings.DiscordInterconnectEnabled, _clock.UtcNow);
    }
}
