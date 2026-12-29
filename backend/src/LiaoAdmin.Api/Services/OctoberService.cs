using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public interface IOctoberService
{
    Task<OctoberStateDto> GetStatusAsync(CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetEnabledAsync(bool enabled, CancellationToken cancellationToken = default);
}

public sealed class OctoberService : IOctoberService
{
    private readonly IProcessRunner _processRunner;
    private readonly IOptionsMonitor<OctoberOptions> _options;
    private readonly ILogger<OctoberService> _logger;

    public OctoberService(IProcessRunner processRunner, IOptionsMonitor<OctoberOptions> options, ILogger<OctoberService> logger)
    {
        _processRunner = processRunner;
        _options = options;
        _logger = logger;
    }

    public async Task<OctoberStateDto> GetStatusAsync(CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var citizenActive = RunSystemctlAsync("is-active", new[] { o.CitizenService }, cancellationToken);
        var citizenEnabled = RunSystemctlAsync("is-enabled", new[] { o.CitizenService }, cancellationToken);
        var timerActive = RunSystemctlAsync("is-active", new[] { o.DailyTimer }, cancellationToken);
        var timerEnabled = RunSystemctlAsync("is-enabled", new[] { o.DailyTimer }, cancellationToken);
        var results = await Task.WhenAll(citizenActive, citizenEnabled, timerActive, timerEnabled);

        var cActive = IsState(results[0], "active");
        var cEnabled = IsState(results[1], "enabled");
        var tActive = IsState(results[2], "active");
        var tEnabled = IsState(results[3], "enabled");
        return new OctoberStateDto(cActive && tActive, cActive, cEnabled, tActive, tEnabled);
    }

    public async Task<OctoberStateDto> SetEnabledAsync(bool enabled, CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        if (enabled)
        {
            var result = await RunSystemctlAsync("enable", new[] { "--now", o.CitizenService, o.DailyTimer }, cancellationToken);
            if (result.ExitCode != 0)
            {
                _logger.LogWarning("October enable failed: {Err}", result.StdErr);
                throw new ApiException(502, "OCTOBER_TOGGLE_FAILED", "October services could not be enabled.");
            }
        }
        else
        {
            var stop = await RunSystemctlAsync("stop", new[] { o.CitizenService, o.DailyTimer }, cancellationToken);
            var disable = await RunSystemctlAsync("disable", new[] { o.CitizenService, o.DailyTimer }, cancellationToken);
            if (stop.ExitCode != 0 || disable.ExitCode != 0)
            {
                _logger.LogWarning("October disable failed: stop={StopErr} disable={DisableErr}", stop.StdErr, disable.StdErr);
                throw new ApiException(502, "OCTOBER_TOGGLE_FAILED", "October services could not be disabled.");
            }
        }
        await Task.Delay(TimeSpan.FromMilliseconds(700), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    private async Task<ProcessResult> RunSystemctlAsync(string action, string[] targets, CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        var args = new List<string> { action };
        args.AddRange(targets);
        return await _processRunner.RunAsync(o.SystemctlPath, args, TimeSpan.FromSeconds(20), cancellationToken);
    }

    private static bool IsState(ProcessResult result, string expected)
    {
        if (result.ExitCode != 0) return false;
        var first = result.StdOut.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).FirstOrDefault()?.Trim() ?? "";
        return string.Equals(first, expected, StringComparison.OrdinalIgnoreCase);
    }
}
