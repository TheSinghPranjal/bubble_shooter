import 'dart:convert';
import '../models/game_save.dart';

/// Raw text storage: Hive in the app, a map in tests, possibly a cloud later.
abstract interface class SaveStore {
  String? read(String key);
  Future<void> write(String key, String value);
}

class MemorySaveStore implements SaveStore {
  final Map<String, String> data = {};
  @override
  String? read(String key) => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

typedef Migration = Map<String, dynamic> Function(Map<String, dynamic> data);

class SaveRepository {
  SaveRepository(this.store, {this.version = currentVersion, this.migrations = const {}});
  static const currentVersion = 1;
  final SaveStore store;
  final int version;

  /// `migrations[n]` upgrades data from version n to n + 1.
  final Map<int, Migration> migrations;
  Future<void> _queue = Future.value();

  /// Primary copy, then backup, then a new player. Never throws.
  GameSave load() {
    for (final key in ['primary', 'backup']) {
      final text = store.read(key);
      if (text == null) continue;
      try {
        return _decode(text);
      } catch (_) {
        // Keep unreadable data for support instead of losing it on the next write.
        store.write('rejected_$key', text);
      }
    }
    return const GameSave();
  }

  GameSave _decode(String text) {
    final envelope = jsonDecode(text) as Map<String, dynamic>;
    var v = envelope['v'] as int;
    final body = envelope['data'] as String;
    if (checksum(body) != envelope['crc']) throw const FormatException('Checksum mismatch');
    if (v > version) throw FormatException('Save version $v is newer than the app');
    var data = jsonDecode(body) as Map<String, dynamic>;
    for (; v < version; v++) {
      final step = migrations[v];
      if (step == null) throw FormatException('No migration from $v');
      data = step(data);
    }
    return GameSave.fromJson(data);
  }

  /// Writes are chained; the last good primary is copied to backup first.
  Future<void> save(GameSave save) => _queue = _queue.catchError((_) {}).then((_) async {
        final previous = store.read('primary');
        if (previous != null && _isValid(previous)) await store.write('backup', previous);
        final body = jsonEncode(save.toJson());
        await store.write('primary', jsonEncode({'v': version, 'crc': checksum(body), 'data': body}));
      });

  bool _isValid(String text) {
    try {
      final e = jsonDecode(text) as Map<String, dynamic>;
      return checksum(e['data'] as String) == e['crc'];
    } catch (_) {
      return false;
    }
  }

  /// FNV-1a over UTF-16 units.
  static int checksum(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }
}
