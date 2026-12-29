using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace LiaoAdmin.Api.Controllers;

[ApiController]
public sealed class QrController : ControllerBase
{
    private readonly IQrTicketService _tickets;
    private readonly INapCatService _napcat;

    public QrController(IQrTicketService tickets, INapCatService napcat)
    {
        _tickets = tickets;
        _napcat = napcat;
    }

    [HttpGet("qr/{ticket}")]
    public IActionResult Page([FromRoute] string ticket)
    {
        if (!_tickets.IsValid(ticket))
        {
            return Content(HtmlPages.SimpleMessagePage("二维码链接已失效", "请回到 Liao Administrative System 应用重新获取扫码登录链接。"), "text/html; charset=utf-8");
        }
        return Content(HtmlPages.QrPage(ticket), "text/html; charset=utf-8");
    }

    [HttpGet("qr/{ticket}/status")]
    public async Task<ActionResult<QrTicketStatusDto>> Status([FromRoute] string ticket, CancellationToken cancellationToken)
    {
        if (!_tickets.IsValid(ticket))
        {
            throw new ApiException(404, "QR_TICKET_INVALID", "QR login link has expired or is invalid.");
        }

        var qq = await _napcat.GetQqStatusAsync(cancellationToken);
        if (qq.Online)
        {
            return Ok(new QrTicketStatusDto("success", null, null));
        }

        string? image = null;
        string? error = null;
        try
        {
            image = await _napcat.GetQrImageAsync(cancellationToken);
            error = await _napcat.GetLoginErrorAsync(cancellationToken);
        }
        catch (ApiException ex)
        {
            error = ex.Code;
        }

        var status = image is not null ? "pending" : (error is not null ? "error" : "pending");
        return Ok(new QrTicketStatusDto(status, image, error));
    }
}
