import '../models/attendance_record.dart';
import 'prefs_store.dart';

class AttendanceStorageService {
  static const _key = 'timely_attendance_v1';

  static Future<void> save(
    List<AttendanceRecord> records, {
    required int reminderHour,
    required int reminderMinute,
    double targetPercent = 75,
  }) =>
      PrefsStore.writeJson(_key, {
        'records': records.map((r) => r.toJson()).toList(),
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'targetPercent': targetPercent,
      });

  static Future<AttendanceStorageResult> load() async {
    final decoded = await PrefsStore.readJson(_key);
    if (decoded == null) return AttendanceStorageResult.empty();
    // Oldest format: a bare list of records.
    if (decoded is List) {
      return AttendanceStorageResult(
        records: PrefsStore.parseList(decoded, AttendanceRecord.fromJson),
        reminderHour: 20,
        reminderMinute: 0,
        targetPercent: 75,
      );
    }
    if (decoded is! Map) {
      await PrefsStore.backupRaw(_key);
      return AttendanceStorageResult.empty();
    }
    return AttendanceStorageResult(
      records: PrefsStore.parseList(decoded['records'], AttendanceRecord.fromJson),
      reminderHour: decoded['reminderHour'] as int? ?? 20,
      reminderMinute: decoded['reminderMinute'] as int? ?? 0,
      targetPercent: (decoded['targetPercent'] as num?)?.toDouble() ?? 75,
    );
  }
}

class AttendanceStorageResult {
  final List<AttendanceRecord> records;
  final int reminderHour;
  final int reminderMinute;
  final double targetPercent;
  AttendanceStorageResult({
    required this.records,
    required this.reminderHour,
    required this.reminderMinute,
    required this.targetPercent,
  });
  factory AttendanceStorageResult.empty() => AttendanceStorageResult(
      records: [], reminderHour: 20, reminderMinute: 0, targetPercent: 75);
}
