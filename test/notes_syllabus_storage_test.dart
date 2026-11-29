import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/daily_note.dart';
import 'package:timely/providers/notes_provider.dart';
import 'package:timely/providers/syllabus_provider.dart';
import 'package:timely/services/attendance_storage_service.dart';
import 'package:timely/services/notification_service.dart';
import 'package:timely/services/prefs_store.dart';
import 'package:timely/services/storage_service.dart';
import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('NotesProvider', () {
    late FakeScheduler fake;
    late NotesProvider p;
    setUp(() {
      fake = FakeScheduler();
      p = NotesProvider(scheduler: fake);
    });

    test('plain note drops deadline, trims, sorts by creation', () async {
      final a = p.addNote(dateKey: '2026-01-01', kind: NoteKind.note, title: ' First ', deadlineAt: DateTime(2030));
      await Future<void>.delayed(const Duration(milliseconds: 2));
      p.addNote(dateKey: '2026-01-01', kind: NoteKind.note, title: 'Second', description: '  ');
      expect(a.title, 'First');
      expect(a.deadlineAt, isNull);
      expect(p.notesForDate('2026-01-01').map((n) => n.title), ['First', 'Second']);
      expect(p.notesForDate('2026-01-01').last.description, isNull);
      expect(p.upcomingDeadlines(), isEmpty);
      expect(fake.scheduled, isEmpty);
    });

    test('deadline schedules 12 h and 1 h reminders with stable ids', () {
      final due = DateTime(2030, 5, 5, 18);
      final n = p.addNote(dateKey: '2030-05-01', kind: NoteKind.deadline, title: 'Report', deadlineAt: due);
      expect(fake.scheduled.map((c) => c.id), [deadlineNotificationId(n.id), deadlineSoonNotificationId(n.id)]);
      expect(fake.scheduled.map((c) => c.at), [due.subtract(const Duration(hours: 12)), due.subtract(const Duration(hours: 1))]);
      expect(p.upcomingDeadlines().single.id, n.id);
    });

    test('done and delete both cancel BOTH reminders', () {
      final due = DateTime(2030, 5, 5, 18);
      final n = p.addNote(dateKey: '2030-05-01', kind: NoteKind.deadline, title: 'Report', deadlineAt: due);
      p.toggleDone(n.id);
      expect(fake.cancelled, containsAll([deadlineNotificationId(n.id), deadlineSoonNotificationId(n.id)]));
      fake.cancelled.clear();
      p.deleteNote(n.id);
      expect(fake.cancelled, containsAll([deadlineNotificationId(n.id), deadlineSoonNotificationId(n.id)]));
      expect(p.findById(n.id), isNull);
    });
  });

  group('SyllabusProvider', () {
    test('progress, toggle, purge', () {
      final p = SyllabusProvider();
      p.addTopic('s', 'Limits');
      p.addTopic('s', 'Derivatives', notes: ' ch2 ');
      p.addTopic('o', 'Other');
      final id = p.topicsForSubject('s').first.id;
      p.toggleDone(id);
      expect(p.progressForSubject('s'), (1, 2));
      expect(p.overallProgress, (1, 3));
      expect(p.pendingTopics, hasLength(2));
      expect(p.topicsForSubject('s').last.notes, 'ch2');
      p.purgeOrphaned({'o'});
      expect(p.overallProgress, (0, 1));
    });
  });

  group('Persistence safety', () {
    test('corrupt blob -> null AND raw copy kept as backup (no silent wipe)', () async {
      SharedPreferences.setMockInitialValues({'timely_state_v2': '{not json'});
      expect(await StorageService.load(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PrefsStore.backupKey('timely_state_v2')), '{not json');
    });

    test('valid JSON of the wrong shape is also backed up', () async {
      SharedPreferences.setMockInitialValues({'timely_state_v2': '[1,2,3]'});
      expect(await StorageService.load(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('timely_state_v2_corrupt_backup'), '[1,2,3]');
    });

    test('one bad row is skipped, the rest of the timetable survives', () async {
      SharedPreferences.setMockInitialValues({
        'timely_state_v2': jsonEncode({
          'role': 'teacher',
          'days': ['monday', 'funday', 'monday'],
          'slots': [
            {'id': 'a', 'startHour': 9, 'startMinute': 0, 'endHour': 10, 'endMinute': 0},
            {'garbage': true},
          ],
          'subjects': [{'id': 's', 'name': 'Maths', 'subjectType': 'theory', 'colorIndex': 0}],
          'lectures': [
            {'id': '1', 'subjectId': 's', 'day': 'funday', 'slotId': 'a'},
            {'id': '2', 'subjectId': 's', 'day': 'monday', 'slotId': 'a'},
          ],
          'isSetupComplete': true,
        })
      });
      final s = (await StorageService.load())!;
      expect(s.days.map((d) => d.name), ['monday']);
      expect(s.subjects, hasLength(1));
      expect(s.lectures.map((l) => l.id), ['2']);
      expect(s.slots.length, lessThanOrEqualTo(1));
      expect(s.isSetupComplete, isTrue);
    });

    test('legacy attendance list format still loads, defaults applied', () async {
      SharedPreferences.setMockInitialValues({
        'timely_attendance_v1': jsonEncode([{'dateKey': '2026-01-01', 'subjectId': 's', 'status': 'absent'}])
      });
      final r = await AttendanceStorageService.load();
      expect(r.records.single.status.name, 'absent');
      expect([r.reminderHour, r.reminderMinute, r.targetPercent], [20, 0, 75]);
    });
  });

  group('notification ids', () {
    test('deadline ids deterministic, disjoint ranges', () {
      const id = '3f2b9c1e-aaaa-bbbb-cccc-1234567890ab';
      expect(deadlineNotificationId(id), deadlineNotificationId(id));
      expect(deadlineNotificationId(id), inInclusiveRange(2000000, 2899999));
      expect(deadlineSoonNotificationId(id), inInclusiveRange(3000000, 3899999));
      expect(examNotificationId(id, 0), inInclusiveRange(4000000, 4899999));
      expect(examNotificationId(id, 1), inInclusiveRange(5000000, 5899999));
    });
    test('FNV-1a known value (guards against accidental change => ghost notifications)', () {
      expect(stableHash('abc'), 0x1A47E90B);
    });
    test('id range helpers', () {
      expect(isLectureReminderId(100000), isTrue);
      expect(isLectureReminderId(999999), isFalse); // attendance reminder is not ours to cancel
      expect(isLegacyLectureReminderId(7), isTrue);
      expect(isLegacyLectureReminderId(100000), isFalse);
    });
    test('payload helpers round-trip', () {
      expect(deadlineNoteIdFromPayload(deadlinePayload('n1')), 'n1');
      expect(examIdFromPayload(examPayload('e1')), 'e1');
      expect(isExamPayload(attendancePayload), isFalse);
    });
  });
}
