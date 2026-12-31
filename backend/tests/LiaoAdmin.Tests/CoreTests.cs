using System.Text.Json;
using LiaoAdmin.Api.Contracts;
using LiaoAdmin.Api.Infrastructure;
using LiaoAdmin.Api.Options;
using LiaoAdmin.Api.Services;
using Microsoft.Extensions.Logging.Abstractions;

namespace LiaoAdmin.Tests;

public class SemVerLikeTests
{
    [Theory]
    [InlineData("1.2.0", "1.0.0", 1)]
    [InlineData("1.0.0", "1.2.0", -1)]
    [InlineData("v1.0.0", "1.0.0", 0)]
    [InlineData("1.0.1", "1.0.0", 1)]
    [InlineData("2.0", "1.9.9", 1)]
    public void ComparesVersions(string a, string b, int expectedSign)
    {
        var cmp = SemVerLike.Compare(a, b);
        Assert.Equal(expectedSign, Math.Sign(cmp));
    }

    [Theory]
    [InlineData("1.0.0", true)]
    [InlineData("v1.2", true)]
    [InlineData("1.0.0-beta.1", true)]
    [InlineData("latest", false)]
    [InlineData("", false)]
    public void ValidatesVersions(string value, bool expected)
    {
        Assert.Equal(expected, SemVerLike.IsValid(value));
    }
}

public class SettingsServiceTests
{
    [Fact]
    public async Task DefaultsAndPersistenceWriteRuntimeFile()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var runtimePath = Path.Combine(Path.GetTempPath(), "liao-admin-test-" + Guid.NewGuid().ToString("N"), "runtime.json");
        try
        {
            var writer = new RuntimeStateWriter(new TestOptionsMonitor<PathsOptions>(new PathsOptions { KoishiRuntimePath = runtimePath }), NullLogger<RuntimeStateWriter>.Instance);
            var service = new SettingsService(db.Db, writer, clock, new TestOptionsMonitor<PathsOptions>(new PathsOptions { KoishiRuntimePath = runtimePath }), NullLogger<SettingsService>.Instance);

            var initial = await service.GetAsync();
            Assert.Equal("auto", initial.TranslationProvider);
            Assert.All(initial.TranslationPairs.Values, Assert.True);
            Assert.True(initial.QqDiscordEnabled);
            Assert.True(initial.DiscordInterconnectEnabled);
            Assert.Null(initial.Renewal.ExpiryDate);
            Assert.True(initial.ServerDesiredOnline);

            var updated = await service.SetTranslationPairAsync("en-zh", false, "owner");
            Assert.False(updated.TranslationPairs["en-zh"]);
            Assert.True(updated.TranslationPairs["ja-ko"]);
            Assert.True(File.Exists(runtimePath));
            using var doc = JsonDocument.Parse(await File.ReadAllTextAsync(runtimePath));
            Assert.False(doc.RootElement.GetProperty("translation").GetProperty("pairs").GetProperty("en-zh").GetBoolean());
            Assert.Equal("auto", doc.RootElement.GetProperty("translation").GetProperty("provider").GetString());
            Assert.True(doc.RootElement.GetProperty("interop").GetProperty("qqDiscordEnabled").GetBoolean());

            var afterInterop = await service.SetInteropEnabledAsync(false, "owner");
            Assert.False(afterInterop.QqDiscordEnabled);
            var afterDiscord = await service.SetDiscordInterconnectEnabledAsync(false, "owner");
            Assert.False(afterDiscord.DiscordInterconnectEnabled);

            var afterProvider = await service.SetTranslationProviderAsync("mymemory", "owner");
            Assert.Equal("mymemory", afterProvider.TranslationProvider);

            var afterRenewal = await service.SetRenewalAsync(new UpdateRenewalRequest
            {
                ExpiryDate = "2027-03-31",
                AmountCny = 199.5m,
                AmountUsd = 27.25m,
                Paid = true
            }, "owner");
            Assert.Equal("2027-03-31", afterRenewal.Renewal.ExpiryDate);
            Assert.Equal(199.5m, afterRenewal.Renewal.AmountCny);
            Assert.Equal(27.25m, afterRenewal.Renewal.AmountUsd);
            Assert.True(afterRenewal.Renewal.Paid);
        }
        finally
        {
            var dir = Path.GetDirectoryName(runtimePath);
            if (dir is not null && Directory.Exists(dir)) Directory.Delete(dir, true);
        }
    }

    [Fact]
    public async Task RejectsUnknownPairAndInvalidRenewal()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var writer = new RuntimeStateWriter(new TestOptionsMonitor<PathsOptions>(new PathsOptions()), NullLogger<RuntimeStateWriter>.Instance);
        var service = new SettingsService(db.Db, writer, clock, new TestOptionsMonitor<PathsOptions>(new PathsOptions()), NullLogger<SettingsService>.Instance);

        var ex = await Assert.ThrowsAsync<ApiException>(() => service.SetTranslationPairAsync("fr-en", true, "owner"));
        Assert.Equal("INVALID_TRANSLATION_PAIR", ex.Code);

        var ex2 = await Assert.ThrowsAsync<ApiException>(() => service.SetRenewalAsync(new UpdateRenewalRequest { ExpiryDate = "2027-02-30" }, "owner"));
        Assert.Equal("INVALID_EXPIRY_DATE", ex2.Code);

        var ex3 = await Assert.ThrowsAsync<ApiException>(() => service.SetRenewalAsync(new UpdateRenewalRequest { AmountCny = -1 }, "owner"));
        Assert.Equal("INVALID_AMOUNT", ex3.Code);
    }
}

