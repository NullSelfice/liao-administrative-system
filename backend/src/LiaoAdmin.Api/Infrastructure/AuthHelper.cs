using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Services;

namespace LiaoAdmin.Api.Infrastructure;

public static class AuthHelper
{
    public static async Task<AuthenticatedUser> RequireUserAsync(HttpContext context, ISessionService sessions, CancellationToken cancellationToken)
    {
        var token = sessions.GetBearerToken(context.Request);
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

    public static UserDto ToDto(AuthenticatedUser user)
        => new(user.DiscordId, user.Username, user.DisplayName, user.AvatarHash, user.IsOwner, user.IsAdmin);
}
