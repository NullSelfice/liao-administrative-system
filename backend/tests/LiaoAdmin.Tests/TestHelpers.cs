using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Data;
using LiaoAdmin.Api.Services;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace LiaoAdmin.Tests;

internal sealed class FakeClock : IClock
{
    public DateTime UtcNow { get; set; } = new(2026, 12, 29, 12, 0, 0, DateTimeKind.Utc);
}

internal sealed class TestOptionsMonitor<T> : IOptionsMonitor<T>
{
    public TestOptionsMonitor(T value) { CurrentValue = value; }
    public T CurrentValue { get; }
    public T Get(string? name) => CurrentValue;
    public IDisposable? OnChange(Action<T, string?> listener) => null;
}

internal sealed class SqliteTestDb : IDisposable
{
    private readonly SqliteConnection _connection;
    public AppDbContext Db { get; }

    public SqliteTestDb()
    {
        _connection = new SqliteConnection("Data Source=:memory:");
        _connection.Open();
        var options = new DbContextOptionsBuilder<AppDbContext>().UseSqlite(_connection).Options;
        Db = new AppDbContext(options);
        Db.Database.EnsureCreated();
    }

    public AppDbContext NewContext()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>().UseSqlite(_connection).Options;
        return new AppDbContext(options);
    }

    public void Dispose()
    {
        Db.Dispose();
        _connection.Dispose();
    }
}

internal sealed class FakeDiscordService : IDiscordService
{
    public DiscordOAuthUser User { get; set; } = new("111", "tester", "Tester", null);
    public DiscordGuildMember Member { get; set; } = new(true, "Guild Nick", new[] { "1549195678855725158" });
    public Exception? ExchangeException { get; set; }
    public Exception? MemberException { get; set; }
    public string? LastState { get; private set; }
    public string? LastCodeChallenge { get; private set; }

    public string BuildAuthorizeUrl(string state, string codeChallenge)
    {
        LastState = state;
        LastCodeChallenge = codeChallenge;
        return $"https://discord.test/oauth2/authorize?state={state}&code_challenge={codeChallenge}";
    }

    public Task<DiscordTokenResult> ExchangeCodeAsync(string code, string codeVerifier, CancellationToken cancellationToken)
    {
        if (ExchangeException is not null) throw ExchangeException;
        return Task.FromResult(new DiscordTokenResult("access-token", "Bearer", 3600));
    }

    public Task<DiscordOAuthUser> GetCurrentUserAsync(string accessToken, CancellationToken cancellationToken)
        => Task.FromResult(User);

    public Task<DiscordGuildMember> GetGuildMemberAsync(string userId, CancellationToken cancellationToken)
    {
        if (MemberException is not null) throw MemberException;
        return Task.FromResult(Member);
    }
}

internal sealed class FakeSessionService : ISessionService
{
    public Task<(string Token, DateTime ExpiresAtUtc)> CreateSessionAsync(AdminUser user, string? ip, CancellationToken cancellationToken = default)
        => Task.FromResult(("session-token", new DateTime(2027, 1, 28, 0, 0, 0, DateTimeKind.Utc)));

    public Task<AuthenticatedUser?> ValidateAsync(string token, CancellationToken cancellationToken = default)
        => Task.FromResult<AuthenticatedUser?>(null);

    public Task RevokeAsync(string token, CancellationToken cancellationToken = default) => Task.CompletedTask;

    public string? GetBearerToken(Microsoft.AspNetCore.Http.HttpRequest request) => null;
}

internal sealed class FakeNapCatService : INapCatService
{
    public Task<NapCatServiceDto> GetContainerStatusAsync(CancellationToken cancellationToken = default)
        => Task.FromResult(new NapCatServiceDto(true, "running", "id", null));
    public Task<NapCatServiceDto> StartContainerAsync(CancellationToken cancellationToken = default)
        => Task.FromResult(new NapCatServiceDto(true, "running", "id", null));
    public Task<QqAccountDto> GetQqStatusAsync(CancellationToken cancellationToken = default)
        => Task.FromResult(new QqAccountDto(true, true, false, "Selfice", "1708718284", null));
    public Task<bool> TryQuickLoginAsync(CancellationToken cancellationToken = default) => Task.FromResult(true);
    public Task<QrTicketStatusDto> GetQrStatusAsync(CancellationToken cancellationToken = default)
        => Task.FromResult(new QrTicketStatusDto("success", null, null));
}

internal sealed class FakeSystemctlRunner : IProcessRunner
{
    public HashSet<string> Active { get; } = new(StringComparer.Ordinal);
    public HashSet<string> Enabled { get; } = new(StringComparer.Ordinal);
    public bool FailToggles { get; set; }
    public List<string[]> Calls { get; } = new();

    public Task<ProcessResult> RunAsync(string fileName, IReadOnlyList<string> args, TimeSpan timeout, CancellationToken cancellationToken = default)
    {
        var call = args.ToArray();
        Calls.Add(call);
        if (call.Length == 0) return Task.FromResult(new ProcessResult(1, "", "missing action", false));
        if (FailToggles && (call[0] == "enable" || call[0] == "disable"))
        {
            return Task.FromResult(new ProcessResult(1, "", "systemctl failed", false));
        }
        var targets = call.Skip(1).Where(a => !a.StartsWith("--")).ToArray();
        var now = call.Contains("--now");
        switch (call[0])
        {
            case "is-active":
                var active = targets.Length > 0 && Active.Contains(targets[0]);
                return Task.FromResult(new ProcessResult(active ? 0 : 3, active ? "active\n" : "inactive\n", "", false));
            case "is-enabled":
                var enabled = targets.Length > 0 && Enabled.Contains(targets[0]);
                return Task.FromResult(new ProcessResult(enabled ? 0 : 1, enabled ? "enabled\n" : "disabled\n", "", false));
            case "enable":
                foreach (var target in targets)
                {
                    Enabled.Add(target);
                    if (now) Active.Add(target);
                }
                return Task.FromResult(new ProcessResult(0, "", "", false));
            case "disable":
                foreach (var target in targets)
                {
                    Enabled.Remove(target);
                    if (now) Active.Remove(target);
                }
                return Task.FromResult(new ProcessResult(0, "", "", false));
            case "stop":
                foreach (var target in targets) Active.Remove(target);
                return Task.FromResult(new ProcessResult(0, "", "", false));
            case "start":
                foreach (var target in targets) Active.Add(target);
                return Task.FromResult(new ProcessResult(0, "", "", false));
            default:
                return Task.FromResult(new ProcessResult(0, "", "", false));
        }
    }
}

internal sealed class FakeHttpMessageHandler : HttpMessageHandler
{
    private readonly Func<HttpRequestMessage, HttpResponseMessage> _handler;
    public FakeHttpMessageHandler(Func<HttpRequestMessage, HttpResponseMessage> handler) { _handler = handler; }
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        => Task.FromResult(_handler(request));
}

internal sealed class FakeHttpClientFactory : IHttpClientFactory
{
    private readonly HttpMessageHandler _handler;
    public FakeHttpClientFactory(HttpMessageHandler handler) { _handler = handler; }
    public HttpClient CreateClient(string name) => new(_handler, disposeHandler: false);
}