public class AuthServiceTests
{
    private static AuthService Create(SqliteTestDb db, FakeDiscordService discord, FakeClock clock)
    {
        return new AuthService(
            db.NewContext(),
            discord,
            new FakeSessionService(),
            clock,
            new TestOptionsMonitor<DiscordOptions>(new DiscordOptions { GuildId = "g1", RequiredRoleId = "role-1", OwnerUserId = "111" }),
            NullLogger<AuthService>.Instance);
    }

    [Fact]
    public async Task AuthorizedMemberGetsSessionOnlyAfterPoll()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var discord = new FakeDiscordService
        {
            User = new DiscordOAuthUser("111", "tester", "Tester", "hash"),
            Member = new DiscordGuildMember(true, "Nick", new[] { "role-1" })
        };
        var auth = Create(db, discord, clock);
        var start = await auth.StartAsync("windows", "127.0.0.1");
        Assert.Contains("state=", start.AuthUrl);
        Assert.NotNull(discord.LastState);

        var pending = await auth.PollAsync(start.FlowId, "127.0.0.1");
        Assert.Equal("pending", pending.Status);

        var callback = await auth.HandleCallbackAsync("code", discord.LastState);
        Assert.Equal("authorized", callback.Status);

        var poll = await auth.PollAsync(start.FlowId, "127.0.0.1");
        Assert.Equal("authorized", poll.Status);
        Assert.Equal("session-token", poll.Token);
        Assert.NotNull(poll.User);
        Assert.True(poll.User!.IsOwner);
        Assert.True(poll.User.IsAdmin);
        Assert.Equal("Nick", poll.User.DisplayName);

