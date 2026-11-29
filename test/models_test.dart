import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timely/models/daily_note.dart';
import 'package:timely/models/lecture.dart';
import 'package:timely/models/subject.dart';
import 'package:timely/models/timeslot.dart';
import 'package:timely/utils/cell_key.dart';
import 'package:timely/utils/date_key.dart';

void main() {
  group('TimeSlot', () {
    test('duration, formatting and 12 AM/PM edge cases', () {
      final s = TimeSlot(
          id: 'a',
          startTime: const TimeOfDay(hour: 0, minute: 5),
          endTime: const TimeOfDay(hour: 12, minute: 0));
      expect(s.duration, const Duration(hours: 11, minutes: 55));
      expect(s.formattedTime, '12:05 AM - 12:00 PM');
    });
    test('end must be after start (assert)', () {
      expect(
          () => TimeSlot(
              id: 'x',
              startTime: const TimeOfDay(hour: 10, minute: 0),
              endTime: const TimeOfDay(hour: 10, minute: 0)),
          throwsAssertionError);
    });
    test('sorts by start time and survives JSON round trip', () {
      final a = TimeSlot(id: 'a', startTime: const TimeOfDay(hour: 9, minute: 0), endTime: const TimeOfDay(hour: 10, minute: 0));
      final b = TimeSlot(id: 'b', startTime: const TimeOfDay(hour: 8, minute: 0), endTime: const TimeOfDay(hour: 9, minute: 0), isBreak: true);
      final sorted = [a, b]..sort();
      expect(sorted.first.id, 'b');
      final back = TimeSlot.fromJson(b.toJson());
      expect(back.isBreak, isTrue);
      expect(back.startTime, b.startTime);
    });
  });

  group('Subject', () {
    test('legacy {"type":"lab"} migrates to practical', () {
      final s = Subject.fromJson({'id': '1', 'name': 'Chem', 'type': 'lab'});
      expect(s.subjectType, SubjectType.practical);
      expect(s.colorIndex, 0);
    });
    test('copyWith clear flags', () {
      const s = Subject(id: '1', name: 'A', subjectType: SubjectType.theory, colorIndex: 2, section: 'B', roomOrLabNo: '204');
      final c = s.copyWith(clearSection: true, clearRoom: true);
      expect(c.section, isNull);
      expect(c.roomOrLabNo, isNull);
      expect(c.colorIndex, 2);
    });
  });

  group('Lecture', () {
    test('unknown occurrenceType falls back to lecture', () {
      final l = Lecture.fromJson({'id': '1', 'subjectId': 's', 'day': 'monday', 'slotId': 'x', 'occurrenceType': '???'});
      expect(l.occurrenceType, LectureType.lecture);
    });
    test('unknown day throws; PrefsStore.parseList then skips just that row', () {
      expect(() => Lecture.fromJson({'id': '1', 'subjectId': 's', 'day': 'funday', 'slotId': 'x'}), throwsStateError);
    });
  });

  group('DailyNote', () {
    final created = DateTime(2026, 1, 1);
    test('JSON round trip incl. deadline', () {
      final n = DailyNote(id: '1', dateKey: '2026-01-02', kind: NoteKind.deadline, title: 'Lab report', deadlineAt: DateTime(2026, 1, 3, 17), createdAt: created);
      final back = DailyNote.fromJson(n.toJson());
      expect(back.deadlineAt, n.deadlineAt);
      expect(back.kind, NoteKind.deadline);
      expect(back.isDone, isFalse);
    });
    test('fromJson tolerates missing optional fields', () {
      final n = DailyNote.fromJson({'id': '1', 'dateKey': '2026-01-02'});
      expect(n.title, '');
      expect(n.kind, NoteKind.note);
    });
    test('copyWith can clear nullable fields', () {
      final n = DailyNote(id: '1', dateKey: 'd', subjectId: 's', kind: NoteKind.deadline, title: 't', description: 'x', deadlineAt: created, createdAt: created);
      final c = n.copyWith(clearSubject: true, clearDescription: true, clearDeadline: true);
      expect([c.subjectId, c.description, c.deadlineAt], everyElement(isNull));
    });
  });

  group('keys', () {
    test('dateKey is zero-padded yyyy-MM-dd', () => expect(dateKey(DateTime(2026, 3, 5, 23, 59)), '2026-03-05'));
    test('cellKey', () => expect(cellKey(WeekDay.friday, 's1'), 'friday|s1'));
  });
}
