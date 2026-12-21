import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Tiny JSON document store: one file per key in the app documents folder.
/// This is the persistence boundary; swap for an API client when a backend exists.
class LocalStore {
  final Directory _dir;
  LocalStore._(this._dir);

  static Future<LocalStore> open() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/simora_store');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return LocalStore._(dir);
  }

  /// For tests: store in an arbitrary directory.
  static LocalStore at(Directory dir) {
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return LocalStore._(dir);
  }

  File _file(String key) => File('${_dir.path}/$key.json');

  dynamic read(String key) {
    final f = _file(key);
    if (!f.existsSync()) return null;
    try {
      return jsonDecode(f.readAsStringSync());
    } catch (_) {
      return null; // corrupt file: treat as missing rather than crash the app
    }
  }

  /// Writes atomically (temp file + rename) so a crash mid-write can't corrupt data.
  void write(String key, Object? value) {
    final f = _file(key);
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(value), flush: true);
    tmp.renameSync(f.path);
  }

  void wipe() {
    for (final f in _dir.listSync()) {
      f.deleteSync(recursive: true);
    }
  }
}
