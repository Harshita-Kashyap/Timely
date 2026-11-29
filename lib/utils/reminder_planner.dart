import '../models/lecture.dart';
import '../models/schedule_override.dart';
import '../models/scheduled_lecture.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../services/notification_service.dart' show attendancePayload;
import 'date_key.dart';

class PlannedReminder {
  final DateTime at;
  final String title;
  final String body;
  final String? payload;
  const PlannedReminder({required this.at, required this.title, required this.body, this.payload});
}

/// Pure function: which lecture reminders should exist right now?
///
/// One-shot reminders for the next [lookaheadDays] days, skipping holidays and
/// cancelled classes, and honouring replaced/extra classes ([overrides]).
List<PlannedReminder> planLectureReminders({
  required Iterable<ScheduledLecture> lectures,
  required DateTime now,
  required bool Function(String dateKey) isHoliday,
  Iterable<ScheduleOverride> overrides = const [],
  Subject? Function(String subjectId)? subjectOf,
  TimeSlot? Function(String slotId)? slotOf,
  int leadMinutes = 10,
  bool endReminders = false,
  int lookaheadDays = 14,
  int maxItems = 200,
}) {
  final byDay = <WeekDay, List<ScheduledLecture>>{};
  for (final l in lectures) {
    byDay.putIfAbsent(l.day, () => []).add(l);
  }
  final overridesByDate = <String, Map<String, ScheduleOverride>>{};
  for (final o in overrides) {
    overridesByDate.putIfAbsent(o.dateKey, () => {})[o.slotId] = o;
  }

  final out = <PlannedReminder>[];
  void add(DateTime d, TimeSlot slot, Subject subject, bool lab) {
    final at = DateTime(d.year, d.month, d.day, slot.startTime.hour, slot.startTime.minute)
        .subtract(Duration(minutes: leadMinutes));
    final where = [subject.section, subject.roomOrLabNo].whereType<String>().join(' · ');
    if (at.isAfter(now)) {
      out.add(PlannedReminder(
        at: at,
        title: '${lab ? 'Lab' : 'Upcoming'}: ${subject.name}',
        body: 'Starts at ${slot.formattedTime}${where.isEmpty ? '' : ' · $where'}',
      ));
    }
    if (endReminders) {
      final end = DateTime(d.year, d.month, d.day, slot.endTime.hour, slot.endTime.minute);
      if (end.isAfter(now)) {
        out.add(PlannedReminder(
          at: end,
          title: 'Class over: ${subject.name}',
          body: 'Tap to mark attendance',
          payload: attendancePayload,
        ));
      }
    }
  }

  for (var i = 0; i <= lookaheadDays; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    final key = dateKey(d);
    if (isHoliday(key)) continue;
    final ov = Map<String, ScheduleOverride>.of(overridesByDate[key] ?? const {});

    for (final l in byDay[WeekDay.values[d.weekday - 1]] ?? const <ScheduledLecture>[]) {
      final o = ov.remove(l.slot.id);
      if (o?.type == OverrideType.cancelled) continue;
      final sub = (o?.subjectId == null ? null : subjectOf?.call(o!.subjectId!)) ?? l.subject;
      add(d, l.slot, sub, l.occurrenceType == LectureType.lab);
    }
    // Leftovers: extra classes (or replacements of an empty cell).
    for (final o in ov.values) {
      if (o.type == OverrideType.cancelled || o.subjectId == null) continue;
      final slot = slotOf?.call(o.slotId);
      final sub = subjectOf?.call(o.subjectId!);
      if (slot == null || sub == null || slot.isBreak) continue;
      add(d, slot, sub, sub.subjectType == SubjectType.practical);
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.length > maxItems ? out.sublist(0, maxItems) : out;
}
