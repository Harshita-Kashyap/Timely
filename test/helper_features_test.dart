import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/attendance_record.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/models/lecture_log.dart';
import 'package:timely/models/roll_call.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/providers/attendance_provider.dart';
import 'package:timely/providers/erp_check_provider.dart';
import 'package:timely/providers/lecture_log_provider.dart';
import 'package:timely/providers/override_provider.dart';
import 'package:timely/providers/timetable_provider.dart';
import 'package:timely/utils/bunk_planner.dart';
import 'package:timely/utils/erp_pending.dart';

RollCall sheet(String id, String date, String? slot) => RollCall(
      id: id,
      dateKey: date,
      slotId: slot,
      subjectId: 's',
      subjectName: 'Maths',
      entries: const [RollEntry(studentId: 'a', roll: '1', name: 'A', present: false)],
      updatedAt: DateTime(2026, 11, 1),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Bunk planner', () {
    late TimetableProvider t;
    late AttendanceProvider a;
    late OverrideProvider o;
    late Subject maths;
    final sunday = DateTime(2026, 11, 8, 12);
    setUp(() {
      t = TimetableProvider();
      a = AttendanceProvider();
      o = OverrideProvider();
      maths = t.createSubject(name: 'Maths', subjectType: SubjectType.theory);
      t.assignSubject(WeekDay.monday, 'slot1', maths.id);
    });

    List<UpcomingClass> up({bool Function(String)? hol}) => upcomingClasses(
        timetable: t, attendance: a, isHoliday: hol ?? (_) => false, overrides: o, now: sunday, days: 14);

    test('lists upcoming classes; skips marked, holiday and cancelled ones', () {
      expect(up().map((c) => c.id), ['2026-11-09|slot1', '2026-11-16|slot1']);
      a.setStatus('2026-11-09', 'slot1', maths.id, AttendanceStatus.present);
      expect(up(), hasLength(1));
      expect(up(hol: (k) => k == '2026-11-16'), isEmpty);
      o.cancel('2026-11-16', 'slot1');
      expect(up(), isEmpty);
    });

    test('projection: skip one of three upcoming classes', () {
      final classes = [
        UpcomingClass(DateTime(2026, 11, 9), t.slots.first, maths),
        UpcomingClass(DateTime(2026, 11, 16), t.slots.first, maths),
        UpcomingClass(DateTime(2026, 11, 23), t.slots.first, maths),
      ];
      final p = projectBunks(
        classes: classes,
        skipIds: {classes.first.id},
        countsFor: (_) => (held: 4, attended: 3),
      ).single;
      expect([p.skipped, p.attending], [1, 2]);
      expect(p.current, 75);
      expect(p.projected, closeTo(5 / 7 * 100, 1e-9));
      expect(percentOf(0, 0), isNull);
    });
  });

  group('ERP check', () {
    test('compare against the ERP numbers', () {
      const mine = (held: 10, attended: 8);
      expect(compareWithErp(mine, const ErpEntry(10, 8)).verdict, ErpVerdict.match);
      final low = compareWithErp(mine, const ErpEntry(10, 7));
      expect(low.verdict, ErpVerdict.erpLowerAttended);
      expect(low.message, contains('1 fewer present'));
      expect(compareWithErp(mine, const ErpEntry(10, 9)).verdict, ErpVerdict.erpHigherAttended);
      final moreHeld = compareWithErp(mine, const ErpEntry(12, 10)); // 2 extra classes, same absences
      expect(moreHeld.verdict, ErpVerdict.differentHeld);
      expect(moreHeld.message, contains('2 more classes'));
      // 12 held / 9 attended -> 3 absences in ERP vs 2 here, 1 more present in ERP
      expect(compareWithErp(mine, const ErpEntry(12, 9)).verdict, ErpVerdict.erpHigherAttended);
    });

    test('provider rejects impossible numbers, persists, clears', () async {
      final p = ErpCheckProvider();
      p.set('s', 10, 12); // attended > held
      expect(p.forSubject('s'), isNull);
      p.set('s', 10, 7);
      await Future<void>.delayed(Duration.zero);
      final q = ErpCheckProvider();
      await q.loadFromStorage();
      expect(q.forSubject('s')!.attended, 7);
      q.clear('s');
      expect(q.forSubject('s'), isNull);
    });
  });

  group('ERP pending (sheets not yet uploaded)', () {
    test('only recent sheets with a real slot and no "uploaded" tag', () {
      final logs = LectureLogProvider();
      final now = DateTime(2026, 11, 10);
      final calls = [
        sheet('pending', '2026-11-05', 'slot1'),
        sheet('old', '2026-09-01', 'slot1'),
        sheet('manual', '2026-11-05', null),
        sheet('done', '2026-11-06', 'slot2'),
      ];
      logs.upsert(dateKey: '2026-11-06', slotId: 'slot2', subjectId: 's', tags: {LogTag.erpUploaded}, text: '');
      final r = erpPending(calls: calls, hasTag: logs.hasTag, now: now);
      expect(r.map((c) => c.id), ['pending']);
    });

    test('addTag keeps other tags and text', () {
      final logs = LectureLogProvider();
      logs.upsert(dateKey: 'd', slotId: 's', subjectId: 'x', tags: {LogTag.event}, text: 'Guest talk');
      logs.addTag('d', 's', 'x', LogTag.erpUploaded);
      final l = logs.logFor('d', 's')!;
      expect(l.tags, {LogTag.event, LogTag.erpUploaded});
      expect(l.text, 'Guest talk');
      logs.addTag('new', 's', 'x', LogTag.erpUploaded); // no log yet
      expect(logs.hasTag('new', 's', LogTag.erpUploaded), isTrue);
    });
  });
}
