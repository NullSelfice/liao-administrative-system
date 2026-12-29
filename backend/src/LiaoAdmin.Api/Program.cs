using System.Text.Json;
using LiaoAdmin.Api.Data;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

var mode = ResolveMode(args);
if (mode == "controller")
{
    return await ControllerHost.RunAsync(args);
}
return await ApiHost.RunAsync(args);

static string ResolveMode(string[] args)
{
    var argMode = args.FirstOrDefault(a => a.StartsWith("--mode=", StringComparison.OrdinalIgnoreCase));
    if (argMode is not null)
    {
        var value = argMode[(argMode.IndexOf('=') + 1)..].Trim().ToLowerInvariant();
        if (value.Length > 0) return value;
    }
    var index = Array.FindIndex(args, a => string.Equals(a, "--mode", StringComparison.OrdinalIgnoreCase));
    if (index >= 0 && index + 1 < args.Length)
    {
        return args[index + 1].Trim().ToLowerInvariant();
    }
    return (Environment.GetEnvironmentVariable("LIAO_ADMIN_MODE") ?? "api").Trim().ToLowerInvariant();
}

internal static class ServiceSetup
{
    public static void AddLiaoAdminCore(IServiceCollection services, IConfiguration configuration)
    {
        services.Configure<DiscordOptions>(configuration.GetSection("Discord"));
        services.Configure<ServerOptions>(configuration.GetSection("Server"));
        services.Configure<ListenOptions>(configuration.GetSection("Listen"));
        services.Configure<PathsOptions>(configuration.GetSection("Paths"));
        services.Configure<ControlOptions>(configuration.GetSection("Control"));
        services.Configure<NapCatOptions>(configuration.GetSection("NapCat"));
        services.Configure<OctoberOptions>(configuration.GetSection("October"));
        services.Configure<UpdateOptions>(configuration.GetSection("Update"));
        services.Configure<TranslationOptions>(configuration.GetSection("Translation"));

        services.AddSingleton<IClock, SystemClock>();
        services.AddSingleton<IProcessRunner, ProcessRunner>();
        services.AddSingleton<IRuntimeStateWriter, RuntimeStateWriter>();
        services.AddSingleton<IQrTicketService, QrTicketService>();

        services.AddScoped<AppDbContext>(sp =>
        {
            var paths = sp.GetRequiredService<IOptionsMonitor<PathsOptions>>().CurrentValue;
            var dbPath = Path.GetFullPath(paths.DatabasePath);
            var dir = Path.GetDirectoryName(dbPath);
            if (!string.IsNullOrWhiteSpace(dir)) Directory.CreateDirectory(dir);
            var conn = new SqliteConnectionStringBuilder
            {
                DataSource = dbPath,
                Cache = SqliteCacheMode.Shared,
                DefaultTimeout = 10
            }.ToString();
            var builder = new DbContextOptionsBuilder<AppDbContext>();
            builder.UseSqlite(conn);
            return new AppDbContext(builder.Options);
        });

        services.AddScoped<ISettingsService, SettingsService>();
        services.AddScoped<IDiscordService, DiscordService>();
        services.AddScoped<ISessionService, SessionService>();
        services.AddScoped<IAuthService, AuthService>();
        // Singleton: NapCat WebUI credential cache and auth backoff must live
        // across requests; scoped registration caused a fresh WebUI login on
        // every poll and tripped NapCat's loginRate limit.
        services.AddSingleton<INapCatService, NapCatService>();
        services.AddScoped<IOctoberService, OctoberService>();
        services.AddSingleton<ITranslationHealthService, TranslationHealthService>();
        services.AddScoped<IUpdateService, UpdateService>();
        services.AddScoped<IAuditService, AuditService>();
        services.AddScoped<IServerControlService, ServerControlService>();

        services.AddHttpClient("discord", c => c.Timeout = TimeSpan.FromSeconds(20));
        services.AddHttpClient("napcat", c => c.Timeout = TimeSpan.FromSeconds(20));
        services.AddHttpClient("translate", c => c.Timeout = TimeSpan.FromSeconds(10));
        services.AddHttpClient("github", c => c.Timeout = TimeSpan.FromSeconds(20));
        services.AddHttpClient("local", c => c.Timeout = TimeSpan.FromSeconds(10));
    }

    public static async Task InitializeDatabaseAsync(IServiceProvider services)
    {
        using var scope = services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        await db.Database.MigrateAsync();
        await db.Database.ExecuteSqlRawAsync("PRAGMA journal_mode=WAL;");
        await db.Database.ExecuteSqlRawAsync("PRAGMA busy_timeout=10000;");
    }
}

internal static class ApiHost
{
    public static async Task<int> RunAsync(string[] args)
    {
        var builder = WebApplication.CreateBuilder(args);
        builder.Configuration.AddEnvironmentVariables(prefix: "LIAO_ADMIN_");
        builder.WebHost.ConfigureKestrel(o => o.AddServerHeader = false);
        ServiceSetup.AddLiaoAdminCore(builder.Services, builder.Configuration);

        builder.Services.AddControllers().ConfigureApiBehaviorOptions(options =>
        {
            options.InvalidModelStateResponseFactory = context =>
            {
                var details = context.ModelState
                    .Where(kv => kv.Value is not null && kv.Value.Errors.Count > 0)
                    .ToDictionary(
                        kv => kv.Key,
                        kv => kv.Value!.Errors.Select(e => string.IsNullOrWhiteSpace(e.ErrorMessage) ? e.Exception?.Message ?? "Invalid value." : e.ErrorMessage).ToArray());
                var body = new ApiErrorEnvelope(new ApiErrorBody("VALIDATION_FAILED", "Request validation failed.", details, context.HttpContext.TraceIdentifier));
                return new BadRequestObjectResult(body);
            };
        });

        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.AddPolicy("auth", context =>
                System.Threading.RateLimiting.RateLimitPartition.GetFixedWindowLimiter(
                    context.Connection.RemoteIpAddress?.ToString() ?? "unknown",
                    _ => new System.Threading.RateLimiting.FixedWindowRateLimiterOptions
                    {
                        PermitLimit = 40,
                        Window = TimeSpan.FromMinutes(1),
                        QueueLimit = 0,
                        AutoReplenishment = true
                    }));
        });

        var listen = builder.Configuration.GetSection("Listen").Get<ListenOptions>() ?? new ListenOptions();
        if (!string.IsNullOrWhiteSpace(listen.ApiUrl)) builder.WebHost.UseUrls(listen.ApiUrl);

        var app = builder.Build();
        app.UseForwardedHeaders(new ForwardedHeadersOptions { ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto });
        app.UseMiddleware<ErrorHandlingMiddleware>();
        app.UseRateLimiter();
        app.MapControllers();

        await ServiceSetup.InitializeDatabaseAsync(app.Services);
        using (var scope = app.Services.CreateScope())
        {
            var settings = scope.ServiceProvider.GetRequiredService<ISettingsService>();
            await settings.SyncRuntimeFileAsync();
        }

        await app.RunAsync();
        return 0;
    }
}

public partial class Program { }
