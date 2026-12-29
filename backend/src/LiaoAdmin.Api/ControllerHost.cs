using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Options;

internal static class ControllerHost
{
    public static async Task<int> RunAsync(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);
        builder.Configuration.AddEnvironmentVariables(prefix: "LIAO_ADMIN_");
        builder.WebHost.ConfigureKestrel(o => o.AddServerHeader = false);
        ServiceSetup.AddLiaoAdminCore(builder.Services, builder.Configuration);
        var listen = builder.Configuration.GetSection("Listen").Get<ListenOptions>() ?? new ListenOptions();
        if (!string.IsNullOrWhiteSpace(listen.ControllerUrl)) builder.WebHost.UseUrls(listen.ControllerUrl);

        var app = builder.Build();
        app.UseForwardedHeaders(new ForwardedHeadersOptions { ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto });
        app.UseMiddleware<ErrorHandlingMiddleware>();

        app.MapGet("/health", (IClock clock, IOptionsMonitor<ServerOptions> server) =>
            Results.Ok(new ApiHealthDto(true, "controller", server.CurrentValue.Version, clock.UtcNow)));

        app.MapGet("/me", async (HttpContext context, ISessionService sessions, CancellationToken ct) =>
        {
            var user = await AuthHelper.RequireUserAsync(context, sessions, ct);
            return Results.Ok(AuthHelper.ToDto(user));
        });

        app.MapGet("/power/status", async (HttpContext context, ISessionService sessions, IServerControlService control, CancellationToken ct) =>
        {
            await AuthHelper.RequireUserAsync(context, sessions, ct);
            return Results.Ok(await control.GetStatusAsync(ct));
        });

        app.MapPost("/power/start", async (HttpContext context, ISessionService sessions, IServerControlService control, CancellationToken ct) =>
        {
            var user = await AuthHelper.RequireUserAsync(context, sessions, ct);
            var ip = context.Connection.RemoteIpAddress?.ToString();
            return Results.Ok(await control.StartAsync(user, ip, ct));
        });

        app.MapPost("/power/stop", async (HttpContext context, ISessionService sessions, IServerControlService control, CancellationToken ct) =>
        {
            var user = await AuthHelper.RequireUserAsync(context, sessions, ct);
            if (!user.IsOwner) throw new ApiException(403, "OWNER_ONLY", "Only the designated owner can stop the application server.");
            var ip = context.Connection.RemoteIpAddress?.ToString();
            return Results.Ok(await control.StopAsync(user, ip, ct));
        });

        await ServiceSetup.InitializeDatabaseAsync(app.Services);

        app.Lifetime.ApplicationStarted.Register(() =>
        {
            _ = Task.Run(async () =>
            {
                try
                {
                    using var scope = app.Services.CreateScope();
                    var control = scope.ServiceProvider.GetRequiredService<IServerControlService>();
                    await control.SyncDesiredStateOnStartupAsync();
                }
                catch (Exception ex)
                {
                    var logger = app.Services.GetRequiredService<ILoggerFactory>().CreateLogger("ControllerHost");
                    logger.LogWarning(ex, "Controller startup sync failed");
                }
            });
        });

        await app.RunAsync();
        return 0;
    }
}
