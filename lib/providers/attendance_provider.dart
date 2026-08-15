import 'package:flutter/material.dart';

import '../models/attendance_record.dart';
import '../services/attendance_storage_service.dart';

/// Kept separate from TimetableProvider on purpose: attendance data grows
/// continuously over a semester while the timetable itself barely changes,
/// and nothing about the existing grid/subject code needs to know
/// attendance exists. Screens that need both simply watch both providers.
class AttendanceProvider extends ChangeNotifier {
  List<AttendanceRecord> _records = [];
  bool isLoaded = false;

  int reminderHour = 20;
  int reminderMinute = 0;

  Future<void> loadFromStorage() async {
    final result = await AttendanceStorageService.load();
    _records = result.records;
    reminderHour = result.reminderHour;
    reminderMinute = result.reminderMinute;
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    AttendanceStorageService.save(
      _records,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
  }

  void setReminderTime(int hour, int minute) {
    reminderHour = hour;
    reminderMinute = minute;
    _commit();
  }

  /// -----------------------------
  /// READ
  /// -----------------------------

  AttendanceStatus? statusFor(String dateKey, String subjectId) {
    for (final r in _records) {
      if (r.dateKey == dateKey && r.subjectId == subjectId) return r.status;
    }
    return null;
  }

  List<AttendanceRecord> recordsForDate(String dateKey) =>
      _records.where((r) => r.dateKey == dateKey).toList();

  /// (held, attended) counts for one subject across all recorded history.
  /// "Held" excludes notHeld records — a cancelled class shouldn't count
  /// against or for the percentage.
  ({int held, int attended}) countsFor(String subjectId) {
    int held = 0;
    int attended = 0;
    for (final r in _records) {
      if (r.subjectId != subjectId) continue;
      if (r.status == AttendanceStatus.notHeld) continue;
      held++;
      if (r.status == AttendanceStatus.present) attended++;
    }
    return (held: held, attended: attended);
  }

  /// Null if the subject has no recorded held classes yet.
  double? percentFor(String subjectId) {
    final c = countsFor(subjectId);
    if (c.held == 0) return null;
    return (c.attended / c.held) * 100;
  }

  /// Simple average of each subject's percentage (only subjects with at
  /// least one held class count). Used for the Today card badge. Null if
  /// nothing has been marked yet anywhere.
  double? overallPercent(List<String> subjectIds) {
    final percents = subjectIds
        .map(percentFor)
        .whereType<double>()
        .toList();
    if (percents.isEmpty) return null;
    return percents.reduce((a, b) => a + b) / percents.length;
  }

  /// -----------------------------
  /// WRITE
  /// -----------------------------

  void setStatus(String dateKey, String subjectId, AttendanceStatus status) {
    _records.removeWhere(
      (r) => r.dateKey == dateKey && r.subjectId == subjectId,
    );
    _records.add(
      AttendanceRecord(dateKey: dateKey, subjectId: subjectId, status: status),
    );
    _commit();
  }

  /// "Mark all present/absent" shortcut. Only touches the given subject
  /// ids (i.e. whatever's actually scheduled that day), and deliberately
  /// does not offer a "mark all not held" bulk action — that's rare enough
  /// per-subject that a bulk version would mostly be a misclick risk.
  void setStatusForMany(
    String dateKey,
    Iterable<String> subjectIds,
    AttendanceStatus status,
  ) {
    for (final id in subjectIds) {
      _records.removeWhere((r) => r.dateKey == dateKey && r.subjectId == id);
      _records.add(
        AttendanceRecord(dateKey: dateKey, subjectId: id, status: status),
      );
    }
    _commit();
  }

  void clearStatus(String dateKey, String subjectId) {
    _records.removeWhere(
      (r) => r.dateKey == dateKey && r.subjectId == subjectId,
    );
    _commit();
  }

  /// Called when a subject is deleted from TimetableProvider — keeps
  /// history from accumulating orphaned records for subjects that no
  /// longer exist.
  void purgeSubject(String subjectId) {
    final before = _records.length;
    _records.removeWhere((r) => r.subjectId == subjectId);
    if (_records.length != before) _commit();
  }
}
