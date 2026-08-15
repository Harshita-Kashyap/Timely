import 'lecture.dart';
import 'timeslot.dart';
import 'subject.dart';

/// A resolved (day, slot, subject) triple, used for notification scheduling.
///
/// Kept subject-based rather than lecture-based so the notification layer
/// never needs to know about the subjectId indirection — the provider
/// resolves Lecture -> Subject once and hands out plain data.
class ScheduledLecture {
  final WeekDay day;
  final TimeSlot slot;
  final Subject subject;

  const ScheduledLecture({
    required this.day,
    required this.slot,
    required this.subject,
  });

  /// Stable key identifying "this day+slot", independent of subject content.
  String get key => '${day.name}_${slot.id}';

  /// Changes if anything about the reminder text/timing would change.
  String get signature =>
      '${subject.name}|${slot.startTime.hour}:${slot.startTime.minute}';
}
