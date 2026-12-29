using System.Collections.Concurrent;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using LiaoAdmin.Api.Domain;
using LiaoAdmin.Api.Options;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Api.Services;

public sealed record TranslationHealthResult(bool Available, DateTime CheckedAtUtc, string Provider);
public sealed record TranslationProbeResponse(bool Available, string? Error);

public interface ITranslationHealthService
{
    Task<TranslationHealthResult> GetHealthAsync(string provider, CancellationToken cancellationToken = default);
}

public sealed class TranslationHealthService : ITranslationHealthService
{
    private sealed record CacheEntry(TranslationHealthResult Result, DateTime ExpiresAtUtc);
    private static readonly TimeSpan CacheTtl = TimeSpan.FromSeconds(60);
    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IOptionsMonitor<TranslationOptions> _options;
    private readonly IClock _clock;
    private readonly ILogger<TranslationHealthService> _logger;
    private readonly ConcurrentDictionary<string, CacheEntry> _cache = new(StringComparer.OrdinalIgnoreCase);

    public TranslationHealthService(
        IHttpClientFactory httpClientFactory,
        IOptionsMonitor<TranslationOptions> options,
        IClock clock,
        ILogger<TranslationHealthService> logger)
    {
        _httpClientFactory = httpClientFactory;
        _options = options;
        _clock = clock;
        _logger = logger;
    }

    public async Task<TranslationHealthResult> GetHealthAsync(string provider, CancellationToken cancellationToken = default)
    {
        provider = (provider ?? "auto").Trim().ToLowerInvariant();
        if (!AppConstants.IsValidProvider(provider)) provider = "auto";
        var now = _clock.UtcNow;
        if (_cache.TryGetValue(provider, out var cached) && cached.ExpiresAtUtc > now) return cached.Result;

        var available = await ProbeSelectedAsync(provider, cancellationToken);
        var result = new TranslationHealthResult(available, _clock.UtcNow, provider);
        _cache[provider] = new CacheEntry(result, now.Add(CacheTtl));
        return result;
    }

    private async Task<bool> ProbeSelectedAsync(string provider, CancellationToken cancellationToken)
    {
        if (provider == "auto")
        {
            // Keep this in sync with the bridge plugin: "auto" is the free
            // provider chain only. LLM is opt-in and never silently takes over.
            var tasks = new List<Task<TranslationProbeResponse>>
            {
                ProbeAsync("google-dict", cancellationToken),
                ProbeAsync("google-gtx", cancellationToken),
                ProbeAsync("mymemory", cancellationToken)
            };
            var results = await Task.WhenAll(tasks);
            return results.Any(r => r.Available);
        }
        var probe = await ProbeAsync(provider, cancellationToken);
        return probe.Available;
    }

