import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/models/roll_call.dart';
import 'package:timely/models/schedule_override.dart';
import 'package:timely/models/student.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/providers/override_provider.dart';
import 'package:timely/providers/roll_call_provider.dart';
import 'package:timely/providers/roster_provider.dart';
import 'package:timely/providers/timetable_provider.dart';
import 'package:timely/services/backup_service.dart';
import 'package:timely/utils/reminder_planner.dart';
import 'package:timely/utils/roll_call_stats.dart';
import 'package:timely/utils/schedule_lookup.dart';
import 'package:timely/utils/share_messages.dart';

RollCall call({
  String id = 'c1',
  String date = '2026-11-05',
  String? slot = 'slot1',
  String? subjectId = 's',
  String name = 'Maths',
  String? batch,
  required Map<String, bool> present, // roll -> present
}) =>
    RollCall(
      id: id,
      dateKey: date,
      slotId: slot,
      subjectId: subjectId,
      subjectName: name,
      timeLabel: '10:00 AM - 11:00 AM',
      batch: batch,
      entries: [
        for (final e in present.entries)
          RollEntry(studentId: 'id${e.key}', roll: e.key, name: 'Name${e.key}', present: e.value),
      ],
      updatedAt: DateTime(2026, 11, 5),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('compareRolls', () {
    test('numeric rolls sort numerically, alphanumeric after', () {
      final l = ['10', '2', '21CS045', '1', '21CS002']..sort(compareRolls);
      expect(l, ['1', '2', '10', '21CS002', '21CS045']);
    });
  });

  group('RosterProvider', () {
    late RosterProvider r;
    setUp(() => r = RosterProvider());

    test('add rejects duplicate roll (case-insensitive); update rejects clashes', () {
      final a = r.addStudent(roll: '21CS1', name: 'Asha', batch: ' B1 ')!;
      expect(a.batch, 'B1');
      expect(r.addStudent(roll: '21cs1', name: 'Dup'), isNull);
      final b = r.addStudent(roll: '2', name: 'Raj')!;
      expect(r.update(b.copyWith(roll: '21CS1')), isFalse);
      expect(r.update(b.copyWith(name: 'Rajesh')), isTrue);
      expect(r.byRoll('2')!.name, 'Rajesh');
    });

    test('importText understands comma, space and ; formats, updates existing, skips junk', () {
      final res = r.importText('1, Asha Verma, B1\n2 Rahul Sharma\n3;Meera;B2\n\n   \nbad\n');
      expect([res.added, res.updated, res.skipped], [3, 0, 1]);
      expect(r.batches, ['B1', 'B2']);
      final again = r.importText('2, Rahul S');
      expect([again.added, again.updated], [0, 1]);
      expect(r.byRoll('2')!.name, 'Rahul S');
      expect(r.students.map((s) => s.roll), ['1', '2', '3']);
      expect(r.inScope('B1').single.roll, '1');
    });

    test('persists, incl. class name', () async {
      r.setClassName('  CSE-A ');
      r.addStudent(roll: '1', name: 'A');
      await Future<void>.delayed(Duration.zero);
      final q = RosterProvider();
      await q.loadFromStorage();
      expect([q.className, q.students.length], ['CSE-A', 1]);
    });

    test('matchRollInput: lists, ranges, unknown tokens', () {
      for (var i = 1; i <= 40; i++) {
        r.addStudent(roll: '$i', name: 'S$i');
      }
      final unknown = <String>[];
      final ids = matchRollInput('5, 12, 31-33, 99 x', r.students, unknown: unknown);
      expect(ids.length, 5);
      expect(unknown, ['99', 'x']);
      expect(matchRollInput('33-31', r.students).length, 3); // reversed range
    });
  });

  group('RollCall + provider', () {
    test('counts and sorted lists', () {
      final c = call(present: {'10': true, '2': false, '1': false, '3': true});
      expect([c.total, c.presentCount, c.absentCount], [4, 2, 2]);
      expect(c.absentees.map((e) => e.roll), ['1', '2']);
    });

    test('JSON round trip skips unreadable entries', () {
      final j = call(present: {'1': true}).toJson();
      (j['entries'] as List).add({'garbage': 1});
      expect(RollCall.fromJson(j).entries, hasLength(1));
    });

    test('save replaces same (date, slot, batch); editing keeps one sheet', () async {
      final p = RollCallProvider();
      p.save(call(id: 'a', present: {'1': true, '2': true}));
      p.save(call(id: 'b', present: {'1': false, '2': true})); // same key, new id
      expect(p.all, hasLength(1));
      expect(p.find('2026-11-05', 'slot1', null)!.presentCount, 1);
      p.save(call(id: 'c', batch: 'B1', present: {'1': true})); // different batch = different sheet
      expect(p.all, hasLength(2));
      p.save(call(id: 'c', batch: 'B2', present: {'1': true})); // edit batch of existing sheet
      expect(p.all, hasLength(2));
      await Future<void>.delayed(Duration.zero);
      final q = RollCallProvider();
      await q.loadFromStorage();
      expect(q.all, hasLength(2));
    });

    test('delete + restore (undo)', () {
      final p = RollCallProvider();
      final c = call(present: {'1': true});
      p.save(c);
      p.delete(c.id);
      expect(p.all, isEmpty);
      p.restore(c);
      expect(p.all, hasLength(1));
    });

    test('"other" class sheets are keyed by their name', () {
      final p = RollCallProvider();
      p.save(call(id: 'x', slot: null, subjectId: null, name: 'Tutorial', present: {'1': true}));
      p.save(call(id: 'y', slot: null, subjectId: null, name: 'Seminar', present: {'1': true}));
      expect(p.all, hasLength(2));
      expect(p.find('2026-11-05', null, null, 'Tutorial')!.id, 'x');
    });
  });

  group('stats, CSV, defaulters', () {
    final c1 = call(id: '1', date: '2026-11-01', present: {'1': true, '2': false, '3': true});
    final c2 = call(id: '2', date: '2026-11-02', present: {'1': true, '2': false});
    final c3 = call(id: '3', date: '2026-11-03', subjectId: 'o', name: 'Physics', present: {'1': false, '3': true});

    test('per-student totals; a student only counts for sheets they were in', () {
      final s = computeStudentStats([c1, c2, c3]);
      final byRoll = {for (final x in s) x.roll: x};
      expect([byRoll['1']!.held, byRoll['1']!.present], [3, 2]);
      expect([byRoll['2']!.held, byRoll['2']!.present], [2, 0]);
      expect([byRoll['3']!.held, byRoll['3']!.present], [2, 2]);
    });

    test('subject filter and defaulters (lowest first)', () {
      final s = computeStudentStats([c1, c2, c3], subjectId: 's');
      expect(s.map((x) => x.roll), ['1', '2', '3']);
      final d = defaulters(s, 75);
      expect(d.map((x) => x.roll), ['2']);
      expect(defaulters(s, 100).first.roll, '2'); // 0% before 66%
    });

    test('CSV escapes quotes', () {
      final csv = statsToCsv([const StudentStat('x', '1', 'Anne "AJ" Jones', 4, 3)]);
      expect(csv.split('\n')[1], '"1","Anne ""AJ"" Jones",4,3,75.0');
    });
  });

  group('WhatsApp messages', () {
    final c = call(present: {'1': true, '2': false, '3': true, '12': false});
    test('absentees with names (default)', () {
      final m = formatRollCallMessage(c, className: 'CSE-A');
      expect(m, contains('*Attendance* — CSE-A'));
      expect(m, contains('*Maths*'));
      expect(m, contains('✅ Present: 2   ❌ Absent: 2   (Total 4)'));
      expect(m, contains('*Absent (2):*\n2 – Name2\n12 – Name12'));
      expect(m, isNot(contains('Name1\n')));
    });
    test('roll numbers only, presentees and full list', () {
      expect(formatRollCallMessage(c, style: RollMessageStyle.absenteesRolls), contains('*Absent (2):*\n2, 12'));
      expect(formatRollCallMessage(c, style: RollMessageStyle.presentees), contains('*Present (2):*'));
      final full = formatRollCallMessage(c, style: RollMessageStyle.full);
      expect(full, allOf(contains('*Present (2):*'), contains('*Absent (2):*')));
    });
    test('everyone present and batch line', () {
      final all = call(batch: 'B1', present: {'1': true, '2': true});
      final m = formatRollCallMessage(all);
      expect(m, contains('🎉 Everyone present'));
      expect(m, contains('Batch B1'));
    });
    test('defaulters message', () {
      final m = formatDefaultersMessage([const StudentStat('x', '7', 'Ravi', 6, 3)], 75, subjectName: 'Maths');
      expect(m, contains('below 75%'));
      expect(m, contains('7 – Ravi: 50% (3/6)'));
      expect(formatDefaultersMessage([], 75), contains('Nobody'));
    });
  });

  group('Overrides', () {
    late TimetableProvider t;
    late OverrideProvider o;
    late Subject maths, phys;
    const mon = '2026-11-09'; // a Monday
    final monday = DateTime(2026, 11, 9);

    setUp(() {
      t = TimetableProvider();
      o = OverrideProvider();
      maths = t.createSubject(name: 'Maths', subjectType: SubjectType.theory);
      phys = t.createSubject(name: 'Physics', subjectType: SubjectType.theory);
      t.assignSubject(WeekDay.monday, 'slot1', maths.id);
    });

    test('cancelled class disappears; other weeks unaffected', () {
      o.cancel(mon, 'slot1');
      expect(entriesForDate(t, monday, overrides: o), isEmpty);
      expect(entriesForDate(t, DateTime(2026, 11, 16), overrides: o), hasLength(1));
      expect(o.resolve(t, monday, 'slot1', mon), isNull);
    });

    test('replaced class shows the substitute', () {
      o.replace(mon, 'slot1', phys.id);
      expect(entriesForDate(t, monday, overrides: o).single.$2.name, 'Physics');
    });

    test('extra class appears in an empty slot, even on a day that is normally off', () {
      o.addExtra(mon, 'slot2', phys.id);
      expect(entriesForDate(t, monday, overrides: o).map((e) => e.$2.name), ['Maths', 'Physics']);
      const sat = '2026-11-14';
      o.addExtra(sat, 'slot1', phys.id);
      expect(entriesForDate(t, DateTime(2026, 11, 14), overrides: o).single.$2.name, 'Physics');
      expect(entriesForDate(t, DateTime(2026, 11, 21), overrides: o), isEmpty); // next Saturday: nothing
    });

    test('holiday still wins; remove/restore (undo); describeChanges', () {
      final c = o.cancel(mon, 'slot1');
      expect(entriesForDate(t, monday, isHoliday: true, overrides: o), isEmpty);
      expect(describeChanges(t, o, monday).single, startsWith('❌ Maths'));
      o.remove(mon, 'slot1');
      expect(entriesForDate(t, monday, overrides: o), hasLength(1));
      o.restore(c);
      expect(o.forCell(mon, 'slot1')!.type, OverrideType.cancelled);
    });

    test('purgeSubject drops swaps/extras of a deleted subject, keeps cancellations', () {
      o.replace(mon, 'slot1', phys.id);
      o.cancel('2026-11-10', 'slot1');
      o.purgeSubject(phys.id);
      expect(o.all.map((x) => x.type), [OverrideType.cancelled]);
    });

    test('persists', () async {
      o.cancel(mon, 'slot1');
      await Future<void>.delayed(Duration.zero);
      final q = OverrideProvider();
      await q.loadFromStorage();
      expect(q.forCell(mon, 'slot1')!.type, OverrideType.cancelled);
    });

    test('reminder plan honours cancel / replace / extra', () {
      final sunday = DateTime(2026, 11, 8);
      o.cancel(mon, 'slot1');
      o.addExtra('2026-11-14', 'slot2', phys.id); // Saturday extra
      final plan = planLectureReminders(
        lectures: t.scheduledLectures,
        now: sunday,
        isHoliday: (_) => false,
        overrides: o.all,
        subjectOf: t.getSubject,
        slotOf: (id) => t.slots.firstWhere((s) => s.id == id),
      );
      // Mon Nov 9 cancelled -> only Mon Nov 16 (Maths) + the Saturday extra (Physics)
      expect(plan.map((p) => p.title), ['Upcoming: Physics', 'Upcoming: Maths']);
      o.remove(mon, 'slot1');
      o.replace(mon, 'slot1', phys.id);
      final swapped = planLectureReminders(
        lectures: t.scheduledLectures,
        now: sunday,
        isHoliday: (_) => false,
        overrides: o.all,
        subjectOf: t.getSubject,
        slotOf: (id) => t.slots.firstWhere((s) => s.id == id),
      );
      expect(swapped.first.title, 'Upcoming: Physics');
    });
  });

  group('BackupService', () {
    test('round trip through encode/decode', () {
      final raw = BackupService.encode({'timely_a': '[1]'}, DateTime(2026, 11, 6));
      expect(BackupService.decode(raw), {'timely_a': '[1]'});
    });

    test('rejects foreign / damaged / empty files without touching anything', () {
      expect(() => BackupService.decode('not json'), throwsA(isA<BackupException>()));
      expect(() => BackupService.decode('{"app":"other","data":{}}'), throwsA(isA<BackupException>()));
      expect(() => BackupService.decode(BackupService.encode({'timely_a': '{bad'}, DateTime.now())),
          throwsA(isA<BackupException>()));
      expect(() => BackupService.decode(BackupService.encode({'other_key': '[1]'}, DateTime.now())),
          throwsA(isA<BackupException>()));
    });

    test('export skips corrupt-backup keys and unrelated keys', () async {
      SharedPreferences.setMockInitialValues({
        'timely_a_v1': '[1]',
        'timely_a_v1_corrupt_backup': 'zzz',
        'something_else': 'x',
      });
      final data = BackupService.decode(await BackupService.exportAll());
      expect(data.keys, ['timely_a_v1']);
    });

    test('import replaces everything, removes keys absent from the backup, keeps a safety copy', () async {
      SharedPreferences.setMockInitialValues({'timely_a_v1': '[1]', 'timely_b_v1': '{"x":1}', 'unrelated': 'keep'});
      final raw = BackupService.encode({'timely_a_v1': '[2]', 'timely_c_v1': '[]'}, DateTime(2026, 11, 6));
      expect(await BackupService.importAll(raw), 2);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('timely_a_v1'), '[2]');
      expect(prefs.getString('timely_c_v1'), '[]');
      expect(prefs.getString('timely_b_v1'), isNull);
      expect(prefs.getString('unrelated'), 'keep');
      final safety = BackupService.decode(prefs.getString(BackupService.preRestoreKey)!);
      expect(safety['timely_b_v1'], '{"x":1}');
    });

    test('a bad backup leaves existing data untouched', () async {
      SharedPreferences.setMockInitialValues({'timely_a_v1': '[1]'});
      await expectLater(BackupService.importAll('garbage'), throwsA(isA<BackupException>()));
      expect((await SharedPreferences.getInstance()).getString('timely_a_v1'), '[1]');
    });
  });

  group('day schedule message', () {
    test('lists classes with room, appends changes, handles holiday', () {
      final t = TimetableProvider();
      final m = t.createSubject(name: 'Maths', subjectType: SubjectType.theory, roomOrLabNo: '204');
      t.assignSubject(WeekDay.monday, 'slot1', m.id);
      final entries = entriesForDate(t, DateTime(2026, 11, 9));
      final msg = formatDayScheduleMessage(DateTime(2026, 11, 9), entries,
          changes: ['❌ Physics cancelled'], className: 'CSE-A');
      expect(msg, allOf(contains('*Schedule* — CSE-A'), contains('*Maths* (204)'), contains('*Changes:*')));
      expect(formatDayScheduleMessage(DateTime(2026, 11, 9), [], isHoliday: true, holidayLabel: 'Diwali'),
          contains('Holiday — Diwali'));
      expect(formatDayScheduleMessage(DateTime(2026, 11, 9), []), contains('No classes.'));
    });
  });
}
