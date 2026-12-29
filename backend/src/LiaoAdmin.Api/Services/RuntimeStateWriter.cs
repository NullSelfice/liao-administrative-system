using System.Text;
using System.Text.Json;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record RuntimeTranslationState(IReadOnlyDictionary<string, bool> Pairs, string Provider);

public sealed record RuntimeInteropState(bool QqDiscordEnabled, bool DiscordInterconnectEnabled);

public sealed record RuntimeState(int Version, DateTime UpdatedAtUtc, RuntimeTranslationState Translation, RuntimeInteropState Interop);

public interface IRuntimeStateWriter
{
    Task WriteAsync(RuntimeState state, CancellationToken cancellationToken = default);
}

public sealed class RuntimeStateWriter : IRuntimeStateWriter
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        WriteIndented = true
    };

    private readonly IOptionsMonitor<PathsOptions> _paths;
    private readonly ILogger<RuntimeStateWriter> _logger;

    public RuntimeStateWriter(IOptionsMonitor<PathsOptions> paths, ILogger<RuntimeStateWriter> logger)
    {
        _paths = paths;
        _logger = logger;
    }

    public async Task WriteAsync(RuntimeState state, CancellationToken cancellationToken = default)
    {
        var path = _paths.CurrentValue.KoishiRuntimePath;
        if (string.IsNullOrWhiteSpace(path)) return;

        try
        {
            var directory = Path.GetDirectoryName(Path.GetFullPath(path));
            if (!string.IsNullOrWhiteSpace(directory))
            {
                Directory.CreateDirectory(directory);
            }

            var temp = path + ".tmp-" + Guid.NewGuid().ToString("N");
            var json = JsonSerializer.Serialize(state, JsonOptions);
            await File.WriteAllTextAsync(temp, json, new UTF8Encoding(false), cancellationToken);
            File.Move(temp, path, overwrite: true);
            _logger.LogInformation("Runtime state written to {Path}", path);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to write runtime state to {Path}", path);
            throw;
        }
    }
}
