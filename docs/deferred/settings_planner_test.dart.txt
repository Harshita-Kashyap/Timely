import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timely/services/prefs_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/daily_note.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/providers/notes_provider.dart';
import 'package:timely/providers/settings_provider.dart';
import 'package:timely/providers/timetable_provider.dart';
import 'package:timely/services/notification_service.dart';
import 'package:timely/utils/reminder_planner.dart';
import 'package:timely/widgets/premium.dart';
import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('SettingsProvider', () {
    test('defaults, first-launch flag, persistence and validation', () async {
      final s = SettingsProvider();
      expect(await s.loadFromStorage(), isFalse); // nothing saved yet
      expect([s.themeMode, s.lectureLeadMinutes, s.deadlineLeadHours, s.endOfClassReminder, s.haptics], [ThemeMode.system, 10, 12, false, true]);
      s.setThemeMode(ThemeMode.dark);
      s.setLectureLead(15);
      s.setLectureLead(7); // not an allowed option -> ignored
      s.setDeadlineLead(24);
      s.setEndOfClassReminder(true);
      s.setHaptics(false);
      s.setWeekStartsOnSunday(true);
      await PrefsStore.flush();
      final q = SettingsProvider();
      expect(await q.loadFromStorage(), isTrue);
      expect([q.themeMode, q.lectureLeadMinutes, q.deadlineLeadHours, q.endOfClassReminder, q.haptics, q.weekStartsOnSunday],
          [ThemeMode.dark, 15, 24, true, false, true]);
      expect(Haptics.enabled, isFalse); // applied on load
      Haptics.enabled = true;
    });

    test('bad stored values fall back to defaults', () async {
      SharedPreferences.setMockInitialValues({'timely_settings_v1': '{"themeMode":"neon","lectureLeadMinutes":99,"deadlineLeadHours":"x"}'});
      final s = SettingsProvider();
      await s.loadFromStorage();
      expect([s.themeMode, s.lectureLeadMinutes, s.deadlineLeadHours], [ThemeMode.system, 10, 12]);
    });
  });

  group('end-of-class reminders', () {
    test('one "Class over" reminder per class, opening attendance; off by default', () {
      final t = TimetableProvider();
      final m = t.createSubject(name: 'Maths', subjectType: SubjectType.theory);
      t.assignSubject(WeekDay.monday, 'slot1', m.id);
      final sunday = DateTime(2026, 11, 8);
      final off = planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false);
      expect(off.where((r) => r.title.startsWith('Class over')), isEmpty);
      final on = planLectureReminders(lectures: t.scheduledLectures, now: sunday, isHoliday: (_) => false, endReminders: true);
      final over = on.where((r) => r.title == 'Class over: Maths').toList();
      expect(over, hasLength(2)); // two Mondays in the window
      expect(over.every((r) => r.payload == attendancePayload), isTrue);
      final end = t.slots.firstWhere((s) => s.id == 'slot1').endTime;
      expect(over.first.at, DateTime(2026, 11, 9, end.hour, end.minute));
      expect(on.length, 4); // 2 "starts soon" + 2 "class over"
    });

    test('lead time setting changes the reminder time', () {
      final t = TimetableProvider();
      final m = t.createSubject(name: 'Maths', subjectType: SubjectType.theory);
      t.assignSubject(WeekDay.monday, 'slot1', m.id);
      final start = t.slots.firstWhere((s) => s.id == 'slot1').startTime;
      final plan = planLectureReminders(lectures: t.scheduledLectures, now: DateTime(2026, 11, 8), isHoliday: (_) => false, leadMinutes: 30);
      expect(plan.first.at, DateTime(2026, 11, 9, start.hour, start.minute).subtract(const Duration(minutes: 30)));
    });
  });

  group('deadline lead hours', () {
    test('uses the configured lead; 1 h reminder always kept', () {
      final fake = FakeScheduler();
      final p = NotesProvider(scheduler: fake, leadHours: () => 24);
      final due = DateTime(2030, 5, 5, 18);
      final n = p.addNote(dateKey: '2030-05-01', kind: NoteKind.deadline, title: 'Report', deadlineAt: due);
      final at = {for (final c in fake.scheduled) c.id: c.at};
      expect(at[deadlineNotificationId(n.id)], due.subtract(const Duration(hours: 24)));
      expect(at[deadlineSoonNotificationId(n.id)], due.subtract(const Duration(hours: 1)));
    });
  });
}
