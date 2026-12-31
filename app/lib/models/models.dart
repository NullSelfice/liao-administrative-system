String _s(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
String? _sn(dynamic v) => v?.toString();
bool _b(dynamic v, [bool fallback = false]) => v is bool ? v : (v == 'true' ? true : (v == 'false' ? false : fallback));
int _i(dynamic v, [int fallback = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? fallback;
double? _dn(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
DateTime? _dt(dynamic v) {
  if (v == null) return null;
  final parsed = DateTime.tryParse(v.toString());
  return parsed?.toLocal();
}

Map<String, dynamic> _map(dynamic v) => v is Map<String, dynamic> ? v : (v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{});
List<dynamic> _list(dynamic v) => v is List ? v : const [];

class UserInfo {
  final String discordId;
  final String username;
  final String displayName;
  final String? avatarHash;
  final bool isOwner;
  final bool isAdmin;

  const UserInfo({required this.discordId, required this.username, required this.displayName, this.avatarHash, required this.isOwner, this.isAdmin = true});

  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
    discordId: _s(json['discordId']),
    username: _s(json['username']),
    displayName: _s(json['displayName'], _s(json['username'])),
    avatarHash: _sn(json['avatarHash']),
    isOwner: _b(json['isOwner']),
    // Older backends only issued sessions to role-checked admins, so a missing
    // field means "this session is an administrator session".
    isAdmin: _b(json['isAdmin'], true),
  );
}

class AuthStartResult {
  final String flowId;
  final String authUrl;
  final DateTime? expiresAtUtc;

  const AuthStartResult({required this.flowId, required this.authUrl, this.expiresAtUtc});

  factory AuthStartResult.fromJson(Map<String, dynamic> json) => AuthStartResult(
    flowId: _s(json['flowId']),
    authUrl: _s(json['authUrl']),
    expiresAtUtc: _dt(json['expiresAtUtc']),
  );
}

class AuthPollResult {
  final String status;
  final String? token;
  final DateTime? expiresAtUtc;
  final UserInfo? user;
  final String? errorCode;
  final String? errorMessage;

  const AuthPollResult({required this.status, this.token, this.expiresAtUtc, this.user, this.errorCode, this.errorMessage});

  factory AuthPollResult.fromJson(Map<String, dynamic> json) => AuthPollResult(
    status: _s(json['status']),
    token: _sn(json['token']),
    expiresAtUtc: _dt(json['expiresAtUtc']),
    user: json['user'] is Map ? UserInfo.fromJson(_map(json['user'])) : null,
    errorCode: _sn(json['errorCode']),
    errorMessage: _sn(json['errorMessage']),
  );
}

class TranslationPair {
  final String key;
  final bool enabled;
  final bool serviceAvailable;

  const TranslationPair({required this.key, required this.enabled, required this.serviceAvailable});

  factory TranslationPair.fromJson(Map<String, dynamic> json) => TranslationPair(
    key: _s(json['key']),
    enabled: _b(json['enabled']),
    serviceAvailable: _b(json['serviceAvailable']),
  );
}

class TranslationState {
  final String provider;
  final List<String> availableProviders;
  final bool serviceAvailable;
  final DateTime? checkedAtUtc;
  final List<TranslationPair> pairs;

  const TranslationState({required this.provider, required this.availableProviders, required this.serviceAvailable, this.checkedAtUtc, required this.pairs});

  factory TranslationState.fromJson(Map<String, dynamic> json) => TranslationState(
    provider: _s(json['provider'], 'auto'),
    availableProviders: _list(json['availableProviders']).map((e) => e.toString()).toList(),
    serviceAvailable: _b(json['serviceAvailable']),
    checkedAtUtc: _dt(json['checkedAtUtc']),
    pairs: _list(json['pairs']).map((e) => TranslationPair.fromJson(_map(e))).toList(),
  );
}

class NapCatStatus {
  final bool running;
  final String status;
  final String? containerId;
  final DateTime? startedAtUtc;

  const NapCatStatus({required this.running, required this.status, this.containerId, this.startedAtUtc});

  factory NapCatStatus.fromJson(Map<String, dynamic> json) => NapCatStatus(
    running: _b(json['running']),
    status: _s(json['status'], 'unknown'),
    containerId: _sn(json['containerId']),
    startedAtUtc: _dt(json['startedAtUtc']),
  );
}

class QqAccountStatus {
  final bool online;
  final bool isLogin;
  final bool isOffline;
  final String? nickname;
  final String? uin;
  final String? message;

  const QqAccountStatus({required this.online, required this.isLogin, required this.isOffline, this.nickname, this.uin, this.message});

  factory QqAccountStatus.fromJson(Map<String, dynamic> json) => QqAccountStatus(
    online: _b(json['online']),
    isLogin: _b(json['isLogin']),
    isOffline: _b(json['isOffline']),
    nickname: _sn(json['nickname']),
    uin: _sn(json['uin']),
    message: _sn(json['message']),
  );
}

class InteropState {
  final NapCatStatus napcat;
  final QqAccountStatus qq;
  final bool qqDiscordEnabled;
  final bool discordInterconnectEnabled;
  final DateTime? checkedAtUtc;

  const InteropState({required this.napcat, required this.qq, required this.qqDiscordEnabled, required this.discordInterconnectEnabled, this.checkedAtUtc});

  factory InteropState.fromJson(Map<String, dynamic> json) => InteropState(
    napcat: NapCatStatus.fromJson(_map(json['napcat'])),
    qq: QqAccountStatus.fromJson(_map(json['qq'])),
    qqDiscordEnabled: _b(json['qqDiscordEnabled']),
    discordInterconnectEnabled: _b(json['discordInterconnectEnabled']),
    checkedAtUtc: _dt(json['checkedAtUtc']),
  );
}

class InteropActionResult {
  final bool success;
  final String message;
  final InteropState state;

  const InteropActionResult({required this.success, required this.message, required this.state});

  factory InteropActionResult.fromJson(Map<String, dynamic> json) => InteropActionResult(
    success: _b(json['success']),
    message: _s(json['message']),
    state: InteropState.fromJson(_map(json['state'])),
  );
}

class QrSession {
  final String url;
  final DateTime? expiresAtUtc;

  const QrSession({required this.url, this.expiresAtUtc});

  factory QrSession.fromJson(Map<String, dynamic> json) => QrSession(url: _s(json['url']), expiresAtUtc: _dt(json['expiresAtUtc']));
}

class OctoberState {
  final bool available;
  final bool citizenActive;
  final bool citizenEnabled;
  final bool dailyTimerActive;
  final bool dailyTimerEnabled;
  final bool townWatchEnabled;
  final bool townWatchActive;
  final bool reportEnabled;
  final bool reportActive;
  final bool responderEnabled;
  final bool responderActive;
  final List<String> townWatchList;
  final List<String> nations;

  const OctoberState({
    required this.available,
    required this.citizenActive,
    required this.citizenEnabled,
    required this.dailyTimerActive,
    required this.dailyTimerEnabled,
    this.townWatchEnabled = false,
    this.townWatchActive = false,
    bool? reportEnabled,
    bool? reportActive,
    bool? responderEnabled,
    bool? responderActive,
    this.townWatchList = const [],
    this.nations = const [],
  })  : reportEnabled = reportEnabled ?? (dailyTimerActive && dailyTimerEnabled),
        reportActive = reportActive ?? dailyTimerActive,
        responderEnabled = responderEnabled ?? (citizenActive && citizenEnabled),
        responderActive = responderActive ?? citizenActive;

  factory OctoberState.fromJson(Map<String, dynamic> json) {
    final timerActive = _b(json['dailyTimerActive']);
    final timerEnabled = _b(json['dailyTimerEnabled']);
    final citizenActive = _b(json['citizenActive']);
    final citizenEnabled = _b(json['citizenEnabled']);
    return OctoberState(
      available: _b(json['available']),
      citizenActive: citizenActive,
      citizenEnabled: citizenEnabled,
      dailyTimerActive: timerActive,
      dailyTimerEnabled: timerEnabled,
      townWatchEnabled: _b(json['townWatchEnabled']),
      townWatchActive: _b(json['townWatchActive']),
      reportEnabled: json.containsKey('reportEnabled') ? _b(json['reportEnabled']) : (timerActive && timerEnabled),
      reportActive: json.containsKey('reportActive') ? _b(json['reportActive']) : timerActive,
      responderEnabled: json.containsKey('responderEnabled') ? _b(json['responderEnabled']) : (citizenActive && citizenEnabled),
      responderActive: json.containsKey('responderActive') ? _b(json['responderActive']) : citizenActive,
      townWatchList: _list(json['townWatchList']).map((e) => e.toString()).toList(),
      nations: _list(json['nations']).map((e) => e.toString()).toList(),
    );
  }
}

class RenewalInfo {
  final String? expiryDate;
  final double? amountCny;
  final double? amountUsd;
  final bool? paid;

  const RenewalInfo({this.expiryDate, this.amountCny, this.amountUsd, this.paid});

  factory RenewalInfo.fromJson(Map<String, dynamic> json) => RenewalInfo(
    expiryDate: _sn(json['expiryDate']),
    amountCny: _dn(json['amountCny']),
    amountUsd: _dn(json['amountUsd']),
    paid: json['paid'] == null ? null : _b(json['paid']),
  );

  DateTime? get expiryLocalDate {
    final raw = expiryDate;
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}

class SettingsInfo {
  final RenewalInfo renewal;
  final String apiVersion;

  const SettingsInfo({required this.renewal, required this.apiVersion});

  factory SettingsInfo.fromJson(Map<String, dynamic> json) => SettingsInfo(
    renewal: RenewalInfo.fromJson(_map(json['renewal'])),
    apiVersion: _s(json['apiVersion']),
  );
}

class UpdateAsset {
  final String name;
  final String downloadUrl;
  final int size;

  const UpdateAsset({required this.name, required this.downloadUrl, required this.size});

  factory UpdateAsset.fromJson(Map<String, dynamic> json) => UpdateAsset(name: _s(json['name']), downloadUrl: _s(json['downloadUrl']), size: _i(json['size']));
}

class UpdateCheck {
  final bool configured;
  final bool updateAvailable;
  final String currentVersion;
  final String? latestVersion;
  final String? releaseName;
  final String? releaseNotes;
  final DateTime? publishedAtUtc;
  final String? downloadUrl;
  final String? releaseUrl;
  final String? platform;
  final String? message;
  final bool forceUpdate;
  final List<UpdateAsset> assets;

  const UpdateCheck({required this.configured, required this.updateAvailable, required this.currentVersion, this.latestVersion, this.releaseName, this.releaseNotes, this.publishedAtUtc, this.downloadUrl, this.releaseUrl, this.platform, this.message, this.forceUpdate = false, required this.assets});

  factory UpdateCheck.fromJson(Map<String, dynamic> json) => UpdateCheck(
    configured: _b(json['configured']),
    updateAvailable: _b(json['updateAvailable']),
    currentVersion: _s(json['currentVersion']),
    latestVersion: _sn(json['latestVersion']),
    releaseName: _sn(json['releaseName']),
    releaseNotes: _sn(json['releaseNotes']),
    publishedAtUtc: _dt(json['publishedAtUtc']),
    downloadUrl: _sn(json['downloadUrl']),
    releaseUrl: _sn(json['releaseUrl']),
    platform: _sn(json['platform']),
    message: _sn(json['message']),
    forceUpdate: _b(json['forceUpdate']),
    assets: _list(json['assets']).map((e) => UpdateAsset.fromJson(_map(e))).toList(),
  );
}

class ServerPowerStatus {
  final bool online;
  final bool serviceActive;
  final bool desiredOnline;
  final bool controllerOnline;
  final String state;
  final DateTime? checkedAtUtc;

  const ServerPowerStatus({required this.online, required this.serviceActive, required this.desiredOnline, required this.controllerOnline, required this.state, this.checkedAtUtc});

  factory ServerPowerStatus.fromJson(Map<String, dynamic> json) => ServerPowerStatus(
    online: _b(json['online']),
    serviceActive: _b(json['serviceActive']),
    desiredOnline: _b(json['desiredOnline']),
    controllerOnline: _b(json['controllerOnline']),
    state: _s(json['state'], 'offline'),
    checkedAtUtc: _dt(json['checkedAtUtc']),
  );
}

class PowerActionResult {
  final bool success;
  final bool online;
  final String message;
  final String state;

  const PowerActionResult({required this.success, required this.online, required this.message, required this.state});

  factory PowerActionResult.fromJson(Map<String, dynamic> json) => PowerActionResult(
    success: _b(json['success']),
    online: _b(json['online']),
    message: _s(json['message']),
    state: _s(json['state']),
  );
}

class QuoteItem {
  final int id;
  final String originalLanguage;
  final Map<String, String> translations;

  const QuoteItem({required this.id, required this.originalLanguage, required this.translations});

  factory QuoteItem.fromJson(Map<String, dynamic> json) {
    const langs = ['zh', 'en', 'ja', 'ko', 'de', 'ru'];
    final map = <String, String>{};
    for (final l in langs) {
      final value = _sn(json[l]);
      if (value != null && value.isNotEmpty) map[l] = value;
    }
    return QuoteItem(id: _i(json['id']), originalLanguage: _s(json['language'], 'other'), translations: map);
  }

  String textFor(String languageCode) => translations[languageCode] ?? translations['en'] ?? translations['zh'] ?? '';
}