        var second = await Assert.ThrowsAsync<ApiException>(() => auth.PollAsync(start.FlowId, "127.0.0.1"));
        Assert.Equal("AUTH_FLOW_CONSUMED", second.Code);
    }

    [Fact]
    public async Task MemberWithoutRoleIsDenied()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var discord = new FakeDiscordService
        {
            User = new DiscordOAuthUser("222", "outsider", null, null),
            Member = new DiscordGuildMember(true, null, new[] { "other-role" })
        };
        var auth = Create(db, discord, clock);
        var start = await auth.StartAsync("android", "127.0.0.1");
        var callback = await auth.HandleCallbackAsync("code", discord.LastState);
        Assert.Equal("denied", callback.Status);
        Assert.Equal("MISSING_ROLE", callback.ErrorCode);

        var poll = await auth.PollAsync(start.FlowId, "127.0.0.1");
        Assert.Equal("denied", poll.Status);
        Assert.Equal("MISSING_ROLE", poll.ErrorCode);
        Assert.Null(poll.Token);
    }

    [Fact]
    public async Task NonMemberIsDenied()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var discord = new FakeDiscordService
        {
            User = new DiscordOAuthUser("333", "stranger", null, null),
            Member = new DiscordGuildMember(false, null, Array.Empty<string>())
        };
        var auth = Create(db, discord, clock);
        var start = await auth.StartAsync("windows", "127.0.0.1");
        var callback = await auth.HandleCallbackAsync("code", discord.LastState);
        Assert.Equal("denied", callback.Status);
        Assert.Equal("NOT_IN_GUILD", callback.ErrorCode);
    }

    [Fact]
    public async Task ReusedStateIsRejected()
    {
        using var db = new SqliteTestDb();
        var clock = new FakeClock();
        var discord = new FakeDiscordService();
        var auth = Create(db, discord, clock);
        var start = await auth.StartAsync("windows", "127.0.0.1");
        await auth.HandleCallbackAsync("code", discord.LastState);
        var again = await auth.HandleCallbackAsync("code", discord.LastState);
        Assert.Equal("error", again.Status);
        Assert.Equal("OAUTH_STATE_USED", again.ErrorCode);
    }
}

public class QrTicketServiceTests
{
    [Fact]
    public void TicketIsScopedToCreatorAndExpires()
    {
        var clock = new FakeClock();
        var service = new QrTicketService(clock);
        var ownerTicket = service.Create("924819012037263471");
        var otherTicket = service.Create("999999999999999901");

        Assert.Equal("924819012037263471", service.Get(ownerTicket.Ticket)?.CreatedByDiscordId);
        Assert.Equal("999999999999999901", service.Get(otherTicket.Ticket)?.CreatedByDiscordId);
        Assert.True(service.IsValid(ownerTicket.Ticket));

        clock.UtcNow = clock.UtcNow.AddMinutes(11);
        Assert.Null(service.Get(ownerTicket.Ticket));
        Assert.Null(service.Get(otherTicket.Ticket));
        Assert.False(service.IsValid(ownerTicket.Ticket));
    }
}

public class QrOwnerOnlyTests
{
    [Fact]
    public async Task QrPageAndStatusRefuseNonOwnerTickets()
    {
        var clock = new FakeClock();
        var tickets = new QrTicketService(clock);
        var options = new TestOptionsMonitor<DiscordOptions>(new DiscordOptions { OwnerUserId = "924819012037263471" });
        var controller = new LiaoAdmin.Api.Controllers.QrController(tickets, new FakeNapCatService(), options);

        var otherTicket = tickets.Create("999999999999999901");
        var page = Assert.IsType<Microsoft.AspNetCore.Mvc.ContentResult>(controller.Page(otherTicket.Ticket));
        Assert.Equal(403, page.StatusCode);
        Assert.Contains("很抱歉，您暂无权限", page.Content);
        Assert.DoesNotContain("正在获取二维码", page.Content);

        var ex = await Assert.ThrowsAsync<ApiException>(() => controller.Status(otherTicket.Ticket, CancellationToken.None));
        Assert.Equal(403, ex.StatusCode);
        Assert.Equal("OWNER_ONLY", ex.Code);

        var ownerTicket = tickets.Create("924819012037263471");
        var ownerPage = Assert.IsType<Microsoft.AspNetCore.Mvc.ContentResult>(controller.Page(ownerTicket.Ticket));
        Assert.Equal(200, ownerPage.StatusCode ?? 200);
        Assert.Contains("QQ 扫码登录", ownerPage.Content);
    }
}

