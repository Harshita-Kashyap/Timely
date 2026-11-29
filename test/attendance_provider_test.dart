import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/attendance_record.dart';
import 'package:timely/providers/attendance_provider.dart';

String day(int i) {
  final d = DateTime(2026, 1, 1 + i);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AttendanceProvider p;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    p = AttendanceProvider();
  });

  /// One lecture per day (slot1) per record.
  void mark(String subj, int present, int absent, {int notHeld = 0, String slot = 'slot1'}) {
    var i = 0;
    for (var n = 0; n < present; n++) { p.setStatus(day(i++), slot, subj, AttendanceStatus.present); }
    for (var n = 0; n < absent; n++) { p.setStatus(day(i++), slot, subj, AttendanceStatus.absent); }
    for (var n = 0; n < notHeld; n++) { p.setStatus(day(i++), slot, subj, AttendanceStatus.notHeld); }
  }

  test('setStatus replaces the same (date, slot) instead of duplicating', () {
    p.setStatus('2026-01-01', 'slot1', 'm', AttendanceStatus.present);
    p.setStatus('2026-01-01', 'slot1', 'm', AttendanceStatus.absent);
    expect(p.recordsForDate('2026-01-01'), hasLength(1));
    expect(p.statusFor('2026-01-01', 'slot1'), AttendanceStatus.absent);
  });

  test('two lectures of one subject on one day count as TWO classes', () {
    p.setStatus('2026-01-01', 'slot1', 'm', AttendanceStatus.present);
    p.setStatus('2026-01-01', 'slot2', 'm', AttendanceStatus.absent);
    expect(p.countsFor('m'), (held: 2, attended: 1));
    expect(p.percentFor('m'), 50);
  });

  test('clearStatus / clearDates / replaceDate (undo)', () {
    p.setStatusForMany('2026-01-01', [('slot1', 'a'), ('slot2', 'b')], AttendanceStatus.present);
    final before = p.recordsForDate('2026-01-01');
    p.clearStatus('2026-01-01', 'slot1');
    expect(p.statusFor('2026-01-01', 'slot1'), isNull);
    expect(p.statusFor('2026-01-01', 'slot2'), AttendanceStatus.present);
    p.setStatusForMany('2026-01-01', [('slot1', 'a'), ('slot2', 'b')], AttendanceStatus.absent);
    p.replaceDate('2026-01-01', before); // undo
    expect(p.statusFor('2026-01-01', 'slot2'), AttendanceStatus.present);
    p.clearDates(['2026-01-01']);
    expect(p.recordsForDate('2026-01-01'), isEmpty);
  });

  test('notHeld is excluded from the held count', () {
    mark('m', 3, 1, notHeld: 5);
    expect(p.countsFor('m'), (held: 4, attended: 3));
    expect(p.percentFor('m'), 75);
  });

  test('percent is null with no data', () => expect(p.percentFor('x'), isNull));

  test('overall % is weighted by classes held, not an average of percentages', () {
    mark('a', 1, 0); // 1/1 = 100%
    mark('b', 1, 3, slot: 'slot2'); // 1/4 = 25% (different slot: one lecture can't be two subjects)
    expect(p.overallPercent(['a', 'b']), 40); // 2/5, not 62.5
    expect(p.overallPercent([]), isNull);
  });

  group('classesCanSkip / classesNeeded', () {
    test('8/8 @75 -> can skip 2', () { mark('m', 8, 0); expect(p.classesCanSkip('m'), 2); });
    test('exactly 75% -> skip 0, need 0', () { mark('m', 3, 1); expect(p.classesCanSkip('m'), 0); expect(p.classesNeeded('m'), 0); });
    test('2/4 -> need 4 straight (6/8)', () { mark('m', 2, 2); expect(p.classesNeeded('m'), 4); });
    test('no data -> 0/0', () { expect(p.classesCanSkip('m'), 0); expect(p.classesNeeded('m'), 0); });
    test('target 100 never loops', () { mark('m', 1, 1); expect(p.classesNeeded('m', target: 100), 0); });
    test('custom target via setTarget changes the advice', () {
      mark('m', 2, 2);
      p.setTarget(50);
      expect(p.classesNeeded('m'), 0);
      expect(p.classesCanSkip('m'), 0); // 2*100/50 - 4
    });
  });

  test('purgeSubject / purgeOrphaned', () {
    p.setStatusForMany('2026-01-01', [('s1', 'a'), ('s2', 'b'), ('s3', 'c')], AttendanceStatus.present);
    p.purgeSubject('a');
    p.purgeOrphaned({'b'});
    expect(p.recordsForDate('2026-01-01').map((r) => r.subjectId), ['b']);
  });

  test('reminder time and target persist', () async {
    p.setReminderTime(7, 45);
    p.setTarget(80);
    await Future<void>.delayed(Duration.zero);
    final q = AttendanceProvider();
    await q.loadFromStorage();
    expect([q.reminderHour, q.reminderMinute, q.targetPercent], [7, 45, 80]);
  });

  group('legacy (per-day) records', () {
    Map<String, Object> legacyPrefs() => {
          'timely_attendance_v1': jsonEncode({
            'records': [
              {'dateKey': '2026-01-05', 'subjectId': 'lab', 'status': 'present'},
              {'dateKey': '2026-01-06', 'subjectId': 'gone', 'status': 'absent'},
              {'dateKey': '2026-01-07', 'subjectId': 'x', 'status': 'BOGUS'}, // skipped, not "present"
            ],
          })
        };

    test('expands to one record per slot the subject occupied', () async {
      SharedPreferences.setMockInitialValues(legacyPrefs());
      final q = AttendanceProvider();
      await q.loadFromStorage();
      final changed = q.migrateLegacy((d, s) => s == 'lab' ? ['slot1', 'slot2'] : []);
      expect(changed, isTrue);
      expect(q.countsFor('lab'), (held: 2, attended: 2));
      // Subject no longer in the grid: history is still counted once.
      expect(q.countsFor('gone'), (held: 1, attended: 0));
      expect(q.countsFor('x'), (held: 0, attended: 0));
      expect(q.migrateLegacy((d, s) => []), isFalse); // idempotent
    });
  });
}
