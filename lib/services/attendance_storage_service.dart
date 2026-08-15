import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/attendance_record.dart';

/// Attendance gets its own storage key rather than folding into the main
/// timetable blob — it grows over the whole semester while the timetable
/// itself is mostly static, so keeping them separate means loading/saving
/// one doesn't touch the other.
class AttendanceStorageService {
  static const _key = 'timely_attendance_v1';

  static Future<void> save(
    List<AttendanceRecord> records, {
    required int reminderHour,
    required int reminderMinute,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'records': records.map((r) => r.toJson()).toList(),
      'reminderHour': reminderHour,
      'reminderMinute': reminderMinute,
    };
    await prefs.setString(_key, jsonEncode(payload));
  }

  static Future<AttendanceStorageResult> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) {
      return AttendanceStorageResult(records: [], reminderHour: 20, reminderMinute: 0);
    }

    try {
      final decoded = jsonDecode(raw);

      // Backward compatible with the very first version of this file,
      // which stored a bare list instead of {records, reminderHour, ...}.
      if (decoded is List) {
        return AttendanceStorageResult(
          records: decoded
              .map((r) => AttendanceRecord.fromJson(r as Map<String, dynamic>))
              .toList(),
          reminderHour: 20,
          reminderMinute: 0,
        );
      }

      final Map<String, dynamic> json = decoded;
      final records = (json['records'] as List)
          .map((r) => AttendanceRecord.fromJson(r as Map<String, dynamic>))
          .toList();

      return AttendanceStorageResult(
        records: records,
        reminderHour: json['reminderHour'] as int? ?? 20,
        reminderMinute: json['reminderMinute'] as int? ?? 0,
      );
    } catch (e) {
      return AttendanceStorageResult(records: [], reminderHour: 20, reminderMinute: 0);
    }
  }
}

class AttendanceStorageResult {
  final List<AttendanceRecord> records;
  final int reminderHour;
  final int reminderMinute;

  AttendanceStorageResult({
    required this.records,
    required this.reminderHour,
    required this.reminderMinute,
  });
}
