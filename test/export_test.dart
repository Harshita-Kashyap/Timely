import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/roll_call.dart';
import 'package:timely/providers/roster_provider.dart';
import 'package:timely/services/export_service.dart';
import 'package:timely/utils/attendance_export.dart';

RollCall sheet({
  required String id,
  required String date,
  required int lectureNo,
  required Map<String, bool> present,
  String subject = 'Maths',
  String? batch,
}) =>
    RollCall(
      id: id,
      dateKey: date,
      slotId: 'slot$lectureNo',
      subjectId: 's',
      subjectName: subject,
      timeLabel: '10:00 AM - 11:00 AM',
      batch: batch,
      lectureNo: lectureNo,
      className: 'CSE',
      section: 'A',
      year: '2nd',
      entries: [for (final e in present.entries) RollEntry(studentId: 'id${e.key}', roll: e.key, name: 'Name${e.key}', present: e.value)],
      updatedAt: DateTime(2026, 11, 6),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final c1 = sheet(id: '1', date: '2026-11-05', lectureNo: 2, present: {'1': true, '2': false, '10': true});
  final c2 = sheet(id: '2', date: '2026-11-06', lectureNo: 1, present: {'1': false, '2': true, '10': true});

  group('list layout', () {
    test('entire table: chosen details + one row per student per class', () {
      final t = buildExportTable([c1, c2], const ExportOptions());
      expect(t.first, ['Date', 'Class no.', 'Subject', 'Batch', 'Section', 'Year', 'Roll', 'Name', 'Status']);
      expect(t[1], ['05-11-2026', '2', 'Maths', 'All', 'A', '2nd', '1', 'Name1', 'Present']);
      expect(t, hasLength(7)); // header + 3 + 3
      // rolls are sorted numerically (1, 2, 10): the second row is roll 2, who was absent
      expect(t[2][8], 'Absent');
      expect(t[2][6], '2');
    });

    test('only absent: no status column, only the absentees', () {
      final t = buildExportTable([c1, c2], const ExportOptions(content: ExportContent.onlyAbsent));
      expect(t.first.last, 'Name');
      expect(t.skip(1).map((r) => '${r[0]} ${r[6]}'), ['05-11-2026 2', '06-11-2026 1']);
    });

    test('only present with a reduced set of details', () {
      final t = buildExportTable([c1], const ExportOptions(content: ExportContent.onlyPresent, fields: {ExportField.date, ExportField.batch}));
      expect(t.first, ['Date', 'Batch', 'Roll', 'Name']);
      expect(t.skip(1).map((r) => r[2]), ['1', '10']);
    });

    test('a batch sheet shows its batch', () {
      final b = sheet(id: '3', date: '2026-11-05', lectureNo: 3, batch: 'B1', present: {'1': true});
      expect(buildExportTable([b], const ExportOptions())[1][3], 'B1');
    });
  });

  group('register grid', () {
    test('students x classes with totals and class-wide details above', () {
      final t = buildExportTable([c1, c2], const ExportOptions(layout: ExportLayout.grid));
      expect(t[0], ['Section', 'A']);
      expect(t[1], ['Year', '2nd']);
      expect(t[2], isEmpty);
      expect(t[3], ['Roll', 'Name', '05-11-2026 · L2 · Maths · All', '06-11-2026 · L1 · Maths · All', 'Present', 'Held', '%']);
      expect(t[4], ['1', 'Name1', 'P', 'A', '1', '2', '50.0']);
      expect(t[6], ['10', 'Name10', 'P', 'P', '2', '2', '100.0']);
    });

    test('a student who was not part of a sheet (other batch) gets a blank, not an A', () {
      final b1 = sheet(id: '4', date: '2026-11-05', lectureNo: 2, batch: 'B1', present: {'1': true});
      final b2 = sheet(id: '5', date: '2026-11-06', lectureNo: 2, batch: 'B2', present: {'2': false});
      final t = buildExportTable([b1, b2], const ExportOptions(layout: ExportLayout.grid, fields: {ExportField.date}));
      final header = t.indexWhere((r) => r.isNotEmpty && r.first == 'Roll');
      expect(t[header + 1], ['1', 'Name1', 'P', '', '1', '1', '100.0']);
      expect(t[header + 2], ['2', 'Name2', '', 'A', '0', '1', '0.0']);
    });

    test('grid is ignored for present-only / absent-only exports', () {
      const o = ExportOptions(layout: ExportLayout.grid, content: ExportContent.onlyAbsent);
      expect(o.isGrid, isFalse);
      expect(buildExportTable([c1], o).first.contains('Roll'), isTrue);
    });
  });

  group('CSV / text / xlsx', () {
    test('CSV: BOM, CRLF, quotes and commas escaped', () {
      final csv = tableToCsv([['a', 'b,c'], ['say "hi"', 'x']]);
      expect(csv, '\uFEFFa,"b,c"\r\n"say ""hi""",x\r\n');
    });

    test('text is grouped per class with the details line', () {
      final txt = callsToText([c1], const ExportOptions(format: ExportFormat.txt));
      expect(txt, contains('Maths — 05-11-2026'));
      expect(txt, contains('Class no. 2 · Batch All · Section A · Year 2nd'));
      expect(txt, contains('Present (2):\n1 Name1\n10 Name10'));
      expect(txt, contains('Absent (1):\n2 Name2'));
    });

    test('text: only absent leaves out the present list; empty list shows a dash', () {
      final txt = callsToText([c1], const ExportOptions(content: ExportContent.onlyAbsent, format: ExportFormat.txt));
      expect(txt, isNot(contains('Present')));
      final all = sheet(id: '9', date: '2026-11-07', lectureNo: 1, present: {'1': true});
      expect(callsToText([all], const ExportOptions(content: ExportContent.onlyAbsent)), contains('Absent (0):\n-'));
    });

    test('text grid is an aligned table', () {
      final txt = callsToText([c1, c2], const ExportOptions(layout: ExportLayout.grid, format: ExportFormat.txt));
      expect(txt.split('\n').any((l) => l.startsWith('Roll') && l.contains('Name') && l.contains('Held')), isTrue);
    });

    test('xlsx is a real zip file', () {
      final bytes = buildXlsx(buildExportTable([c1, c2], const ExportOptions()));
      expect(bytes.length, greaterThan(100));
      expect(bytes.sublist(0, 2), [0x50, 0x4B]); // "PK"
    });

    test('preview truncates long output', () {
      final p = previewText([c1, c2], const ExportOptions(), maxLines: 3);
      expect(p, contains('more lines'));
    });
  });

  group('filters and file names', () {
    final other = sheet(id: '7', date: '2026-10-01', lectureNo: 1, subject: 'Physics', batch: 'B1', present: {'1': true});
    test('subject, batch, date range; sorted by date then period', () {
      final all = [c2, other, c1];
      expect(filterCalls(all).map((c) => c.id), ['7', '1', '2']);
      expect(filterCalls(all, subjectName: 'Physics').map((c) => c.id), ['7']);
      expect(filterCalls(all, batch: 'B1').map((c) => c.id), ['7']);
      expect(filterCalls(all, from: DateTime(2026, 11, 6), to: DateTime(2026, 11, 30)).map((c) => c.id), ['2']);
      final sameDay = sheet(id: '8', date: '2026-11-05', lectureNo: 1, present: {'1': true});
      expect(filterCalls([c1, sameDay]).map((c) => c.id), ['8', '1']);
    });

    test('file names', () {
      expect(
          exportFileName(const ExportOptions(content: ExportContent.onlyAbsent, format: ExportFormat.csv),
              subject: 'Data Structures', from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 30)),
          'absent_Data_Structures_20261101_20261130.csv');
      expect(exportFileName(const ExportOptions(format: ExportFormat.xlsx)), 'attendance.xlsx');
    });
  });

  group('snapshots', () {
    test('RollCall keeps lecture no., class, section and year through JSON', () {
      final back = RollCall.fromJson(c1.toJson());
      expect([back.lectureNo, back.className, back.section, back.year], [2, 'CSE', 'A', '2nd']);
      final legacy = c1.toJson()..remove('lectureNo')..remove('section');
      expect(RollCall.fromJson(legacy).lectureNo, isNull);
    });

    test('roster stores section and year', () async {
      final r = RosterProvider();
      r.setClassInfo(name: ' CSE ', section: ' A ', year: '2nd year');
      await Future<void>.delayed(Duration.zero);
      final q = RosterProvider();
      await q.loadFromStorage();
      expect([q.className, q.section, q.year], ['CSE', 'A', '2nd year']);
    });
  });
}
