import 'dart:convert';
import 'dart:io';

import 'platform_bridge.dart';

class LocalStore {
  File? _file;

  Future<File> _getFile() async {
    final existing = _file;
    if (existing != null) return existing;
    final dir = await PlatformBridge.getStorageDir();
    final file = File('$dir${Platform.pathSeparator}local.json');
    _file = file;
    return file;
  }

  Future<Map<String, dynamic>> load() async {
    try {
      final file = await _getFile();
      if (!await file.exists()) return <String, dynamic>{};
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    try {
      final file = await _getFile();
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data), flush: true);
      if (await file.exists()) {
        await file.delete();
      }
      await tmp.rename(file.path);
    } catch (_) {
      // Local preference persistence is best-effort; never block the UI on it.
    }
  }
}
