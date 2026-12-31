using System.Globalization;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.Json.Serialization.Metadata;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public interface IOctoberService
{
    Task<OctoberStateDto> GetStatusAsync(CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetTownWatchEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetReportEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetResponderEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetTownWatchListAsync(IEnumerable<string>? towns, string actorDiscordId, CancellationToken cancellationToken = default);
    Task<OctoberStateDto> SetNationsListAsync(IEnumerable<string>? nations, string actorDiscordId, CancellationToken cancellationToken = default);
}

public sealed class OctoberService : IOctoberService
{
    private const int MaxListItems = 200;
    private const int MaxItemLength = 64;
    private static readonly StringComparer ItemComparer = StringComparer.OrdinalIgnoreCase;
    private static readonly SemaphoreSlim FileGate = new(1, 1);
    private static readonly JsonSerializerOptions WriteOptions = new()
    {
        WriteIndented = true,
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
        TypeInfoResolver = new DefaultJsonTypeInfoResolver()
    };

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
        var citizenActiveTask = RunSystemctlAsync("is-active", new[] { o.CitizenService }, cancellationToken);
        var citizenEnabledTask = RunSystemctlAsync("is-enabled", new[] { o.CitizenService }, cancellationToken);
        var timerActiveTask = RunSystemctlAsync("is-active", new[] { o.DailyTimer }, cancellationToken);
        var timerEnabledTask = RunSystemctlAsync("is-enabled", new[] { o.DailyTimer }, cancellationToken);
        var watchTask = ReadObjectAsync(o.TownWatchFile, "towns_watch.json", cancellationToken);
        var nationsTask = ReadObjectAsync(o.NationsFile, "nations.json", cancellationToken);
        await Task.WhenAll(citizenActiveTask, citizenEnabledTask, timerActiveTask, timerEnabledTask, watchTask, nationsTask);

        var cActive = IsState(citizenActiveTask.Result, "active");
        var cEnabled = IsState(citizenEnabledTask.Result, "enabled");
        var tActive = IsState(timerActiveTask.Result, "active");
        var tEnabled = IsState(timerEnabledTask.Result, "enabled");
        var reportEnabled = tActive && tEnabled;
        var responderEnabled = cActive && cEnabled;
        var watch = watchTask.Result;
        var nations = nationsTask.Result;
        var townWatchEnabled = ReadBool(watch, "enabled", true);
        var townWatchList = ReadStringList(watch, "towns", "towns_watch.json");
        var nationList = ReadStringList(nations, "nations", "nations.json");

        return new OctoberStateDto(
            reportEnabled && responderEnabled,
            cActive,
            cEnabled,
            tActive,
            tEnabled,
            townWatchEnabled,
            townWatchEnabled && reportEnabled,
            reportEnabled,
            tActive,
            responderEnabled,
            cActive,
            townWatchList,
            nationList);
    }

    public async Task<OctoberStateDto> SetEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var result = await RunSystemctlAsync(enabled ? "enable" : "disable", new[] { "--now", o.CitizenService, o.DailyTimer }, cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("October master switch failed: enabled={Enabled} stdErr={Err}", enabled, result.StdErr);
            throw new ApiException(502, "OCTOBER_TOGGLE_FAILED", "October services could not be toggled.");
        }

        // The master switch is the one-tap enable/disable for every part of
        // October, including the town watch step inside the daily pipeline.
        await UpdateTownWatchAsync(actorDiscordId, obj => obj["enabled"] = enabled, cancellationToken);
        await Task.Delay(TimeSpan.FromMilliseconds(700), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    public async Task<OctoberStateDto> SetTownWatchEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        await UpdateTownWatchAsync(actorDiscordId, obj => obj["enabled"] = enabled, cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    public async Task<OctoberStateDto> SetReportEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var result = await RunSystemctlAsync(enabled ? "enable" : "disable", new[] { "--now", o.DailyTimer }, cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("October daily report toggle failed: enabled={Enabled} stdErr={Err}", enabled, result.StdErr);
            throw new ApiException(502, "OCTOBER_TOGGLE_FAILED", "The daily report timer could not be toggled.");
        }
        await Task.Delay(TimeSpan.FromMilliseconds(500), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    public async Task<OctoberStateDto> SetResponderEnabledAsync(bool enabled, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        var o = _options.CurrentValue;
        var result = await RunSystemctlAsync(enabled ? "enable" : "disable", new[] { "--now", o.CitizenService }, cancellationToken);
        if (result.ExitCode != 0)
        {
            _logger.LogWarning("October responder toggle failed: enabled={Enabled} stdErr={Err}", enabled, result.StdErr);
            throw new ApiException(502, "OCTOBER_TOGGLE_FAILED", "The responder service could not be toggled.");
        }
        await Task.Delay(TimeSpan.FromMilliseconds(500), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    public async Task<OctoberStateDto> SetTownWatchListAsync(IEnumerable<string>? towns, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        var normalized = NormalizeList(towns, "towns_watch.json");
        await UpdateTownWatchAsync(actorDiscordId, obj => obj["towns"] = ToJsonArray(normalized), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    public async Task<OctoberStateDto> SetNationsListAsync(IEnumerable<string>? nations, string actorDiscordId, CancellationToken cancellationToken = default)
    {
        var normalized = NormalizeList(nations, "nations.json");
        await UpdateJsonAsync(_options.CurrentValue.NationsFile, "nations.json", actorDiscordId,
            obj => obj["nations"] = ToJsonArray(normalized), cancellationToken);
        return await GetStatusAsync(cancellationToken);
    }

    private Task UpdateTownWatchAsync(string actorDiscordId, Action<JsonObject> mutate, CancellationToken cancellationToken)
        => UpdateJsonAsync(_options.CurrentValue.TownWatchFile, "towns_watch.json", actorDiscordId, mutate, cancellationToken);

    private async Task UpdateJsonAsync(string configuredPath, string label, string actorDiscordId, Action<JsonObject> mutate, CancellationToken cancellationToken)
    {
        var path = ResolvePath(configuredPath);
        await FileGate.WaitAsync(cancellationToken);
        try
        {
            var obj = await ReadObjectAsync(path, label, cancellationToken) ?? new JsonObject();
            mutate(obj);
            // Keep the metadata used by the other AI-admin tools in the same
            // shape. Append (rather than overwrite) updated_by so the manual
            // change history recorded by the leader/mod tools is preserved.
            var stamp = DateTimeOffset.UtcNow.ToOffset(TimeSpan.FromHours(8)).ToString("yyyy-MM-ddTHH:mm:sszzz", CultureInfo.InvariantCulture);
            obj["updated_at"] = stamp;
            var attribution = $"Liao Administrative System（Discord {actorDiscordId}, {stamp}）";
            var previous = obj["updated_by"] is JsonValue previousValue && previousValue.TryGetValue<string>(out var prior) ? prior.Trim() : "";
            obj["updated_by"] = previous.Length == 0 ? attribution : $"{previous}；{attribution}";
            await WriteObjectAsync(path, obj, cancellationToken);
        }
        finally
        {
            FileGate.Release();
        }
    }

    private static string ResolvePath(string configuredPath)
    {
        if (string.IsNullOrWhiteSpace(configuredPath))
        {
            throw new ApiException(500, "OCTOBER_CONFIG_MISSING", "October watch file path is not configured.");
        }
        return Path.GetFullPath(configuredPath);
    }

    private static async Task<JsonObject?> ReadObjectAsync(string configuredPath, string label, CancellationToken cancellationToken)
    {
        if (string.IsNullOrWhiteSpace(configuredPath)) return null;
        var path = ResolvePath(configuredPath);
        if (!File.Exists(path)) return null;
        try
        {
            var text = await File.ReadAllTextAsync(path, Encoding.UTF8, cancellationToken);
            var node = JsonNode.Parse(text);
            if (node is not JsonObject obj)
            {
                throw new ApiException(502, "OCTOBER_CONFIG_INVALID", $"{label} must contain a JSON object.");
            }
            return obj;
        }
        catch (ApiException)
        {
            throw;
        }
        catch (Exception ex) when (ex is JsonException or IOException or UnauthorizedAccessException)
        {
            throw new ApiException(502, "OCTOBER_CONFIG_INVALID", $"{label} could not be read: {ex.Message}");
        }
    }

    private static async Task WriteObjectAsync(string path, JsonObject obj, CancellationToken cancellationToken)
    {
        var dir = Path.GetDirectoryName(path);
        if (!string.IsNullOrWhiteSpace(dir)) Directory.CreateDirectory(dir);
        var temp = $"{path}.tmp-{Guid.NewGuid():N}";
        try
        {
            var json = obj.ToJsonString(WriteOptions) + "\n";
            await File.WriteAllTextAsync(temp, json, new UTF8Encoding(false), cancellationToken);
            if (!OperatingSystem.IsWindows() && File.Exists(path))
            {
                // towns_watch.json is mode 600 on the server; an atomic replace
                // must not silently widen its permissions to the process umask.
                File.SetUnixFileMode(temp, File.GetUnixFileMode(path));
            }
            File.Move(temp, path, overwrite: true);
        }
        finally
        {
            if (File.Exists(temp))
            {
                try { File.Delete(temp); } catch { /* best-effort temp cleanup */ }
            }
        }
    }

    private static JsonValue? GetProperty(JsonObject? obj, string name)
        => obj is not null && obj.TryGetPropertyValue(name, out var node) ? node as JsonValue : null;

    private static bool ReadBool(JsonObject? obj, string name, bool fallback)
    {
        var value = GetProperty(obj, name);
        if (value is null) return fallback;
        if (value.TryGetValue<bool>(out var boolValue)) return boolValue;
        throw new ApiException(502, "OCTOBER_CONFIG_INVALID", $"{name} must be true or false.");
    }

    private static List<string> ReadStringList(JsonObject? obj, string property, string label)
    {
        var result = new List<string>();
        if (obj is null || !obj.TryGetPropertyValue(property, out var node) || node is null) return result;
        if (node is not JsonArray array)
        {
            throw new ApiException(502, "OCTOBER_CONFIG_INVALID", $"{label} field '{property}' must be an array.");
        }
        var seen = new HashSet<string>(ItemComparer);
        foreach (var entry in array)
        {
            if (entry is not JsonValue value || !value.TryGetValue<string>(out var raw))
            {
                throw new ApiException(502, "OCTOBER_CONFIG_INVALID", $"{label} field '{property}' must contain only strings.");
            }
            var item = raw.Trim();
            if (item.Length > 0 && seen.Add(item)) result.Add(item);
        }
        return result;
    }

    private static List<string> NormalizeList(IEnumerable<string>? items, string label)
    {
        if (items is null)
        {
            throw new ApiException(400, "OCTOBER_LIST_INVALID", $"{label} list is required.");
        }
        var result = new List<string>();
        var seen = new HashSet<string>(ItemComparer);
        foreach (var raw in items)
        {
            var item = (raw ?? string.Empty).Trim();
            if (item.Length == 0) continue;
            if (item.Length > MaxItemLength || item.Any(char.IsControl))
            {
                throw new ApiException(400, "OCTOBER_LIST_INVALID", $"An entry in {label} is invalid.");
            }
            if (seen.Add(item)) result.Add(item);
        }
        if (result.Count == 0)
        {
            throw new ApiException(400, "OCTOBER_LIST_INVALID", $"{label} must contain at least one entry.");
        }
        if (result.Count > MaxListItems)
        {
            throw new ApiException(400, "OCTOBER_LIST_INVALID", $"{label} may contain at most {MaxListItems} entries.");
        }
        return result;
    }

    private static JsonArray ToJsonArray(IEnumerable<string> values)
    {
        var array = new JsonArray();
        foreach (var value in values) array.Add(value);
        return array;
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
