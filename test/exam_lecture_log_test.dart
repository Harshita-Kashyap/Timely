import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timely/models/exam.dart';
import 'package:timely/models/lecture_log.dart';
import 'package:timely/providers/exam_provider.dart';
import 'package:timely/providers/lecture_log_provider.dart';
import 'package:timely/services/notification_service.dart';
import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Exam model', () {
    test('formatMinutes', () {
      expect(formatMinutes(0), '12:00 AM');
      expect(formatMinutes(725), '12:05 PM');
      expect(formatMinutes(13 * 60 + 30), '1:30 PM');
    });
    test('countdownLabel', () {
      expect([countdownLabel(0), countdownLabel(1), countdownLabel(5), countdownLabel(-1), countdownLabel(-4)],
          ['Today', 'Tomorrow', 'in 5 days', 'Yesterday', '4 days ago']);
    });
    test('daysUntil ignores time of day; isOver uses end time', () {
      final e = Exam(id: '1', title: 't', type: ExamType.midterm, date: DateTime(2026, 11, 10), startMinutes: 600, endMinutes: 720);
      expect(e.daysUntil(DateTime(2026, 11, 9, 23, 59)), 1);
      expect(e.daysUntil(DateTime(2026, 11, 10, 0, 1)), 0);
      expect(e.isOver(DateTime(2026, 11, 10, 11, 59)), isFalse);
      expect(e.isOver(DateTime(2026, 11, 10, 12, 1)), isTrue);
      expect(e.timeLabel, '10:00 AM - 12:00 PM');
    });
    test('no times -> stays upcoming for the whole day', () {
      final e = Exam(id: '1', title: 't', type: ExamType.other, date: DateTime(2026, 11, 10));
      expect(e.isOver(DateTime(2026, 11, 10, 23, 0)), isFalse);
      expect(e.isOver(DateTime(2026, 11, 11, 0, 1)), isTrue);
    });
    test('JSON round trip; unknown type -> other', () {
      final e = Exam(id: '1', subjectId: 's', title: 'Mid', type: ExamType.external, date: DateTime(2026, 3, 4), startMinutes: 540, venue: 'Hall 2', notes: 'Unit 1-3');
      final back = Exam.fromJson(e.toJson());
      expect([back.type, back.date, back.startMinutes, back.venue, back.notes], [ExamType.external, DateTime(2026, 3, 4), 540, 'Hall 2', 'Unit 1-3']);
      expect(Exam.fromJson({...e.toJson(), 'type': 'zzz'}).type, ExamType.other);
    });
  });

  group('ExamProvider', () {
    late FakeScheduler fake;
    late ExamProvider p;
    final now = DateTime(2026, 11, 5, 12);
    setUp(() {
      fake = FakeScheduler();
      p = ExamProvider(scheduler: fake, clock: () => now);
    });

    test('add: sorted, upcoming/past split, next exam', () {
      p.addExam(title: 'Later', type: ExamType.finalExam, date: DateTime(2026, 12, 1));
      p.addExam(title: 'Soon', type: ExamType.internal, date: DateTime(2026, 11, 8));
      p.addExam(title: 'Old', type: ExamType.midterm, date: DateTime(2026, 10, 1));
      expect(p.upcoming.map((e) => e.title), ['Soon', 'Later']);
      expect(p.past.map((e) => e.title), ['Old']);
      expect(p.nextExam!.title, 'Soon');
      expect(p.examsOn(DateTime(2026, 11, 8)), hasLength(1));
    });

    test('blank title falls back to type label; end time dropped without start', () {
      final e = p.addExam(title: '  ', type: ExamType.external, date: DateTime(2026, 11, 20), endMinutes: 600);
      expect(e.title, 'External');
      expect(e.endMinutes, isNull);
    });

    test('schedules evening-before 8 PM and 1 h before start', () {
      final e = p.addExam(title: 'Maths', type: ExamType.midterm, date: DateTime(2026, 11, 20), startMinutes: 600);
      final at = {for (final c in fake.scheduled) c.id: c.at};
      expect(at[examNotificationId(e.id, 0)], DateTime(2026, 11, 19, 20));
      expect(at[examNotificationId(e.id, 1)], DateTime(2026, 11, 20, 9));
      expect(fake.scheduled.every((c) => c.payload == examPayload(e.id)), isTrue);
    });

    test('no start time -> morning reminder at 7 AM', () {
      final e = p.addExam(title: 'Viva', type: ExamType.other, date: DateTime(2026, 11, 20));
      final morning = fake.scheduled.firstWhere((c) => c.id == examNotificationId(e.id, 1));
      expect(morning.at, DateTime(2026, 11, 20, 7));
    });

    test('delete cancels both reminders; restore brings exam + reminders back', () {
      final e = p.addExam(title: 'X', type: ExamType.midterm, date: DateTime(2026, 11, 20), startMinutes: 600);
      fake.cancelled.clear();
      p.deleteExam(e.id);
      expect(fake.cancelled, containsAll([examNotificationId(e.id, 0), examNotificationId(e.id, 1)]));
      expect(p.all, isEmpty);
      fake.scheduled.clear();
      p.restore(e);
      expect(p.all, hasLength(1));
      expect(fake.scheduled, hasLength(2));
    });

    test('updateExam reschedules at the new date', () {
      final e = p.addExam(title: 'X', type: ExamType.midterm, date: DateTime(2026, 11, 20), startMinutes: 600);
      fake.scheduled.clear();
      p.updateExam(e.copyWith(date: DateTime(2026, 11, 25)));
      expect(fake.scheduled.map((c) => c.at), contains(DateTime(2026, 11, 24, 20)));
    });

    test('deleting a subject keeps the exam but unlinks it', () {
      p.addExam(title: 'X', subjectId: 's1', type: ExamType.midterm, date: DateTime(2026, 11, 20));
      p.unlinkSubject('s1');
      expect(p.all.single.subjectId, isNull);
      p.addExam(title: 'Y', subjectId: 'ghost', type: ExamType.midterm, date: DateTime(2026, 11, 21));
      p.unlinkOrphaned({'real'});
      expect(p.all.every((e) => e.subjectId == null), isTrue);
    });

    test('persists', () async {
      p.addExam(title: 'Keep me', type: ExamType.finalExam, date: DateTime(2026, 12, 1), venue: 'Hall');
      await Future<void>.delayed(Duration.zero);
      final q = ExamProvider(scheduler: FakeScheduler(), clock: () => now);
      await q.loadFromStorage();
      expect(q.all.single.title, 'Keep me');
      expect(q.all.single.venue, 'Hall');
    });
  });

  group('LectureLogProvider (teacher per-lecture notes)', () {
    late LectureLogProvider p;
    setUp(() => p = LectureLogProvider());

    test('upsert, read back, one log per (date, slot)', () {
      p.upsert(dateKey: '2026-11-05', slotId: 'slot1', subjectId: 's', tags: {LogTag.erpUploaded, LogTag.savedExcel}, text: '  uploaded  ');
      p.upsert(dateKey: '2026-11-05', slotId: 'slot1', subjectId: 's', tags: {LogTag.event}, text: 'Guest talk');
      final l = p.logFor('2026-11-05', 'slot1')!;
      expect(l.tags, {LogTag.event});
      expect(l.text, 'Guest talk');
      expect(p.logFor('2026-11-05', 'slot2'), isNull);
    });

    test('saving an empty log deletes it', () {
      p.upsert(dateKey: 'd', slotId: 's', subjectId: 'x', tags: {LogTag.other}, text: '');
      expect(p.hasLog('d', 's'), isTrue);
      p.upsert(dateKey: 'd', slotId: 's', subjectId: 'x', tags: {}, text: '   ');
      expect(p.hasLog('d', 's'), isFalse);
    });

    test('logsForSubject newest first; purge', () {
      p.upsert(dateKey: '2026-01-01', slotId: 'a', subjectId: 's', tags: {}, text: 'old');
      p.upsert(dateKey: '2026-02-01', slotId: 'a', subjectId: 's', tags: {}, text: 'new');
      p.upsert(dateKey: '2026-02-01', slotId: 'b', subjectId: 'other', tags: {}, text: 'o');
      expect(p.logsForSubject('s').map((l) => l.text), ['new', 'old']);
      p.purgeSubject('s');
      expect(p.logsForSubject('s'), isEmpty);
      p.purgeOrphaned({'nobody'});
      expect(p.hasLog('2026-02-01', 'b'), isFalse);
    });

    test('persists and ignores unknown tags', () async {
      p.upsert(dateKey: 'd', slotId: 's', subjectId: 'x', tags: {LogTag.sentToSomeone}, text: 'sent to HOD');
      await Future<void>.delayed(Duration.zero);
      final q = LectureLogProvider();
      await q.loadFromStorage();
      expect(q.logFor('d', 's')!.tags, {LogTag.sentToSomeone});
      final j = q.logFor('d', 's')!.toJson();
      j['tags'] = ['sentToSomeone', 'futureTag'];
      expect(LectureLog.fromJson(j).tags, {LogTag.sentToSomeone});
    });
  });
}
