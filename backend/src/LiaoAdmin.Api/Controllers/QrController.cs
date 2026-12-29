using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class QrController : ControllerBase
{
    private readonly IQrTicketService _tickets;
    private readonly INapCatService _napcat;
    private readonly IOptionsMonitor<DiscordOptions> _discordOptions;

    public QrController(IQrTicketService tickets, INapCatService napcat, IOptionsMonitor<DiscordOptions> discordOptions)
    {
        _tickets = tickets;
        _napcat = napcat;
        _discordOptions = discordOptions;
    }

    [HttpGet("qr/{ticket}")]
    public IActionResult Page([FromRoute] string ticket)
    {
        var entry = _tickets.Get(ticket);
        if (entry is null)
        {
            return Content(HtmlPages.SimpleMessagePage("二维码链接已失效", "请回到 Liao Administrative System 应用重新获取扫码登录链接。"), "text/html; charset=utf-8");
        }
        if (!IsOwner(entry))
        {
            // Defense in depth: even an old ticket created before owner-only gating
            // must never show a QR code to a non-owner.
            return new ContentResult
            {
                Content = HtmlPages.SimpleMessagePage("很抱歉，您暂无权限", "QQ 扫码登录页面仅向特定用户开放。"),
                ContentType = "text/html; charset=utf-8",
                StatusCode = StatusCodes.Status403Forbidden
            };
        }
        return Content(HtmlPages.QrPage(ticket), "text/html; charset=utf-8");
    }

    [HttpGet("qr/{ticket}/status")]
    public async Task<ActionResult<QrTicketStatusDto>> Status([FromRoute] string ticket, CancellationToken cancellationToken)
    {
        var entry = _tickets.Get(ticket);
        if (entry is null)
        {
            throw new ApiException(404, "QR_TICKET_INVALID", "QR login link has expired or is invalid.");
        }
        if (!IsOwner(entry))
        {
            throw new ApiException(403, "OWNER_ONLY", "Only the designated user can view the QQ QR login page.");
        }

        try
        {
            return Ok(await _napcat.GetQrStatusAsync(cancellationToken));
        }
        catch (ApiException ex)
        {
            return Ok(new QrTicketStatusDto("error", null, ex.Code));
        }
    }

    private bool IsOwner(QrTicketEntry entry)
        => string.Equals(entry.CreatedByDiscordId, _discordOptions.CurrentValue.OwnerUserId, StringComparison.Ordinal);
}