    private async Task<TranslationProbeResponse> ProbeAsync(string provider, CancellationToken cancellationToken)
    {
        using var cts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        cts.CancelAfter(TimeSpan.FromSeconds(6));
        try
        {
            var client = _httpClientFactory.CreateClient("translate");
            switch (provider)
            {
                case "google-dict":
                {
                    var url = "https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=auto&tl=zh-CN&q=" + Uri.EscapeDataString("hello");
                    using var request = new HttpRequestMessage(HttpMethod.Get, url);
                    request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
                    request.Headers.UserAgent.ParseAdd("Mozilla/5.0 (LiaoAdmin Health Check)");
                    using var response = await client.SendAsync(request, cts.Token);
                    var body = await response.Content.ReadAsStringAsync(cts.Token);
                    return response.IsSuccessStatusCode && body.Length > 2 && body.TrimStart().StartsWith('[')
                        ? new TranslationProbeResponse(true, null)
                        : new TranslationProbeResponse(false, $"http {(int)response.StatusCode}");
                }
                case "google-gtx":
                {
                    var url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=zh-CN&dt=t&q=" + Uri.EscapeDataString("hello");
                    using var request = new HttpRequestMessage(HttpMethod.Get, url);
                    request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
                    request.Headers.UserAgent.ParseAdd("Mozilla/5.0 (LiaoAdmin Health Check)");
                    using var response = await client.SendAsync(request, cts.Token);
                    var body = await response.Content.ReadAsStringAsync(cts.Token);
                    return response.IsSuccessStatusCode && body.Length > 2 && body.TrimStart().StartsWith('[')
                        ? new TranslationProbeResponse(true, null)
                        : new TranslationProbeResponse(false, $"http {(int)response.StatusCode}");
                }
                case "mymemory":
                {
                    var url = "https://api.mymemory.translated.net/get?q=hello&langpair=" + Uri.EscapeDataString("en|zh-CN") + "&de=" + Uri.EscapeDataString("bridge@selfice.pw");
                    using var request = new HttpRequestMessage(HttpMethod.Get, url);
                    request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
                    using var response = await client.SendAsync(request, cts.Token);
                    var body = await response.Content.ReadAsStringAsync(cts.Token);
                    if (!response.IsSuccessStatusCode) return new TranslationProbeResponse(false, $"http {(int)response.StatusCode}");
                    using var doc = JsonDocument.Parse(body);
                    var root = doc.RootElement;
                    if (root.TryGetProperty("quotaFinished", out var q) && q.ValueKind == JsonValueKind.True) return new TranslationProbeResponse(false, "quota");
                    var text = root.TryGetProperty("responseData", out var rd) && rd.TryGetProperty("translatedText", out var tt) ? tt.GetString() : null;
                    return !string.IsNullOrWhiteSpace(text) && !text.Contains("MYMEMORY WARNING", StringComparison.OrdinalIgnoreCase)
                        ? new TranslationProbeResponse(true, null)
                        : new TranslationProbeResponse(false, "empty");
                }
                case "llm":
                {
                    var key = await GetLlmKeyAsync(cts.Token);
                    if (string.IsNullOrWhiteSpace(key)) return new TranslationProbeResponse(false, "no key");
                    var o = _options.CurrentValue;
                    var payload = new
                    {
                        model = o.LlmModel,
                        messages = new[] { new { role = "user", content = "Translate the word 'hello' into Chinese. Reply with only the translation." } },
                        temperature = 0,
                        max_tokens = 16,
                        stream = false,
                        thinking = new { type = "disabled" }
                    };
                    using var request = new HttpRequestMessage(HttpMethod.Post, $"{o.LlmApiBase.TrimEnd('/')}/chat/completions")
                    {
                        Content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json")
                    };
                    request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", key);
                    using var response = await client.SendAsync(request, cts.Token);
                    if (!response.IsSuccessStatusCode) return new TranslationProbeResponse(false, $"http {(int)response.StatusCode}");
                    var body = await response.Content.ReadAsStringAsync(cts.Token);
                    using var doc = JsonDocument.Parse(body);
                    var content = doc.RootElement.GetProperty("choices")[0].GetProperty("message").TryGetProperty("content", out var c) ? c.GetString() : null;
                    return !string.IsNullOrWhiteSpace(content) ? new TranslationProbeResponse(true, null) : new TranslationProbeResponse(false, "empty");
                }
                default:
                    return new TranslationProbeResponse(false, "unknown");
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
        {
            _logger.LogDebug(ex, "Translation provider {Provider} probe failed", provider);
            return new TranslationProbeResponse(false, ex is OperationCanceledException ? "timeout" : ex.GetType().Name);
        }
    }

    private async Task<string> GetLlmKeyAsync(CancellationToken cancellationToken)
    {
        var o = _options.CurrentValue;
        if (!string.IsNullOrWhiteSpace(o.LlmApiKey)) return o.LlmApiKey.Trim();
        if (!string.IsNullOrWhiteSpace(o.LlmApiKeyFile) && File.Exists(o.LlmApiKeyFile))
        {
            try
            {
                return (await File.ReadAllTextAsync(o.LlmApiKeyFile, cancellationToken)).Trim();
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                _logger.LogDebug(ex, "Failed to read LLM API key file");
            }
        }
        return "";
    }
}
