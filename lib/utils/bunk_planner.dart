import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import 'date_key.dart';
import 'schedule_lookup.dart';

/// A class that has not happened yet (and has no mark).
class UpcomingClass {
  final DateTime date;
  final TimeSlot slot;
  final Subject subject;
  const UpcomingClass(this.date, this.slot, this.subject);
  String get id => '${dateKey(date)}|${slot.id}';
}

/// Classes from today (only those without a mark) through the next [days] days,
/// honouring holidays and one-off changes.
List<UpcomingClass> upcomingClasses({
  required TimetableProvider timetable,
  required AttendanceProvider attendance,
  required bool Function(String dateKey) isHoliday,
  OverrideProvider? overrides,
  required DateTime now,
  int days = 14,
}) {
  final out = <UpcomingClass>[];
  for (var i = 0; i <= days; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    final key = dateKey(d);
    for (final (slot, subject) in entriesForDate(timetable, d, isHoliday: isHoliday(key), overrides: overrides)) {
      if (attendance.statusFor(key, slot.id) != null) continue;
      out.add(UpcomingClass(d, slot, subject));
    }
  }
  return out;
}

double? percentOf(int attended, int held) => held == 0 ? null : attended / held * 100;

/// Result of a what-if for one subject.
class Projection {
  final String subjectId;
  final String name;
  final int held;
  final int attended;
  final int skipped;
  final int attending;
  const Projection(this.subjectId, this.name, this.held, this.attended, this.skipped, this.attending);

  double? get current => percentOf(attended, held);
  double? get projected => percentOf(attended + attending, held + attending + skipped);
}

/// What happens to each subject's % if the classes in [skipIds] are skipped
/// and every other class in [classes] is attended.
List<Projection> projectBunks({
  required Iterable<UpcomingClass> classes,
  required Set<String> skipIds,
  required ({int held, int attended}) Function(String subjectId) countsFor,
}) {
  final skip = <String, int>{}, attend = <String, int>{};
  final names = <String, String>{};
  for (final c in classes) {
    names[c.subject.id] = c.subject.name;
    final m = skipIds.contains(c.id) ? skip : attend;
    m[c.subject.id] = (m[c.subject.id] ?? 0) + 1;
  }
  return [
    for (final id in names.keys)
      Projection(id, names[id]!, countsFor(id).held, countsFor(id).attended, skip[id] ?? 0, attend[id] ?? 0),
  ]..sort((a, b) => a.name.compareTo(b.name));
}
