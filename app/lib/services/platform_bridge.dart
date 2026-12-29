import 'dart:io';

import 'package:flutter/services.dart';

/// Small bridge for the few platform actions that would otherwise require
/// native plugins. Keeping this plugin-free avoids Flutter's Windows symlink
/// requirement (Developer Mode) and keeps the build self-contained.
class PlatformBridge {
  static const MethodChannel _channel = MethodChannel('pw.selfice.liao_admin/platform');

  static Future<void> openBrowser(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw const FormatException('Invalid URL');
    }
    if (Platform.isAndroid) {
      final ok = await _channel.invokeMethod<bool>('openBrowser', <String, dynamic>{'url': url});
      if (ok != true) throw Exception('openBrowser failed');
      return;
    }
    if (Platform.isWindows) {
      await Process.start(
        'rundll32.exe',
        <String>['url.dll,FileProtocolHandler', url],
        mode: ProcessStartMode.detached,
      );
      return;
    }
    if (Platform.isMacOS) {
      await Process.start('open', <String>[url], mode: ProcessStartMode.detached);
      return;
    }
    await Process.start('xdg-open', <String>[url], mode: ProcessStartMode.detached);
  }

  static Future<String> getStorageDir() async {
    if (Platform.isAndroid) {
      final dir = await _channel.invokeMethod<String>('getStorageDir');
      if (dir != null && dir.isNotEmpty) return dir;
    }
    final home = Platform.environment['APPDATA'] ?? Platform.environment['HOME'] ?? Directory.current.path;
    final String dir;
    if (Platform.isWindows) {
      dir = '$home\\LiaoAdministrativeSystem';
    } else if (Platform.isMacOS) {
      dir = '$home/Library/Application Support/LiaoAdministrativeSystem';
    } else {
      dir = '$home/.local/share/liao-administrative-system';
    }
    await Directory(dir).create(recursive: true);
    return dir;
  }

  static Future<void> exitApp() async {
    if (Platform.isAndroid) {
      await SystemNavigator.pop();
      return;
    }
    exit(0);
  }
}
