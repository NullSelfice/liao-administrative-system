namespace LiaoAdmin.Api.Domain;

public static class AppConstants
{
    public static readonly string[] TranslationPairs =
    {
        "en-zh", "en-ja", "en-ko", "zh-ja", "zh-ko", "ja-ko"
    };

    public static readonly string[] TranslationProviders =
    {
        "auto", "google-dict", "google-gtx", "mymemory", "llm"
    };

    public static readonly string[] Platforms = { "windows", "android" };

    public const string SettingTranslationProvider = "translation.provider";
    public const string SettingQqDiscordEnabled = "interop.qqDiscordEnabled";
    public const string SettingDiscordInterconnectEnabled = "interop.discordInterconnectEnabled";
    public const string SettingRenewalExpiryDate = "renewal.expiryDate";
    public const string SettingRenewalAmountCny = "renewal.amountCny";
    public const string SettingRenewalAmountUsd = "renewal.amountUsd";
    public const string SettingRenewalPaid = "renewal.paid";
    public const string SettingServerDesiredOnline = "server.desiredOnline";

    public static string PairSettingKey(string pair) => "translation.pair." + pair;

    public static bool IsValidPair(string pair) => TranslationPairs.Contains(pair, StringComparer.OrdinalIgnoreCase);
    public static bool IsValidProvider(string provider) => TranslationProviders.Contains(provider, StringComparer.OrdinalIgnoreCase);
}
