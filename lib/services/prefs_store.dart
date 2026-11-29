import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Safe JSON persistence on top of SharedPreferences.
///
/// * Corrupt data is never silently discarded: the raw string is copied to
///   `<key>_corrupt_backup` before the caller falls back to defaults.
/// * One bad row never kills a whole list ([parseList] skips it).
class PrefsStore {
  PrefsStore._();

  static String backupKey(String key) => '${key}_corrupt_backup';

  static Future<Object?> readJson(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (e) {
      debugPrint('PrefsStore: corrupt JSON for $key: $e');
      await prefs.setString(backupKey(key), raw);
      return null;
    }
  }

  /// Keep a copy of the raw value (used when JSON is valid but the shape is wrong).
  static Future<void> backupRaw(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw != null) await prefs.setString(backupKey(key), raw);
  }

  static Future<void> _lastWrite = Future<void>.value();

  /// Writes are queued so they always land in call order.
  static Future<void> writeJson(String key, Object value) {
    final next = _lastWrite.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(key, jsonEncode(value));
      } catch (e) {
        debugPrint('PrefsStore: failed to save $key: $e');
      }
    });
    _lastWrite = next;
    return next;
  }

  /// Completes when every write queued so far has finished (used by tests).
  static Future<void> flush() => _lastWrite;

  static List<T> parseList<T>(
    Object? raw,
    T Function(Map<String, dynamic>) parse,
  ) {
    if (raw is! List) return <T>[];
    final out = <T>[];
    for (final item in raw) {
      try {
        if (item is Map) out.add(parse(Map<String, dynamic>.from(item)));
      } catch (e) {
        debugPrint('PrefsStore: skipped unreadable row: $e');
      }
    }
    return out;
  }
}
