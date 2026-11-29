import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class BackupException implements Exception {
  final String message;
  BackupException(this.message);
  @override
  String toString() => message;
}

/// Whole-app backup: every `timely_*` preference as one JSON file.
class BackupService {
  BackupService._();
  static const appId = 'timely';
  static const preRestoreKey = 'timely_pre_restore_snapshot';

  static bool isDataKey(String k) =>
      k.startsWith('timely_') && !k.endsWith('_corrupt_backup') && k != preRestoreKey;

  static String encode(Map<String, String> data, DateTime now) => const JsonEncoder.withIndent(' ').convert({
        'app': appId,
        'version': 1,
        'createdAt': now.toIso8601String(),
        'data': data,
      });

  /// Validates and returns the preference map. Throws [BackupException].
  static Map<String, String> decode(String raw) {
    Object? json;
    try {
      json = jsonDecode(raw);
    } catch (_) {
      throw BackupException('This is not a Timely backup (unreadable text).');
    }
    if (json is! Map || json['app'] != appId || json['data'] is! Map) {
      throw BackupException('This is not a Timely backup.');
    }
    final out = <String, String>{};
    for (final e in (json['data'] as Map).entries) {
      final k = e.key.toString();
      final v = e.value;
      if (!isDataKey(k) || v is! String) continue;
      try {
        jsonDecode(v);
      } catch (_) {
        throw BackupException('The backup contains damaged data ($k). Nothing was changed.');
      }
      out[k] = v;
    }
    if (out.isEmpty) throw BackupException('The backup is empty.');
    return out;
  }

  static Future<Map<String, String>> _current() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final k in prefs.getKeys())
        if (isDataKey(k) && prefs.getString(k) != null) k: prefs.getString(k)!,
    };
  }

  static Future<String> exportAll({DateTime? now}) async =>
      encode(await _current(), now ?? DateTime.now());

  /// Replaces ALL current data with the backup. A safety copy of the previous
  /// data is kept under [preRestoreKey]. Returns the number of keys restored.
  static Future<int> importAll(String raw, {DateTime? now}) async {
    final incoming = decode(raw); // throws before touching anything
    final prefs = await SharedPreferences.getInstance();
    final before = await _current();
    await prefs.setString(preRestoreKey, encode(before, now ?? DateTime.now()));
    for (final k in before.keys) {
      if (!incoming.containsKey(k)) await prefs.remove(k);
    }
    for (final e in incoming.entries) {
      await prefs.setString(e.key, e.value);
    }
    return incoming.length;
  }
}
