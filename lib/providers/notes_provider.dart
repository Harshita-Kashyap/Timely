import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/daily_note.dart';
import '../services/notes_storage_service.dart';
import '../services/notification_scheduler.dart';
import '../services/notification_service.dart';

const _uuid = Uuid();

/// Kept separate from the other providers for the same reason attendance
/// is: notes grow continuously over a semester and nothing about the
/// timetable/subject code needs to know they exist.
///
/// Owns scheduling/cancelling each deadline's 12-hours-before reminder
/// directly in its CRUD methods (unlike lecture reminders, which react to
/// a whole recurring schedule via NotificationController, a deadline
/// reminder only ever depends on the one note that owns it, so there's no
/// need for a separate always-on controller here).
class NotesProvider extends ChangeNotifier {
  NotesProvider({NotificationScheduler? scheduler, int Function()? leadHours})
      : _scheduler = scheduler ?? const PlatformNotificationScheduler(),
        _leadHours = leadHours ?? (() => 12);
  final NotificationScheduler _scheduler;
  final int Function() _leadHours;
  List<DailyNote> _notes = [];
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    _notes = await NotesStorageService.load();
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    NotesStorageService.save(_notes);
  }

  /// -----------------------------
  /// READ
  /// -----------------------------

  List<DailyNote> notesForDate(String dateKey) {
    final result = _notes.where((n) => n.dateKey == dateKey).toList();
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return result;
  }

  List<DailyNote> notesForSubject(String subjectId) =>
      _notes.where((n) => n.subjectId == subjectId).toList();

  /// Every not-yet-done deadline with a due date still ahead, soonest
  /// first. Used for a compact "Upcoming deadlines" surface on Home.
  List<DailyNote> upcomingDeadlines({int? limit}) {
    final now = DateTime.now();
    final result = _notes.where((n) {
      return n.kind == NoteKind.deadline &&
          !n.isDone &&
          n.deadlineAt != null &&
          n.deadlineAt!.isAfter(now);
    }).toList();
    result.sort((a, b) => a.deadlineAt!.compareTo(b.deadlineAt!));
    if (limit != null && result.length > limit) {
      return result.sublist(0, limit);
    }
    return result;
  }

  /// Whether a given date has anything worth a badge/marker — used by
  /// Calendar to show a notes indicator.
  bool hasNotes(String dateKey) => _notes.any((n) => n.dateKey == dateKey);

  /// -----------------------------
  /// WRITE
  /// -----------------------------

  DailyNote addNote({
    required String dateKey,
    String? subjectId,
    required NoteKind kind,
    required String title,
    String? description,
    DateTime? deadlineAt,
  }) {
    final note = DailyNote(
      id: _uuid.v4(),
      dateKey: dateKey,
      subjectId: subjectId,
      kind: kind,
      title: title.trim(),
      description: (description?.trim().isEmpty ?? true) ? null : description!.trim(),
      deadlineAt: kind == NoteKind.deadline ? deadlineAt : null,
      createdAt: DateTime.now(),
    );
    _notes.add(note);
    _scheduleReminderIfNeeded(note);
    _commit();
    return note;
  }

  void updateNote(
    String id, {
    String? dateKey,
    String? subjectId,
    NoteKind? kind,
    String? title,
    String? description,
    DateTime? deadlineAt,
    bool clearSubject = false,
    bool clearDescription = false,
    bool clearDeadline = false,
  }) {
    final index = _notes.indexWhere((n) => n.id == id);
    if (index == -1) return;

    final updated = _notes[index].copyWith(
      dateKey: dateKey,
      subjectId: subjectId,
      kind: kind,
      title: title?.trim(),
      description: description?.trim(),
      deadlineAt: deadlineAt,
      clearSubject: clearSubject,
      clearDescription: clearDescription || (description != null && description.trim().isEmpty),
      // A note changed away from `deadline`, or its deadline explicitly
      // cleared, needs its old deadline wiped so no stale reminder gets
      // rescheduled below.
      clearDeadline: clearDeadline || kind == NoteKind.note,
    );

    _notes[index] = updated;

    // Always cancel first: if the deadline moved, changed subject/kind, or
    // got cleared, the old scheduled notification must not survive.
    _cancelReminders(id);
    _scheduleReminderIfNeeded(updated);

    _commit();
  }

  void toggleDone(String id) {
    final index = _notes.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final updated = _notes[index].copyWith(isDone: !_notes[index].isDone);
    _notes[index] = updated;

    // A completed deadline doesn't need its reminder firing anymore.
    if (updated.isDone) {
      _cancelReminders(id);
    } else {
      _scheduleReminderIfNeeded(updated);
    }

    _commit();
  }

  void deleteNote(String id) {
    _cancelReminders(id);
    _notes.removeWhere((n) => n.id == id);
    _commit();
  }

  /// Called when a subject is deleted from TimetableProvider — same
  /// discipline as AttendanceProvider.purgeSubject, applied from the start
  /// this time rather than bolted on after finding orphaned data (see
  /// roadmap item #8).
  void purgeSubject(String subjectId) {
    final orphaned = _notes.where((n) => n.subjectId == subjectId).toList();
    if (orphaned.isEmpty) return;
    for (final n in orphaned) {
      _cancelReminders(n.id);
    }
    _notes.removeWhere((n) => n.subjectId == subjectId);
    _commit();
  }

  /// Safety net mirroring AttendanceProvider.purgeOrphaned: removes notes
  /// linked to a subject that no longer exists. General notes
  /// (`subjectId == null`) are never touched — they were never tied to a
  /// subject in the first place.
  void purgeOrphaned(Set<String> validSubjectIds) {
    final orphaned = _notes.where(
      (n) => n.subjectId != null && !validSubjectIds.contains(n.subjectId),
    ).toList();
    if (orphaned.isEmpty) return;
    for (final n in orphaned) {
      _cancelReminders(n.id);
    }
    _notes.removeWhere((n) => orphaned.contains(n));
    _commit();
  }

  /// Finds a note by id — used to resolve a tapped deadline-reminder
  /// notification's payload back to "which date should we open".
  DailyNote? findById(String id) {
    for (final n in _notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  void _cancelReminders(String id) {
    fireAndForget(() => _scheduler.cancel(deadlineNotificationId(id)));
    fireAndForget(() => _scheduler.cancel(deadlineSoonNotificationId(id)));
  }

  /// Two reminders: 12 h and 1 h before the deadline (past ones are skipped
  /// by the platform scheduler, so a deadline due in 5 h still gets the 1 h one).
  void _scheduleReminderIfNeeded(DailyNote note) {
    if (note.kind != NoteKind.deadline || note.isDone || note.deadlineAt == null) {
      return;
    }
    final due = note.deadlineAt!;
    final lead = _leadHours();
    fireAndForget(() => _scheduler.scheduleOneTime(
          id: deadlineNotificationId(note.id),
          title: 'Due in $lead hours: ${note.title}',
          body: 'Submission deadline is approaching.',
          at: due.subtract(Duration(hours: lead)),
          payload: deadlinePayload(note.id),
        ));
    fireAndForget(() => _scheduler.scheduleOneTime(
          id: deadlineSoonNotificationId(note.id),
          title: 'Due in 1 hour: ${note.title}',
          body: 'Last call to finish and submit.',
          at: due.subtract(const Duration(hours: 1)),
          payload: deadlinePayload(note.id),
        ));
  }
}
