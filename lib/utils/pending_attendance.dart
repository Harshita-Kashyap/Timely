import '../providers/attendance_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import 'date_key.dart';
import 'schedule_lookup.dart';

/// Past days (newest first) that had classes but at least one is unmarked.
/// Today is excluded (classes may still be ahead). Respects the semester
/// start date and holidays.
List<DateTime> unmarkedDates({
  required TimetableProvider timetable,
  required AttendanceProvider attendance,
  required bool Function(String dateKey) isHoliday,
  OverrideProvider? overrides,
  DateTime? now,
  int lookbackDays = 14,
}) {
  final n = now ?? DateTime.now();
  final start = timetable.semesterStartDate;
  final startDay = start == null ? null : DateTime(start.year, start.month, start.day);
  final result = <DateTime>[];
  for (var i = 1; i <= lookbackDays; i++) {
    final d = DateTime(n.year, n.month, n.day - i);
    if (startDay != null && d.isBefore(startDay)) break;
    final key = dateKey(d);
    final entries = entriesForDate(timetable, d, isHoliday: isHoliday(key), overrides: overrides);
    if (entries.any((e) => attendance.statusFor(key, e.$1.id) == null)) {
      result.add(d);
    }
  }
  return result;
}
