using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace LiaoAdmin.Api.Controllers;

public abstract class ApiControllerBase : ControllerBase
{
    protected string? ClientIp => HttpContext.Connection.RemoteIpAddress?.ToString();

    protected async Task<AuthenticatedUser> RequireUserAsync(CancellationToken cancellationToken = default)
    {
        var sessions = HttpContext.RequestServices.GetRequiredService<ISessionService>();
        var token = sessions.GetBearerToken(Request);
        if (string.IsNullOrWhiteSpace(token))
        {
            throw new ApiException(401, "AUTH_REQUIRED", "Authentication is required.");
        }
        var user = await sessions.ValidateAsync(token, cancellationToken);
        if (user is null)
        {
            throw new ApiException(401, "AUTH_INVALID", "Your session is invalid or has expired.");
        }
        return user;
    }

    protected async Task<AuthenticatedUser> RequireOwnerAsync(CancellationToken cancellationToken = default)
    {
        var user = await RequireUserAsync(cancellationToken);
        if (!user.IsOwner)
        {
            throw new ApiException(403, "OWNER_ONLY", "Only the designated owner can perform this action.");
        }
        return user;
    }

    protected T Service<T>() where T : notnull => HttpContext.RequestServices.GetRequiredService<T>();
}
