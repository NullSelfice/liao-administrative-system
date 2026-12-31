import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/models.dart';

const String kDefaultApiBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://www.selfice.pw/las-api',
);

class ApiFailure implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  const ApiFailure(this.code, this.message, [this.statusCode]);

  @override
  String toString() => 'ApiFailure($code, $statusCode): $message';
}

class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = (baseUrl ?? kDefaultApiBase).replaceAll(RegExp(r'/+$'), ''),
        _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  String? token;

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalized');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: {...uri.queryParameters, ...query});
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    Duration timeout = const Duration(seconds: 25),
    Map<String, String>? query,
  }) async {
    final request = http.Request(method, _uri(path, query));
    request.headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    if (auth && token != null && token!.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    try {
      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      final text = utf8.decode(response.bodyBytes, allowMalformed: true);
      Map<String, dynamic> decoded = <String, dynamic>{};
      if (text.trim().isNotEmpty) {
        try {
          final value = jsonDecode(text);
          if (value is Map<String, dynamic>) decoded = value;
        } catch (_) {
          if (response.statusCode >= 200 && response.statusCode < 300) {
            throw ApiFailure('INVALID_RESPONSE', 'Server returned invalid JSON.', response.statusCode);
          }
        }
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return decoded;
      }
      final error = decoded['error'];
      if (error is Map) {
        throw ApiFailure(
          (error['code'] ?? 'UNKNOWN_ERROR').toString(),
          (error['message'] ?? 'Request failed').toString(),
          response.statusCode,
        );
      }
      throw ApiFailure('HTTP_${response.statusCode}', 'Request failed (${response.statusCode}).', response.statusCode);
    } on ApiFailure {
      rethrow;
    } on TimeoutException {
      throw const ApiFailure('NETWORK_ERROR', 'Request timed out.');
    } on SocketException {
      throw const ApiFailure('NETWORK_ERROR', 'Unable to connect to the server.');
    } on http.ClientException {
      throw const ApiFailure('NETWORK_ERROR', 'Unable to connect to the server.');
    } on FormatException {
      throw const ApiFailure('NETWORK_ERROR', 'Invalid server address.');
    }
  }

  // ---- Auth ----
  Future<AuthStartResult> startAuth(String platform) async {
    final data = await _send('POST', '/auth/start', body: {'platform': platform}, auth: false);
    return AuthStartResult.fromJson(data);
  }

  Future<AuthPollResult> pollAuth(String flowId) async {
    final data = await _send('POST', '/auth/poll', body: {'flowId': flowId}, auth: false);
    return AuthPollResult.fromJson(data);
  }

  Future<void> logout() async {
    await _send('POST', '/auth/logout');
  }

  // ---- Controller (always-on) ----
  Future<UserInfo> controlMe() async {
    return UserInfo.fromJson(await _send('GET', '/control/me'));
  }

  Future<ServerPowerStatus> powerStatus() async {
    return ServerPowerStatus.fromJson(await _send('GET', '/control/power/status'));
  }

  Future<PowerActionResult> startServer() async {
    return PowerActionResult.fromJson(await _send('POST', '/control/power/start', timeout: const Duration(seconds: 40)));
  }

  Future<PowerActionResult> stopServer() async {
    return PowerActionResult.fromJson(await _send('POST', '/control/power/stop', timeout: const Duration(seconds: 40)));
  }

  // ---- Translation ----
  Future<TranslationState> getTranslation() async {
    return TranslationState.fromJson(await _send('GET', '/api/translation', timeout: const Duration(seconds: 35)));
  }

  Future<TranslationState> setTranslationPair(String pair, bool enabled) async {
    return TranslationState.fromJson(await _send('PATCH', '/api/translation/pairs/$pair', body: {'enabled': enabled}));
  }

  Future<TranslationState> setTranslationProvider(String provider) async {
    return TranslationState.fromJson(await _send('PATCH', '/api/translation/provider', body: {'provider': provider}, timeout: const Duration(seconds: 35)));
  }

  // ---- Interop ----
  Future<InteropState> getInterop() async {
    return InteropState.fromJson(await _send('GET', '/api/interop'));
  }

  Future<InteropActionResult> startNapcat() async {
    return InteropActionResult.fromJson(await _send('POST', '/api/interop/napcat/start', timeout: const Duration(seconds: 45)));
  }

  Future<InteropActionResult> tryQqLogin() async {
    return InteropActionResult.fromJson(await _send('POST', '/api/interop/qq/login', timeout: const Duration(seconds: 75)));
  }

  Future<QrSession> createQrSession() async {
    return QrSession.fromJson(await _send('POST', '/api/interop/qq/qr'));
  }

  Future<InteropState> setQqDiscord(bool enabled) async {
    return InteropState.fromJson(await _send('PATCH', '/api/interop/qq-discord', body: {'enabled': enabled}));
  }

  Future<InteropState> setDiscordInterconnect(bool enabled) async {
    return InteropState.fromJson(await _send('PATCH', '/api/interop/discord-interconnect', body: {'enabled': enabled}));
  }

  // ---- October ----
  Future<OctoberState> getOctober() async {
    return OctoberState.fromJson(await _send('GET', '/api/october'));
  }

  Future<OctoberState> toggleOctober(bool enabled) async {
    return OctoberState.fromJson(await _send('POST', '/api/october/toggle', body: {'enabled': enabled}, timeout: const Duration(seconds: 40)));
  }

  Future<OctoberState> toggleOctoberTownWatch(bool enabled) async {
    return OctoberState.fromJson(await _send('POST', '/api/october/town-watch/toggle', body: {'enabled': enabled}));
  }

  Future<OctoberState> toggleOctoberReport(bool enabled) async {
    return OctoberState.fromJson(await _send('POST', '/api/october/report/toggle', body: {'enabled': enabled}, timeout: const Duration(seconds: 40)));
  }

  Future<OctoberState> toggleOctoberResponder(bool enabled) async {
    return OctoberState.fromJson(await _send('POST', '/api/october/responder/toggle', body: {'enabled': enabled}, timeout: const Duration(seconds: 40)));
  }

  Future<OctoberState> updateOctoberTownWatchList(List<String> towns) async {
    return OctoberState.fromJson(await _send('PUT', '/api/october/town-watch/list', body: {'towns': towns}));
  }

  Future<OctoberState> updateOctoberNations(List<String> nations) async {
    return OctoberState.fromJson(await _send('PUT', '/api/october/nations', body: {'nations': nations}));
  }

  // ---- Settings / renewal ----
  Future<SettingsInfo> getSettings() async {
    return SettingsInfo.fromJson(await _send('GET', '/api/settings'));
  }

  Future<SettingsInfo> updateRenewal({
    String? expiryDate,
    double? amountCny,
    double? amountUsd,
    bool? paid,
  }) async {
    return SettingsInfo.fromJson(await _send('PUT', '/api/settings/renewal', body: {
      'expiryDate': expiryDate,
      'amountCny': amountCny,
      'amountUsd': amountUsd,
      'paid': paid,
    }));
  }

  // ---- Updates ----
  Future<UpdateCheck> checkUpdate({required String currentVersion, required String platform}) async {
    return UpdateCheck.fromJson(await _send('GET', '/api/update/check', query: {
      'currentVersion': currentVersion,
      'platform': platform,
    }));
  }
}
