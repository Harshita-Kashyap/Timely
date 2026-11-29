import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/lecture.dart';
import '../models/schedule_override.dart';
import '../models/subject.dart';
import '../services/prefs_store.dart';
import 'timetable_provider.dart';

const _uuid = Uuid();

/// One-off timetable changes: cancelled / replaced (swap, substitution) /
/// extra classes. One override per (date, slot).
class OverrideProvider extends ChangeNotifier {
  static const _key = 'timely_overrides_v1';
  final Map<String, ScheduleOverride> _byCell = {};
  bool isLoaded = false;

  static String _k(String dateKey, String slotId) => '$dateKey|$slotId';

  Future<void> loadFromStorage() async {
    final list = PrefsStore.parseList(await PrefsStore.readJson(_key), ScheduleOverride.fromJson);
    _byCell
      ..clear()
      ..addEntries(list.map((o) => MapEntry(_k(o.dateKey, o.slotId), o)));
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    PrefsStore.writeJson(_key, _byCell.values.map((o) => o.toJson()).toList());
  }

  List<ScheduleOverride> get all => List.unmodifiable(_byCell.values);

  ScheduleOverride? forCell(String dateKey, String slotId) => _byCell[_k(dateKey, slotId)];

  List<ScheduleOverride> forDate(String dateKey) =>
      _byCell.values.where((o) => o.dateKey == dateKey).toList();

  ScheduleOverride cancel(String dateKey, String slotId) =>
      _set(dateKey, slotId, OverrideType.cancelled, null);

  ScheduleOverride replace(String dateKey, String slotId, String subjectId) =>
      _set(dateKey, slotId, OverrideType.replaced, subjectId);

  ScheduleOverride addExtra(String dateKey, String slotId, String subjectId) =>
      _set(dateKey, slotId, OverrideType.extra, subjectId);

  ScheduleOverride _set(String dateKey, String slotId, OverrideType type, String? subjectId) {
    final o = ScheduleOverride(
        id: _uuid.v4(), dateKey: dateKey, slotId: slotId, type: type, subjectId: subjectId);
    _byCell[_k(dateKey, slotId)] = o;
    _commit();
    return o;
  }

  void remove(String dateKey, String slotId) {
    if (_byCell.remove(_k(dateKey, slotId)) != null) _commit();
  }

  /// Undo support.
  void restore(ScheduleOverride o) {
    _byCell[_k(o.dateKey, o.slotId)] = o;
    _commit();
  }

  /// Subject actually taking place in [slotId] on [date], or null when the
  /// slot is empty / cancelled. Single source of truth for the UI.
  Subject? resolve(TimetableProvider t, DateTime date, String slotId, String dateKey) {
    final weekday = WeekDay.values[date.weekday - 1];
    final base = t.days.contains(weekday) ? t.getSubjectAt(weekday, slotId) : null;
    final o = _byCell[_k(dateKey, slotId)];
    if (o == null) return base;
    if (o.type == OverrideType.cancelled) return null;
    return (o.subjectId == null ? null : t.getSubject(o.subjectId!)) ?? base;
  }

  void purgeSubject(String subjectId) {
    final before = _byCell.length;
    _byCell.removeWhere((_, o) => o.subjectId == subjectId);
    if (_byCell.length != before) _commit();
  }

  void purgeOrphaned(Set<String> validSubjectIds) {
    final before = _byCell.length;
    _byCell.removeWhere((_, o) => o.subjectId != null && !validSubjectIds.contains(o.subjectId));
    if (_byCell.length != before) _commit();
  }
}
