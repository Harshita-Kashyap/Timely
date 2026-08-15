import '../models/lecture.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/timetable_provider.dart';

/// Every non-break (slot, subject) pair scheduled on [date]'s weekday.
///
/// The calendar has no schedule data of its own — it's purely a
/// date-shaped view onto the same weekly grid the Home screen shows, so
/// this one lookup is shared by both the calendar and the attendance
/// screen instead of being duplicated.
///
/// [isHoliday] short-circuits to an empty list: a holiday means no classes
/// happen that date regardless of what the recurring weekday template
/// says. Callers pass this in (from HolidayProvider) rather than this
/// function reaching for it itself, keeping this file free of a dependency
/// on the holiday feature.
List<(TimeSlot, Subject)> entriesForDate(
  TimetableProvider provider,
  DateTime date, {
  bool isHoliday = false,
}) {
  if (isHoliday) return [];

  final weekday = WeekDay.values[date.weekday - 1];
  if (!provider.days.contains(weekday)) return [];

  final result = <(TimeSlot, Subject)>[];
  for (final slot in provider.slots) {
    if (slot.isBreak) continue;
    final subject = provider.getSubjectAt(weekday, slot.id);
    if (subject != null) result.add((slot, subject));
  }
  return result;
}
