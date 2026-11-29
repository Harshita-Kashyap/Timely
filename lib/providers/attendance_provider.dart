import 'package:flutter/material.dart';
import '../models/attendance_record.dart';
import '../services/attendance_storage_service.dart';

/// Resolves which slot ids a subject occupied on a date (used to upgrade
/// records saved before attendance became per-lecture).
typedef LegacySlotResolver = List<String> Function(String dateKey, String subjectId);

/// Attendance is tracked PER LECTURE: one record per (date, slot). A subject
/// with two slots in a day (e.g. a 2-hour lab) therefore counts two classes.
class AttendanceProvider extends ChangeNotifier {
  final Map<String, AttendanceRecord> _byCell = {};
  Map<String, ({int held, int attended})>? _counts;

  bool isLoaded = false;
  int reminderHour = 20;
  int reminderMinute = 0;
  double targetPercent = 75;

  static String _k(String dateKey, String slotId) => '$dateKey|$slotId';
  static String _cell(AttendanceRecord r) =>
      _k(r.dateKey, r.slotId ?? AttendanceRecord.legacySlotFor(r.subjectId));

  Future<void> loadFromStorage() async {
    final result = await AttendanceStorageService.load();
    _byCell.clear();
    for (final r in result.records) {
      _byCell[_cell(r)] = r;
    }
    reminderHour = result.reminderHour;
    reminderMinute = result.reminderMinute;
    targetPercent = result.targetPercent;
    _counts = null;
    isLoaded = true;
    notifyListeners();
  }

  /// Upgrades records without a slot. Returns true if anything changed.
  bool migrateLegacy(LegacySlotResolver resolve) {
    final legacy = _byCell.values.where((r) => r.slotId == null).toList();
    if (legacy.isEmpty) return false;
    for (final r in legacy) {
      _byCell.remove(_cell(r));
      var slots = <String>[];
      try {
        slots = resolve(r.dateKey, r.subjectId);
      } catch (_) {}
      if (slots.isEmpty) slots = [AttendanceRecord.legacySlotFor(r.subjectId)];
      for (final s in slots) {
        _byCell.putIfAbsent(_k(r.dateKey, s), () => r.copyWith(slotId: s));
      }
    }
    _commit();
    return true;
  }

  void _commit() {
    _counts = null;
    notifyListeners();
    AttendanceStorageService.save(
      _byCell.values.toList(),
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
      targetPercent: targetPercent,
    );
  }

  void setReminderTime(int hour, int minute) {
    reminderHour = hour;
    reminderMinute = minute;
    _commit();
  }

  void setTarget(double percent) {
    targetPercent = percent.clamp(1, 100).toDouble();
    _commit();
  }

  // ---- reads --------------------------------------------------------------
  AttendanceStatus? statusFor(String dateKey, String slotId) =>
      _byCell[_k(dateKey, slotId)]?.status;

  List<AttendanceRecord> recordsForDate(String dateKey) =>
      _byCell.values.where((r) => r.dateKey == dateKey).toList();

  Map<String, ({int held, int attended})> _computeCounts() {
    final held = <String, int>{};
    final attended = <String, int>{};
    for (final r in _byCell.values) {
      if (r.status == AttendanceStatus.notHeld) continue;
      held[r.subjectId] = (held[r.subjectId] ?? 0) + 1;
      if (r.status == AttendanceStatus.present) {
        attended[r.subjectId] = (attended[r.subjectId] ?? 0) + 1;
      }
    }
    return {
      for (final id in held.keys) id: (held: held[id]!, attended: attended[id] ?? 0),
    };
  }

  ({int held, int attended}) countsFor(String subjectId) =>
      (_counts ??= _computeCounts())[subjectId] ?? (held: 0, attended: 0);

  double? percentFor(String subjectId) {
    final c = countsFor(subjectId);
    return c.held == 0 ? null : c.attended / c.held * 100;
  }

  /// Weighted overall %: total attended / total held (not an average of
  /// per-subject percentages, which over-weights subjects with few classes).
  double? overallPercent(Iterable<String> subjectIds) {
    var held = 0, attended = 0;
    for (final id in subjectIds) {
      final c = countsFor(id);
      held += c.held;
      attended += c.attended;
    }
    return held == 0 ? null : attended / held * 100;
  }

  /// Classes that can still be missed while staying >= target.
  int classesCanSkip(String subjectId, {double? target}) {
    final t = target ?? targetPercent;
    final c = countsFor(subjectId);
    final x = c.attended * 100 / t - c.held;
    return x <= 0 ? 0 : (x + 1e-9).floor();
  }

  /// Consecutive classes to attend to reach target.
  int classesNeeded(String subjectId, {double? target}) {
    final t = target ?? targetPercent;
    if (t >= 100) return 0;
    final c = countsFor(subjectId);
    if (c.held == 0 || c.attended * 100 >= t * c.held) return 0;
    final y = (t * c.held - 100 * c.attended) / (100 - t);
    return (y - 1e-9).ceil();
  }

  // ---- writes -------------------------------------------------------------
  void setStatus(String dateKey, String slotId, String subjectId, AttendanceStatus status) {
    _byCell[_k(dateKey, slotId)] = AttendanceRecord(
        dateKey: dateKey, subjectId: subjectId, slotId: slotId, status: status);
    _commit();
  }

  /// [items] are (slotId, subjectId) pairs.
  void setStatusForMany(String dateKey, Iterable<(String, String)> items, AttendanceStatus status) {
    for (final (slotId, subjectId) in items) {
      _byCell[_k(dateKey, slotId)] = AttendanceRecord(
          dateKey: dateKey, subjectId: subjectId, slotId: slotId, status: status);
    }
    _commit();
  }

  void clearStatus(String dateKey, String slotId) {
    if (_byCell.remove(_k(dateKey, slotId)) != null) _commit();
  }

  void clearDates(Iterable<String> dateKeys) {
    final set = dateKeys.toSet();
    final before = _byCell.length;
    _byCell.removeWhere((_, r) => set.contains(r.dateKey));
    if (_byCell.length != before) _commit();
  }

  /// Replace everything recorded for [dateKey] (used by Undo).
  void replaceDate(String dateKey, List<AttendanceRecord> records) {
    _byCell.removeWhere((_, r) => r.dateKey == dateKey);
    for (final r in records) {
      _byCell[_cell(r)] = r;
    }
    _commit();
  }

  void purgeSubject(String subjectId) {
    final before = _byCell.length;
    _byCell.removeWhere((_, r) => r.subjectId == subjectId);
    if (_byCell.length != before) _commit();
  }

  void purgeOrphaned(Set<String> validSubjectIds) {
    final before = _byCell.length;
    _byCell.removeWhere((_, r) => !validSubjectIds.contains(r.subjectId));
    if (_byCell.length != before) _commit();
  }
}
