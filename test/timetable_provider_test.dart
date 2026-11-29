import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/providers/holiday_provider.dart';
import 'package:timely/providers/timetable_provider.dart';
import 'package:timely/utils/schedule_lookup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TimetableProvider t;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    t = TimetableProvider();
  });

  Subject mk(String n, [SubjectType ty = SubjectType.theory]) => t.createSubject(name: n, subjectType: ty);

  test('createSubject trims, blanks optional fields, gives distinct colors', () {
    final a = t.createSubject(name: '  Maths ', subjectType: SubjectType.theory, section: '  ', roomOrLabNo: ' 204 ');
    final b = mk('Physics');
    expect(a.name, 'Maths');
    expect(a.section, isNull);
    expect(a.roomOrLabNo, '204');
    expect(a.colorIndex, isNot(b.colorIndex));
  });

  test('assignSubject replaces the cell (one subject per cell)', () {
    final a = mk('A'), b = mk('B');
    t.assignSubject(WeekDay.monday, 'slot1', a.id);
    t.assignSubject(WeekDay.monday, 'slot1', b.id);
    expect(t.lectures.where((l) => l.day == WeekDay.monday && l.slotId == 'slot1'), hasLength(1));
    expect(t.getSubjectAt(WeekDay.monday, 'slot1')!.id, b.id);
  });

  test('occurrence type is forced by subject type, free for "both"', () {
    final th = mk('T'), pr = mk('P', SubjectType.practical), bo = mk('B', SubjectType.both);
    t.assignSubject(WeekDay.monday, 'slot1', th.id, occurrenceType: LectureType.lab);
    t.assignSubject(WeekDay.monday, 'slot2', pr.id, occurrenceType: LectureType.lecture);
    t.assignSubject(WeekDay.monday, 'slot3', bo.id, occurrenceType: LectureType.lab);
    expect(t.getOccurrenceTypeAt(WeekDay.monday, 'slot1'), LectureType.lecture);
    expect(t.getOccurrenceTypeAt(WeekDay.monday, 'slot2'), LectureType.lab);
    expect(t.getOccurrenceTypeAt(WeekDay.monday, 'slot3'), LectureType.lab);
  });

  test('changing subject type converts existing lectures', () {
    final s = mk('X', SubjectType.both);
    t.assignSubject(WeekDay.monday, 'slot1', s.id, occurrenceType: LectureType.lecture);
    t.updateSubject(s.id, name: 'X', subjectType: SubjectType.practical);
    expect(t.getOccurrenceTypeAt(WeekDay.monday, 'slot1'), LectureType.lab);
  });

  test('deleteSubject / removeSlot / removeDay cascade to lectures', () {
    final s = mk('A');
    t.assignSubject(WeekDay.monday, 'slot1', s.id);
    t.assignSubject(WeekDay.tuesday, 'slot2', s.id);
    t.assignSubject(WeekDay.friday, 'slot3', s.id);
    t.removeSlot('slot1');
    t.removeDay(WeekDay.tuesday);
    expect(t.lectures, hasLength(1));
    t.deleteSubject(s.id);
    expect(t.lectures, isEmpty);
  });

  test('setSubjectCells replaces all cells for that subject only', () {
    final a = mk('A'), b = mk('B');
    t.assignSubject(WeekDay.monday, 'slot1', a.id);
    t.assignSubject(WeekDay.monday, 'slot2', b.id);
    t.setSubjectCells(a.id, {'tuesday|slot1': LectureType.lecture, 'friday|slot4': LectureType.lecture});
    expect(t.lectures.where((l) => l.subjectId == a.id), hasLength(2));
    expect(t.getSubjectAt(WeekDay.monday, 'slot2')!.id, b.id);
  });

  test('scheduledLectures skips breaks and dangling subjects', () {
    final a = mk('A');
    t.addSlot(const TimeOfDay(hour: 15, minute: 0), const TimeOfDay(hour: 15, minute: 30), isBreak: true);
    final brk = t.slots.firstWhere((s) => s.isBreak);
    t.assignSubject(WeekDay.monday, brk.id, a.id);
    t.assignSubject(WeekDay.monday, 'slot1', a.id);
    expect(t.scheduledLectures.map((e) => e.slot.id), ['slot1']);
  });

  test('addSlot keeps slots sorted', () {
    t.addSlot(const TimeOfDay(hour: 8, minute: 0), const TimeOfDay(hour: 9, minute: 0));
    expect(t.slots.first.startTime.hour, 8);
  });

  group('generateFromWizard', () {
    void gen({int n = 4, int start = 10, int dur = 60, bool brk = true}) => t.generateFromWizard(
        selectedRole: UserRole.teacher, selectedDays: [WeekDay.monday], lecturesPerDay: n, hasBreak: brk, breakAfter: 2,
        startTime: TimeOfDay(hour: start, minute: 0), lectureDuration: dur, breakDuration: 15, setupComplete: true);

    test('4 lectures + 1 break after 2nd, back-to-back', () {
      gen();
      expect(t.slots.map((s) => s.isBreak), [false, false, true, false, false]);
      expect(t.slots[3].startTime, const TimeOfDay(hour: 12, minute: 15));
      expect(t.role, UserRole.teacher);
    });
    test('stops instead of wrapping past midnight', () {
      gen(n: 3, start: 22, brk: false);
      expect(t.slots, hasLength(1)); // 22-23 ok, 23-00 dropped
    });
    test('re-running setup clears lectures (old slot ids must not be reused silently)', () {
      final s = mk('A');
      t.assignSubject(WeekDay.monday, 'slot1', s.id);
      gen();
      expect(t.lectures, isEmpty);
      expect(t.subjects, hasLength(1)); // subjects are kept
    });
  });

  group('entriesForDate', () {
    test('returns lectures for a weekday, empty on holiday/off-day, skips breaks', () {
      final a = mk('A');
      t.assignSubject(WeekDay.monday, 'slot1', a.id);
      final mon = DateTime(2026, 11, 2), sat = DateTime(2026, 11, 7);
      expect(entriesForDate(t, mon), hasLength(1));
      expect(entriesForDate(t, mon, isHoliday: true), isEmpty);
      expect(entriesForDate(t, sat), isEmpty); // Saturday not in days
    });
  });

  test('state survives save -> load', () async {
    final a = mk('Persist');
    t.assignSubject(WeekDay.monday, 'slot1', a.id);
    t.toggleTheme();
    await Future<void>.delayed(Duration.zero);
    final u = TimetableProvider();
    await u.loadFromStorage();
    expect(u.subjects.single.name, 'Persist');
    expect(u.lectures, hasLength(1));
    expect(u.isDarkMode, isTrue);
  });

  test('load drops lectures that point at missing slots/subjects and duplicate cells', () async {
    SharedPreferences.setMockInitialValues({});
    final a = mk('A');
    t.assignSubject(WeekDay.monday, 'slot1', a.id);
    t.lectures.add(Lecture(id: 'dup', subjectId: a.id, day: WeekDay.monday, slotId: 'slot1', occurrenceType: LectureType.lecture));
    t.lectures.add(Lecture(id: 'ghost', subjectId: 'nope', day: WeekDay.tuesday, slotId: 'slot1', occurrenceType: LectureType.lecture));
    t.lectures.add(Lecture(id: 'noslot', subjectId: a.id, day: WeekDay.tuesday, slotId: 'zzz', occurrenceType: LectureType.lecture));
    t.toggleTheme(); // forces a save of the dirty state
    await Future<void>.delayed(Duration.zero);
    final u = TimetableProvider();
    await u.loadFromStorage();
    expect(u.lectures, hasLength(1));
  });

  test('slotOverlaps', () {
    const nine = TimeOfDay(hour: 7, minute: 0), ten = TimeOfDay(hour: 8, minute: 0); // before the default 10:15 slots
    t.addSlot(nine, ten);
    final id = t.slots.firstWhere((s) => s.startTime == nine).id;
    expect(t.slotOverlaps(const TimeOfDay(hour: 7, minute: 30), const TimeOfDay(hour: 8, minute: 30)), isTrue);
    expect(t.slotOverlaps(ten, const TimeOfDay(hour: 9, minute: 0)), isFalse); // back-to-back is fine
    expect(t.slotOverlaps(const TimeOfDay(hour: 7, minute: 15), const TimeOfDay(hour: 7, minute: 45), excludeId: id), isFalse);
  });

  group('HolidayProvider', () {
    late HolidayProvider h;
    setUp(() => h = HolidayProvider());
    test('markDay stores trimmed label / null for blank, replaces existing', () {
      h.markDay(DateTime(2026, 1, 1), label: '  Diwali ');
      h.markDay(DateTime(2026, 1, 1), label: '   ');
      expect(h.all, hasLength(1));
      expect(h.holidayFor('2026-01-01')!.label, isNull);
    });
    test('markRange is inclusive and order-insensitive', () {
      h.markRange(DateTime(2026, 1, 5), DateTime(2026, 1, 3));
      expect(h.all, hasLength(3));
    });
    test('markDay / markRange return the keys; keysBetween is order-insensitive', () {
      expect(h.markDay(DateTime(2026, 1, 1)), '2026-01-01');
      expect(h.markRange(DateTime(2026, 1, 3), DateTime(2026, 1, 1)), ['2026-01-01', '2026-01-02', '2026-01-03']);
    });
    test('markRange is capped at 366 days', () {
      h.markRange(DateTime(2026, 1, 1), DateTime(2030, 1, 1));
      expect(h.all.length, 366);
    });
    test('unmark', () {
      h.markDay(DateTime(2026, 1, 1));
      h.unmark(DateTime(2026, 1, 1));
      expect(h.isHoliday('2026-01-01'), isFalse);
    });
  });
}
