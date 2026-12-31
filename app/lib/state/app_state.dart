import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app_info.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/local_store.dart';
import '../services/platform_bridge.dart';

enum AuthStatus { loading, loggedOut, waiting, denied, loggedIn }

class AppState extends ChangeNotifier {
  AppState({ApiClient? api, LocalStore? store})
      : api = api ?? ApiClient(),
        _store = store ?? LocalStore();

  final ApiClient api;
  final LocalStore _store;

  AuthStatus status = AuthStatus.loading;
  UserInfo? user;
  Locale? locale;
  String? loginErrorCode;
  String? loginErrorMessage;
  bool _hadStoredToken = false;
  int _loginGeneration = 0;
  bool _autoUpdateChecked = false;
  bool _disposed = false;

  Future<void> initialize() async {
    final data = await _store.load();
    final localeCode = data['locale'];
    if (localeCode is String && localeCode.isNotEmpty) {
      locale = Locale(localeCode);
    }
    final savedToken = data['token'];
    if (savedToken is String && savedToken.isNotEmpty) {
      _hadStoredToken = true;
      api.token = savedToken;
      await _tryRestoreSession();
    } else {
      status = AuthStatus.loggedOut;
      _notify();
    }
  }

  Future<void> retrySession() async {
    if (!_hadStoredToken || api.token == null || api.token!.isEmpty) {
      await initialize();
      return;
    }
    status = AuthStatus.loading;
    _notify();
    await _tryRestoreSession();
  }

  Future<void> _tryRestoreSession() async {
    try {
      final restored = await api.controlMe();
      if (!restored.isAdmin) {
        // A stale cached session for a non-administrator must never survive
        // into the next launch, otherwise the app would close on every start.
        await _enterDenied('ADMIN_REQUIRED');
        return;
      }
      user = restored;
      status = AuthStatus.loggedIn;
      loginErrorCode = null;
      loginErrorMessage = null;
      _notify();
    } on ApiFailure catch (e) {
      if (e.statusCode == 401) {
        api.token = null;
        _hadStoredToken = false;
        user = null;
        await _persist();
        status = AuthStatus.loggedOut;
        loginErrorCode = 'AUTH_INVALID';
      } else {
        status = AuthStatus.loggedOut;
        loginErrorCode = e.code;
        loginErrorMessage = e.message;
      }
      _notify();
    } catch (e) {
      status = AuthStatus.loggedOut;
      loginErrorCode = 'NETWORK_ERROR';
      _notify();
    }
  }

  /// Checks the GitHub release once per app process. HomeScreen calls this
  /// after entering the authenticated area; errors stay silent on launch.
  Future<UpdateCheck?> checkUpdateOnLaunch() async {
    if (_autoUpdateChecked) return null;
    _autoUpdateChecked = true;
    try {
      return await api.checkUpdate(
        currentVersion: kAppVersion,
        platform: Platform.isAndroid ? 'android' : 'windows',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _enterDenied(String? code) async {
    // Invalidate any in-flight poll and forget the local token before the
    // denied screen closes the process.
    _loginGeneration++;
    api.token = null;
    _hadStoredToken = false;
    user = null;
    status = AuthStatus.denied;
    loginErrorCode = code;
    loginErrorMessage = null;
    await _persist();
    _notify();
  }

  Future<void> startLogin() async {
    final generation = ++_loginGeneration;
    // A new OAuth attempt must not inherit an older session. In particular a
    // denied non-admin login should leave nothing for the next launch to
    // restore automatically.
    api.token = null;
    _hadStoredToken = false;
    user = null;
    await _persist();
    status = AuthStatus.waiting;
    loginErrorCode = null;
    loginErrorMessage = null;
    _notify();

    final platform = Platform.isAndroid ? 'android' : 'windows';
    late final AuthStartResult start;
    try {
      start = await api.startAuth(platform);
      if (generation != _loginGeneration) return;
      await PlatformBridge.openBrowser(start.authUrl);
    } on ApiFailure catch (e) {
      if (generation != _loginGeneration) return;
      status = AuthStatus.loggedOut;
      loginErrorCode = e.code;
      loginErrorMessage = e.message;
      _notify();
      return;
    } catch (_) {
      if (generation != _loginGeneration) return;
      status = AuthStatus.loggedOut;
      loginErrorCode = 'BROWSER_OPEN_FAILED';
      _notify();
      return;
    }

    final deadline = DateTime.now().add(const Duration(minutes: 5));
    var transientFailures = 0;
    while (generation == _loginGeneration && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (generation != _loginGeneration) return;
      try {
        final result = await api.pollAuth(start.flowId);
        if (generation != _loginGeneration) return;
        transientFailures = 0;
        switch (result.status) {
          case 'pending':
            continue;
          case 'authorized':
            final token = result.token;
            if (token == null || result.user == null) {
              status = AuthStatus.loggedOut;
              loginErrorCode = 'INVALID_RESPONSE';
              _notify();
              return;
            }
            if (!result.user!.isAdmin) {
              await _enterDenied('ADMIN_REQUIRED');
              return;
            }
            api.token = token;
            _hadStoredToken = true;
            user = result.user;
            status = AuthStatus.loggedIn;
            await _persist();
            _notify();
            return;
          case 'denied':
            await _enterDenied(result.errorCode ?? 'ACCESS_DENIED');
            return;
          case 'expired':
            status = AuthStatus.loggedOut;
            loginErrorCode = result.errorCode ?? 'AUTH_FLOW_EXPIRED';
            _notify();
            return;
          default:
            status = AuthStatus.loggedOut;
            loginErrorCode = result.errorCode ?? 'LOGIN_FAILED';
            loginErrorMessage = result.errorMessage;
            _notify();
            return;
        }
      } on ApiFailure catch (e) {
        if (generation != _loginGeneration) return;
        if (e.statusCode == 404 || e.statusCode == 409) {
          status = AuthStatus.loggedOut;
          loginErrorCode = e.code;
          _notify();
          return;
        }
        transientFailures++;
        if (transientFailures > 10) {
          status = AuthStatus.loggedOut;
          loginErrorCode = 'NETWORK_ERROR';
          _notify();
          return;
        }
      } catch (_) {
        if (generation != _loginGeneration) return;
        transientFailures++;
        if (transientFailures > 10) {
          status = AuthStatus.loggedOut;
          loginErrorCode = 'NETWORK_ERROR';
          _notify();
          return;
        }
      }
    }
    if (generation == _loginGeneration) {
      status = AuthStatus.loggedOut;
      loginErrorCode = 'AUTH_TIMEOUT';
      _notify();
    }
  }

  void cancelLogin() {
    _loginGeneration++;
    status = AuthStatus.loggedOut;
    loginErrorCode = null;
    loginErrorMessage = null;
    _notify();
  }

  Future<void> setLocale(Locale? value) async {
    locale = value;
    _notify();
    await _persist();
  }

  Future<void> signOut() async {
    try {
      if (api.token != null && api.token!.isNotEmpty) {
        await api.logout();
      }
    } catch (_) {
      // Best-effort server-side revoke; local logout must always succeed.
    }
    api.token = null;
    _hadStoredToken = false;
    user = null;
    status = AuthStatus.loggedOut;
    loginErrorCode = null;
    loginErrorMessage = null;
    await _persist();
    _notify();
  }

  Future<void> _persist() async {
    await _store.save(<String, dynamic>{
      'token': api.token,
      'locale': locale?.languageCode,
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