public class OctoberServiceTests
{
    private static (OctoberService Service, FakeSystemctlRunner Runner, string Dir) Create()
    {
        var dir = Path.Combine(Path.GetTempPath(), "liao-admin-october-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(dir);
        File.WriteAllText(Path.Combine(dir, "towns_watch.json"), """
            {
              "enabled": true,
              "towns": ["Turt", "Paro"],
              "dm": true,
              "daily_threads": [{"thread_id": "1", "towns": ["Paro"], "enabled": false}],
              "note": "keep this note"
            }
            """);
        File.WriteAllText(Path.Combine(dir, "nations.json"), """
            {
              "nations": ["Liao", "PRC"],
              "note": "keep nations note"
            }
            """);
        var runner = new FakeSystemctlRunner();
        runner.Active.Add("ai-admin-citizen.service");
        runner.Active.Add("ai-admin-daily.timer");
        runner.Enabled.Add("ai-admin-citizen.service");
        runner.Enabled.Add("ai-admin-daily.timer");
        var options = new OctoberOptions
        {
            TownWatchFile = Path.Combine(dir, "towns_watch.json"),
            NationsFile = Path.Combine(dir, "nations.json")
        };
        var service = new OctoberService(runner, new TestOptionsMonitor<OctoberOptions>(options), NullLogger<OctoberService>.Instance);
        return (service, runner, dir);
    }

    [Fact]
    public async Task FineGrainedSwitchesAndListEditingPreserveWatchFiles()
    {
        var (service, runner, dir) = Create();
        try
        {
            var initial = await service.GetStatusAsync();
            Assert.True(initial.Available);
            Assert.True(initial.TownWatchEnabled);
            Assert.True(initial.TownWatchActive);
            Assert.True(initial.ReportEnabled);
            Assert.True(initial.ResponderEnabled);
            Assert.Equal(new[] { "Turt", "Paro" }, initial.TownWatchList);
            Assert.Equal(new[] { "Liao", "PRC" }, initial.Nations);

            var watchOff = await service.SetTownWatchEnabledAsync(false, "owner");
            Assert.False(watchOff.TownWatchEnabled);
            Assert.False(watchOff.TownWatchActive);
            Assert.True(watchOff.ReportEnabled);
            Assert.True(watchOff.ResponderEnabled);
            // The master indicator tracks the two systemd-backed components;
            // the town-watch gate remains independently controllable.
            Assert.True(watchOff.Available);
            using (var doc = JsonDocument.Parse(await File.ReadAllTextAsync(Path.Combine(dir, "towns_watch.json"))))
            {
                Assert.False(doc.RootElement.GetProperty("enabled").GetBoolean());
                Assert.True(doc.RootElement.GetProperty("dm").GetBoolean());
                Assert.Equal(1, doc.RootElement.GetProperty("daily_threads").GetArrayLength());
                Assert.Equal("keep this note", doc.RootElement.GetProperty("note").GetString());
                Assert.StartsWith("Liao Administrative System", doc.RootElement.GetProperty("updated_by").GetString());
            }

            var reportOff = await service.SetReportEnabledAsync(false, "owner");
            Assert.False(reportOff.ReportEnabled);
            Assert.False(reportOff.DailyTimerActive);
            Assert.False(reportOff.Available);
            // Turning off the report gate does not erase the town-watch preference.
            Assert.False(reportOff.TownWatchEnabled);
            var reportOn = await service.SetReportEnabledAsync(true, "owner");
            Assert.True(reportOn.ReportEnabled);
            Assert.False(reportOn.TownWatchActive);

            var responderOff = await service.SetResponderEnabledAsync(false, "owner");
            Assert.False(responderOff.ResponderEnabled);
            Assert.False(responderOff.Available);
            var responderOn = await service.SetResponderEnabledAsync(true, "owner");
            Assert.True(responderOn.ResponderEnabled);
            Assert.True(responderOn.Available);

            var watchOn = await service.SetTownWatchEnabledAsync(true, "owner");
            Assert.True(watchOn.TownWatchEnabled);
            Assert.True(watchOn.TownWatchActive);

            var towns = await service.SetTownWatchListAsync(new[] { " Turt ", "Paro", "turt", "", "Al-Mazrah" }, "owner");
            Assert.Equal(new[] { "Turt", "Paro", "Al-Mazrah" }, towns.TownWatchList);
            Assert.True(towns.TownWatchEnabled);
            using (var doc = JsonDocument.Parse(await File.ReadAllTextAsync(Path.Combine(dir, "towns_watch.json"))))
            {
                Assert.True(doc.RootElement.GetProperty("dm").GetBoolean());
                Assert.Equal(1, doc.RootElement.GetProperty("daily_threads").GetArrayLength());
            }

            var nations = await service.SetNationsListAsync(new[] { "Liao", " PRC ", "liao", "Japan" }, "owner");
            Assert.Equal(new[] { "Liao", "PRC", "Japan" }, nations.Nations);
            using (var doc = JsonDocument.Parse(await File.ReadAllTextAsync(Path.Combine(dir, "nations.json"))))
            {
                Assert.Equal("keep nations note", doc.RootElement.GetProperty("note").GetString());
            }

            var allOff = await service.SetEnabledAsync(false, "owner");
            Assert.False(allOff.Available);
            Assert.False(allOff.ReportEnabled);
            Assert.False(allOff.ResponderEnabled);
            Assert.False(allOff.TownWatchEnabled);
            Assert.Contains(runner.Calls, c => c[0] == "disable" && c.Contains("--now") && c.Contains("ai-admin-daily.timer") && c.Contains("ai-admin-citizen.service"));

            var allOn = await service.SetEnabledAsync(true, "owner");
            Assert.True(allOn.Available);
            Assert.True(allOn.ReportEnabled);
            Assert.True(allOn.ResponderEnabled);
            Assert.True(allOn.TownWatchEnabled);
            Assert.True(allOn.TownWatchActive);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }

    [Fact]
    public async Task RejectsEmptyListsAndSystemctlFailures()
    {
        var (service, runner, dir) = Create();
        try
        {
            var empty = await Assert.ThrowsAsync<ApiException>(() => service.SetTownWatchListAsync(new[] { " ", "" }, "owner"));
            Assert.Equal("OCTOBER_LIST_INVALID", empty.Code);
            var tooMany = await Assert.ThrowsAsync<ApiException>(() => service.SetNationsListAsync(Enumerable.Range(0, 201).Select(i => "N" + i), "owner"));
            Assert.Equal("OCTOBER_LIST_INVALID", tooMany.Code);
            var tooLong = await Assert.ThrowsAsync<ApiException>(() => service.SetTownWatchListAsync(new[] { new string('x', 65) }, "owner"));
            Assert.Equal("OCTOBER_LIST_INVALID", tooLong.Code);

            runner.FailToggles = true;
            var failed = await Assert.ThrowsAsync<ApiException>(() => service.SetReportEnabledAsync(false, "owner"));
            Assert.Equal("OCTOBER_TOGGLE_FAILED", failed.Code);
            var failedMaster = await Assert.ThrowsAsync<ApiException>(() => service.SetEnabledAsync(false, "owner"));
            Assert.Equal("OCTOBER_TOGGLE_FAILED", failedMaster.Code);
        }
        finally
        {
            Directory.Delete(dir, true);
        }
    }
}

public class DtoJsonTests
{
    [Fact]
    public void InteropStateUsesExpectedJsonNames()
    {
        var dto = new InteropStateDto(
            new NapCatServiceDto(true, "running", "id", null),
            new QqAccountDto(true, true, false, "Selfice", "1708718284", null),
            true,
            false,
            DateTime.UtcNow);
        var json = JsonSerializer.Serialize(dto, new JsonSerializerOptions(JsonSerializerDefaults.Web));
        Assert.Contains("\"napcat\":", json);
        Assert.Contains("\"qq\":", json);
        Assert.Contains("\"qqDiscordEnabled\":true", json);
        Assert.Contains("\"discordInterconnectEnabled\":false", json);
        Assert.DoesNotContain("\"napCat\"", json);
    }
}

public class UpdateServiceTests
{
    [Fact]
    public async Task SelectsPlatformAssetAndComparesVersion()
    {
        var json = """
            {
              "tag_name": "v1.2.0",
              "name": "Liao Admin 1.2.0",
              "body": "notes",
              "html_url": "https://github.com/acme/liao/releases/tag/v1.2.0",
              "published_at": "2026-12-29T10:00:00Z",
              "assets": [
                {"name": "LiaoAdmin-Setup.exe", "browser_download_url": "https://github.com/acme/liao/releases/download/v1.2.0/LiaoAdmin-Setup.exe", "size": 123},
                {"name": "LiaoAdmin.apk", "browser_download_url": "https://github.com/acme/liao/releases/download/v1.2.0/LiaoAdmin.apk", "size": 456}
              ]
            }
            """;
        var handler = new FakeHttpMessageHandler(req =>
        {
            Assert.Contains("/repos/acme/liao/releases/latest", req.RequestUri!.ToString());
            return new HttpResponseMessage(System.Net.HttpStatusCode.OK)
            {
                Content = new StringContent(json, System.Text.Encoding.UTF8, "application/json")
            };
        });
        var service = new UpdateService(new FakeHttpClientFactory(handler), new TestOptionsMonitor<UpdateOptions>(new UpdateOptions { GitHubRepo = "acme/liao" }), NullLogger<UpdateService>.Instance);
        var windows = await service.CheckAsync("1.0.0", "windows");
        Assert.True(windows.Configured);
        Assert.True(windows.UpdateAvailable);
        Assert.Equal("1.2.0", windows.LatestVersion);
        Assert.EndsWith(".exe", windows.DownloadUrl);

        var android = await service.CheckAsync("1.2.0", "android");
        Assert.False(android.UpdateAvailable);
        Assert.EndsWith(".apk", android.DownloadUrl);
        Assert.False(windows.ForceUpdate);
    }

    [Fact]
    public async Task ReadsForceUpdateMarkerFromReleaseNotes()
    {
        var json = """
            {
              "tag_name": "v1.2.0",
              "name": "Liao Admin 1.2.0",
              "body": "Important fix\nForce-Update: true\nMore notes",
              "html_url": "https://github.com/acme/liao/releases/tag/v1.2.0",
              "assets": []
            }
            """;
        var handler = new FakeHttpMessageHandler(_ => new HttpResponseMessage(System.Net.HttpStatusCode.OK)
        {
            Content = new StringContent(json, System.Text.Encoding.UTF8, "application/json")
        });
        var service = new UpdateService(new FakeHttpClientFactory(handler), new TestOptionsMonitor<UpdateOptions>(new UpdateOptions { GitHubRepo = "acme/liao" }), NullLogger<UpdateService>.Instance);
        var result = await service.CheckAsync("1.0.0", "windows");
        Assert.True(result.ForceUpdate);
        Assert.DoesNotContain("Force-Update", result.ReleaseNotes);
        Assert.Contains("Important fix", result.ReleaseNotes);

        var hidden = """{"tag_name":"v1.2.0","body":"Fix\n<!-- liao-admin: force-update=true -->","html_url":"https://example.test"}""";
        var hiddenHandler = new FakeHttpMessageHandler(_ => new HttpResponseMessage(System.Net.HttpStatusCode.OK)
        {
            Content = new StringContent(hidden, System.Text.Encoding.UTF8, "application/json")
        });
        var hiddenService = new UpdateService(new FakeHttpClientFactory(hiddenHandler), new TestOptionsMonitor<UpdateOptions>(new UpdateOptions { GitHubRepo = "acme/liao" }), NullLogger<UpdateService>.Instance);
        var hiddenResult = await hiddenService.CheckAsync("1.0.0", "windows");
        Assert.True(hiddenResult.ForceUpdate);
        Assert.Equal("Fix", hiddenResult.ReleaseNotes);
    }
}

public class UpdateReleaseNotesTests
{
    [Theory]
    [InlineData("Force-Update: true", true)]
    [InlineData("force_update: yes", true)]
    [InlineData("强制更新：是", true)]
    [InlineData("notes\n<!-- liao-admin: force-update=true -->", true)]
    [InlineData("Force-Update: false", false)]
    [InlineData("此版本包含强制更新说明但不强制", false)]
    [InlineData("普通更新说明", false)]
    public void DetectsOnlyExplicitForceMarkers(string notes, bool expected)
    {
        Assert.Equal(expected, UpdateReleaseNotes.IsForceUpdate(notes));
    }
}
