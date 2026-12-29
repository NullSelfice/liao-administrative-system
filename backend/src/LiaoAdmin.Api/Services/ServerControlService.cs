using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public interface IServerControlService
{
    Task<ServerPowerStatusDto> GetStatusAsync(CancellationToken cancellationToken = default);
    Task<PowerActionResultDto> StartAsync(AuthenticatedUser actor, string? ip, CancellationToken cancellationToken = default);
    Task<PowerActionResultDto> StopAsync(AuthenticatedUser actor, string? ip, CancellationToken cancellationToken = default);
    Task SyncDesiredStateOnStartupAsync(CancellationToken cancellationToken = default);
}

public sealed class ServerControlService : IServerControlService
{
    private readonly IProcessRunner _processRunner;
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IOptionsMonitor<ControlOptions> _options;
    private readonly ISettingsService _settings;
    private readonly IAuditService _audit;
    private readonly IClock _clock;
    private readonly ILogger<ServerControlService> _logger;

    public ServerControlService(
        IProcessRunner processRunner,
        IHttpClientFactory httpClientFactory,
        IOptionsMonitor<ControlOptions> options,
        ISettingsService settings,
        IAuditService audit,
        IClock clock,
        ILogger<ServerControlService> logger)
    {
        _processRunner = processRunner;
        _httpClientFactory = httpClientFactory;
        _options = options;
        _settings = settings;
        _audit = audit;
        _clock = clock;
        _logger = logger;
    }

    public async Task<ServerPowerStatusDto> GetStatusAsync(CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var serviceActive = await IsServiceActiveAsync(cancellationToken);
        var healthOk = serviceActive && await IsHealthOkAsync(cancellationToken);
        var desired = (await _settings.GetAsync(cancellationToken)).ServerDesiredOnline;
        var online = serviceActive && healthOk;
        var state = online ? "online" : (serviceActive ? "starting" : "offline");
        return new ServerPowerStatusDto(online, serviceActive, desired, true, state, _clock.UtcNow);
    }

    public async Task<PowerActionResultDto> StartAsync(AuthenticatedUser actor, string? ip, CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        if (!o.ManageApiService)
        {
            throw new ApiException(409, "SERVER_CONTROL_DISABLED", "Server control is disabled in this environment.");
        }

        await _settings.SetServerDesiredOnlineAsync(true, actor.DiscordId, cancellationToken);
        var status = await GetStatusAsync(cancellationToken);
        if (status.Online)
        {
            await _audit.LogAsync(actor.DiscordId, "server.start", "already_online", null, ip, cancellationToken);
            return new PowerActionResultDto(true, true, "already_online", status.State);
        }

        if (!status.ServiceActive)
        {
            var result = await RunSystemctlAsync("start", o.ApiServiceName, cancellationToken);
            if (result.ExitCode != 0)
            {
                _logger.LogWarning("Failed to start API service: {Err}", result.StdErr);
                await _audit.LogAsync(actor.DiscordId, "server.start", "failed", result.StdErr, ip, cancellationToken);
                throw new ApiException(502, "SERVER_START_FAILED", "The application server could not be started.");
            }
        }

        for (var i = 0; i < 30; i++)
        {
            await Task.Delay(TimeSpan.FromMilliseconds(700), cancellationToken);
            status = await GetStatusAsync(cancellationToken);
            if (status.Online)
            {
                await _audit.LogAsync(actor.DiscordId, "server.start", "ok", null, ip, cancellationToken);
                return new PowerActionResultDto(true, true, "started", status.State);
            }
        }

        await _audit.LogAsync(actor.DiscordId, "server.start", "timeout", null, ip, cancellationToken);
        throw new ApiException(502, "SERVER_START_TIMEOUT", "The application server did not become ready in time.");
    }

    public async Task<PowerActionResultDto> StopAsync(AuthenticatedUser actor, string? ip, CancellationToken cancellationToken = default)
    {
        if (!actor.IsOwner)
        {
            throw new ApiException(403, "OWNER_ONLY", "Only the designated owner can stop the application server.");
        }
        var o = _options.CurrentValue;
        if (!o.ManageApiService)
        {
            throw new ApiException(409, "SERVER_CONTROL_DISABLED", "Server control is disabled in this environment.");
        }

        await _settings.SetServerDesiredOnlineAsync(false, actor.DiscordId, cancellationToken);
        var active = await IsServiceActiveAsync(cancellationToken);
        if (!active)
        {
            await _audit.LogAsync(actor.DiscordId, "server.stop", "already_offline", null, ip, cancellationToken);
            return new PowerActionResultDto(true, false, "already_offline", "offline");
        }

        var result = await RunSystemctlAsync("stop", o.ApiServiceName, cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("Failed to stop API service: {Err}", result.StdErr);
            await _audit.LogAsync(actor.DiscordId, "server.stop", "failed", result.StdErr, ip, cancellationToken);
            throw new ApiException(502, "SERVER_STOP_FAILED", "The application server could not be stopped.");
        }

        for (var i = 0; i < 15; i++)
        {
            await Task.Delay(TimeSpan.FromMilliseconds(500), cancellationToken);
            if (!await IsServiceActiveAsync(cancellationToken))
            {
                await _audit.LogAsync(actor.DiscordId, "server.stop", "ok", null, ip, cancellationToken);
                return new PowerActionResultDto(true, false, "stopped", "offline");
            }
        }
        throw new ApiException(502, "SERVER_STOP_TIMEOUT", "The application server is still shutting down.");
    }

    public async Task SyncDesiredStateOnStartupAsync(CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        if (!o.ManageApiService || !o.StartupSync) return;
        try
        {
            var desired = (await _settings.GetAsync(cancellationToken)).ServerDesiredOnline;
            var active = await IsServiceActiveAsync(cancellationToken);
            if (desired && !active)
            {
                var result = await RunSystemctlAsync("start", o.ApiServiceName, cancellationToken);
                _logger.LogInformation("Startup sync: started API service (exit {Exit})", result.ExitCode);
            }
            else if (!desired && active)
            {
                var result = await RunSystemctlAsync("stop", o.ApiServiceName, cancellationToken);
                _logger.LogInformation("Startup sync: stopped API service (exit {Exit})", result.ExitCode);
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogWarning(ex, "Startup state sync failed");
        }
    }

    private async Task<bool> IsServiceActiveAsync(CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        var result = await RunSystemctlAsync("is-active", o.ApiServiceName, cancellationToken);
        if (result.ExitCode != 0) return false;
        var first = result.StdOut.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault()?.Trim() ?? "";
        return string.Equals(first, "active", StringComparison.OrdinalIgnoreCase);
    }

    private async Task<bool> IsHealthOkAsync(CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        try
        {
            using var cts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            cts.CancelAfter(TimeSpan.FromSeconds(3));
            var client = _httpClientFactory.CreateClient("local");
            using var response = await client.GetAsync(o.ApiHealthUrl, cts.Token);
            return response.IsSuccessStatusCode;
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
        {
            return false;
        }
    }

    private async Task<ProcessResult> RunSystemctlAsync(string action, string serviceName, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        var args = new List<string> { action };
        if (action != "is-active") args.Add("--no-pager");
        args.Add(serviceName);
        return await _processRunner.RunAsync(o.SystemctlPath, args, TimeSpan.FromSeconds(20), cancellationToken);
    }
}
