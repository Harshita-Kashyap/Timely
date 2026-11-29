import '../models/lecture.dart';
import '../models/schedule_override.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import 'date_key.dart';

/// (slot, subject) pairs that actually take place on [date], in time order.
///
/// Applies one-off [overrides] (cancelled classes disappear, replaced ones
/// show the substitute, extra classes appear — even on a normally off day).
List<(TimeSlot, Subject)> entriesForDate(
  TimetableProvider provider,
  DateTime date, {
  bool isHoliday = false,
  OverrideProvider? overrides,
}) {
  if (isHoliday) return [];
  final key = dateKey(date);
  final weekday = WeekDay.values[date.weekday - 1];
  final dayEnabled = provider.days.contains(weekday);
  if (!dayEnabled && (overrides == null || overrides.forDate(key).isEmpty)) return [];

  final result = <(TimeSlot, Subject)>[];
  for (final slot in provider.slots) {
    if (slot.isBreak) continue;
    Subject? subject = dayEnabled ? provider.getSubjectAt(weekday, slot.id) : null;
    final o = overrides?.forCell(key, slot.id);
    if (o != null) {
      if (o.type == OverrideType.cancelled) continue;
      final sub = o.subjectId == null ? null : provider.getSubject(o.subjectId!);
      subject = sub ?? subject;
    }
    if (subject != null) result.add((slot, subject));
  }
  return result;
}

/// One line describing an override, e.g. "❌ Maths (10:00 AM) cancelled".
String describeOverride(TimetableProvider provider, ScheduleOverride o, DateTime date) {
  final weekday = WeekDay.values[date.weekday - 1];
  var time = '';
  for (final s in provider.slots) {
    if (s.id == o.slotId) time = s.formattedTime;
  }
  final base = provider.days.contains(weekday) ? provider.getSubjectAt(weekday, o.slotId) : null;
  final sub = o.subjectId == null ? null : provider.getSubject(o.subjectId!);
  switch (o.type) {
    case OverrideType.cancelled:
      return '❌ ${base?.name ?? 'Class'} ($time) cancelled';
    case OverrideType.replaced:
      return '🔁 ${base?.name ?? 'Class'} → ${sub?.name ?? 'Other'} ($time)';
    case OverrideType.extra:
      return '➕ Extra: ${sub?.name ?? 'Class'} ($time)';
  }
}

/// All one-off changes for [date], in slot (time) order.
List<String> describeChanges(TimetableProvider provider, OverrideProvider overrides, DateTime date) {
  final key = dateKey(date);
  return [
    for (final slot in provider.slots)
      if (overrides.forCell(key, slot.id) != null)
        describeOverride(provider, overrides.forCell(key, slot.id)!, date),
  ];
}
