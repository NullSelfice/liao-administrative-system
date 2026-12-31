namespace LiaoAdmin.Api.Options;

public sealed class DiscordOptions
{
    public string ClientId { get; set; } = "";
    public string? ClientSecret { get; set; }
    public string BotToken { get; set; } = "";
    public string GuildId { get; set; } = "1502703258089820340";
    public string RequiredRoleId { get; set; } = "1549195678855725158";
    public string OwnerUserId { get; set; } = "924819012037263471";
    public string RedirectUri { get; set; } = "";
    public string ApiBase { get; set; } = "https://discord.com/api/v10";
    public string AuthorizeUrl { get; set; } = "https://discord.com/oauth2/authorize";
    public string Scope { get; set; } = "identify";
}

public sealed class ServerOptions
{
    public string PublicBaseUrl { get; set; } = "https://www.selfice.pw/las-api";
    public string Version { get; set; } = "1.0.1";
    public string CorsOrigins { get; set; } = "";
}

public sealed class ListenOptions
{
    public string ApiUrl { get; set; } = "http://127.0.0.1:5180";
    public string ControllerUrl { get; set; } = "http://127.0.0.1:5181";
}

public sealed class PathsOptions
{
    public string DatabasePath { get; set; } = "./data/liao-admin.db";
    public string KoishiRuntimePath { get; set; } = "";
    public string NapCatWebUiTokenFile { get; set; } = "/opt/qqdiscord/napcat/config/webui.json";
}

public sealed class ControlOptions
{
    public string ApiServiceName { get; set; } = "liao-admin-api.service";
    public string ControllerServiceName { get; set; } = "liao-admin-controller.service";
    public string SystemctlPath { get; set; } = "systemctl";
    public string DockerPath { get; set; } = "docker";
    public string ApiHealthUrl { get; set; } = "http://127.0.0.1:5180/health";
    public bool ManageApiService { get; set; } = true;
    public bool StartupSync { get; set; } = true;
    public int RoleRecheckMinutes { get; set; } = 5;
    public int SessionDays { get; set; } = 30;
}

public sealed class NapCatOptions
{
    public string BaseUrl { get; set; } = "http://127.0.0.1:6099";
    public string ContainerName { get; set; } = "napcat";
    public string DockerPath { get; set; } = "docker";
    public string Account { get; set; } = "1708718284";
    public int LoginTimeoutSeconds { get; set; } = 50;
}

public sealed class OctoberOptions
{
    public string CitizenService { get; set; } = "ai-admin-citizen.service";
    public string DailyTimer { get; set; } = "ai-admin-daily.timer";
    public string SystemctlPath { get; set; } = "systemctl";
    public string TownWatchFile { get; set; } = "/opt/qqdiscord/koishi/ai-admin/towns_watch.json";
    public string NationsFile { get; set; } = "/opt/qqdiscord/koishi/ai-admin/nations.json";
}

public sealed class UpdateOptions
{
    public string GitHubRepo { get; set; } = "";
    public string GitHubToken { get; set; } = "";
    public string ApiBase { get; set; } = "https://api.github.com";
    public string UserAgent { get; set; } = "LiaoAdministrativeSystem";
}

public sealed class TranslationOptions
{
    public string LlmApiBase { get; set; } = "https://api.deepseek.com";
    public string LlmModel { get; set; } = "deepseek-flash";
    public string LlmApiKey { get; set; } = "";
    public string LlmApiKeyFile { get; set; } = "";
}
