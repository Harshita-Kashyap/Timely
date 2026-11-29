import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/exam.dart';
import '../services/exam_storage_service.dart';
import '../services/notification_scheduler.dart';
import '../services/notification_service.dart';

const _uuid = Uuid();

class ExamProvider extends ChangeNotifier {
  ExamProvider({NotificationScheduler? scheduler, DateTime Function()? clock})
      : _scheduler = scheduler ?? const PlatformNotificationScheduler(),
        _now = clock ?? DateTime.now;

  final NotificationScheduler _scheduler;
  final DateTime Function() _now;
  List<Exam> _exams = [];
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    _exams = await ExamStorageService.load();
    isLoaded = true;
    notifyListeners();
  }

  /// Re-registers reminders (call once at start-up; cheap and idempotent).
  void rescheduleAll() {
    for (final e in _exams) {
      _schedule(e);
    }
  }

  void _commit() {
    notifyListeners();
    ExamStorageService.save(_exams);
  }

  // ---- reads --------------------------------------------------------------
  List<Exam> get all =>
      (List<Exam>.of(_exams)..sort((a, b) => a.startsAt.compareTo(b.startsAt)));

  List<Exam> get upcoming {
    final now = _now();
    return all.where((e) => !e.isOver(now)).toList();
  }

  /// Most recent first.
  List<Exam> get past {
    final now = _now();
    return all.where((e) => e.isOver(now)).toList().reversed.toList();
  }

  Exam? get nextExam {
    final u = upcoming;
    return u.isEmpty ? null : u.first;
  }

  List<Exam> examsOn(DateTime day) => all
      .where((e) =>
          e.date.year == day.year && e.date.month == day.month && e.date.day == day.day)
      .toList();

  Exam? findById(String id) {
    for (final e in _exams) {
      if (e.id == id) return e;
    }
    return null;
  }

  // ---- writes -------------------------------------------------------------
  Exam addExam({
    String? subjectId,
    required String title,
    required ExamType type,
    required DateTime date,
    int? startMinutes,
    int? endMinutes,
    String? venue,
    String? notes,
  }) {
    String? clean(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
    final exam = Exam(
      id: _uuid.v4(),
      subjectId: subjectId,
      title: title.trim().isEmpty ? type.label : title.trim(),
      type: type,
      date: DateTime(date.year, date.month, date.day),
      startMinutes: startMinutes,
      endMinutes: startMinutes == null ? null : endMinutes,
      venue: clean(venue),
      notes: clean(notes),
    );
    _exams.add(exam);
    _schedule(exam);
    _commit();
    return exam;
  }

  void updateExam(Exam updated) {
    final i = _exams.indexWhere((e) => e.id == updated.id);
    if (i == -1) return;
    _exams[i] = updated;
    _schedule(updated);
    _commit();
  }

  void deleteExam(String id) {
    _cancel(id);
    _exams.removeWhere((e) => e.id == id);
    _commit();
  }

  /// Undo for delete.
  void restore(Exam exam) {
    if (_exams.any((e) => e.id == exam.id)) return;
    _exams.add(exam);
    _schedule(exam);
    _commit();
  }

  /// A deleted subject must not delete the exam schedule: just unlink it.
  void unlinkSubject(String subjectId) {
    var changed = false;
    for (var i = 0; i < _exams.length; i++) {
      if (_exams[i].subjectId == subjectId) {
        _exams[i] = _exams[i].copyWith(clearSubject: true);
        changed = true;
      }
    }
    if (changed) _commit();
  }

  void unlinkOrphaned(Set<String> validSubjectIds) {
    var changed = false;
    for (var i = 0; i < _exams.length; i++) {
      final s = _exams[i].subjectId;
      if (s != null && !validSubjectIds.contains(s)) {
        _exams[i] = _exams[i].copyWith(clearSubject: true);
        changed = true;
      }
    }
    if (changed) _commit();
  }

  // ---- reminders ----------------------------------------------------------
  void _cancel(String id) {
    fireAndForget(() => _scheduler.cancel(examNotificationId(id, 0)));
    fireAndForget(() => _scheduler.cancel(examNotificationId(id, 1)));
  }

  /// 8 PM the evening before + 1 h before start (7 AM when no start time).
  void _schedule(Exam e) {
    _cancel(e.id);
    final when = [e.timeLabel, e.venue].whereType<String>().join(' · ');
    final eveningBefore = DateTime(e.date.year, e.date.month, e.date.day - 1, 20);
    final morning = e.startMinutes == null
        ? DateTime(e.date.year, e.date.month, e.date.day, 7)
        : e.startsAt.subtract(const Duration(hours: 1));
    fireAndForget(() => _scheduler.scheduleOneTime(
          id: examNotificationId(e.id, 0),
          title: 'Tomorrow: ${e.title}',
          body: when.isEmpty ? 'Get ready — good luck!' : when,
          at: eveningBefore,
          payload: examPayload(e.id),
          channel: NotifChannel.exam,
        ));
    fireAndForget(() => _scheduler.scheduleOneTime(
          id: examNotificationId(e.id, 1),
          title: e.startMinutes == null ? 'Today: ${e.title}' : 'Starts in 1 hour: ${e.title}',
          body: when.isEmpty ? 'All the best!' : when,
          at: morning,
          payload: examPayload(e.id),
          channel: NotifChannel.exam,
        ));
  }
}
