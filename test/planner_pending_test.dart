import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/attendance_record.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/providers/attendance_provider.dart';
import 'package:timely/providers/timetable_provider.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/utils/pending_attendance.dart';
import 'package:timely/utils/reminder_planner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TimetableProvider t;
  late Subject maths;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    t = TimetableProvider();
    maths = t.createSubject(name: 'Maths', subjectType: SubjectType.theory, roomOrLabNo: '204');
    t.assignSubject(WeekDay.monday, 'slot1', maths.id);
  });

  group('planLectureReminders', () {
    // 2026-11-08 is a Sunday; Mondays are Nov 9 and Nov 16.
    final sunday = DateTime(2026, 11, 8);
    DateTime at(int day) {
      final s = t.slots.firstWhere((s) => s.id == 'slot1').startTime;
      return DateTime(2026, 11, day, s.hour, s.minute).subtract(const Duration(minutes: 10));
    }

    test('one-shot reminders for each upcoming occurrence, lead time applied', () {
      final plan = planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false);
      expect(plan.map((p) => p.at), [at(9), at(16)]);
      expect(plan.first.title, 'Upcoming: Maths');
      expect(plan.first.body, contains('204'));
    });

    test('holidays are skipped (the old weekly repeat could not do this)', () {
      final plan = planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (k) => k == '2026-11-09');
      expect(plan.map((p) => p.at), [at(16)]);
    });

    test('reminders already in the past are dropped; cap respected; window respected', () {
      final monday9am = DateTime(2026, 11, 9, 23, 0);
      expect(planLectureReminders(lectures: t.scheduledLectures, now: monday9am, isHoliday: (_) => false).map((p) => p.at), [at(16), at(23)]); // 14-day window reaches Nov 23
      expect(planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false, maxItems: 1), hasLength(1));
      expect(planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false, lookaheadDays: 3), hasLength(1));
    });

    test('lab lectures are titled "Lab:"', () {
      final lab = t.createSubject(name: 'Chem', subjectType: SubjectType.practical);
      t.assignSubject(WeekDay.tuesday, 'slot1', lab.id);
      final plan = planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false);
      expect(plan.any((p) => p.title == 'Lab: Chem'), isTrue);
    });
  });

  group('unmarkedDates', () {
    final tuesday = DateTime(2026, 11, 10);
    late AttendanceProvider a;
    setUp(() => a = AttendanceProvider());

    test('yesterday (Monday) with an unmarked class is reported; today is not', () {
      final r = unmarkedDates(timetable: t, attendance: a, isHoliday: (_) => false, now: tuesday, lookbackDays: 3);
      expect(r, [DateTime(2026, 11, 9)]);
    });
    test('marked -> not reported', () {
      a.setStatus('2026-11-09', 'slot1', maths.id, AttendanceStatus.present);
      expect(unmarkedDates(timetable: t, attendance: a, isHoliday: (_) => false, now: tuesday, lookbackDays: 3), isEmpty);
    });
    test('holiday -> not reported', () {
      expect(unmarkedDates(timetable: t, attendance: a, isHoliday: (k) => k == '2026-11-09', now: tuesday, lookbackDays: 3), isEmpty);
    });
    test('days before the semester start are ignored', () {
      t.semesterStartDate = DateTime(2026, 11, 10);
      expect(unmarkedDates(timetable: t, attendance: a, isHoliday: (_) => false, now: tuesday, lookbackDays: 3), isEmpty);
    });
  });
}
