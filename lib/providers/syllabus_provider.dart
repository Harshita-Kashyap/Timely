import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/syllabus_topic.dart';
import '../services/syllabus_storage_service.dart';

const _uuid = Uuid();

/// Kept separate from TimetableProvider for the same reason
/// Attendance/Notes are — the syllabus grows continuously through a term
/// and nothing about the grid/subject code needs to know it exists.
class SyllabusProvider extends ChangeNotifier {
  List<SyllabusTopic> _topics = [];
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    _topics = await SyllabusStorageService.load();
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    SyllabusStorageService.save(_topics);
  }

  /// -----------------------------
  /// READ
  /// -----------------------------

  List<SyllabusTopic> topicsForSubject(String subjectId) {
    final result = _topics.where((t) => t.subjectId == subjectId).toList();
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return result;
  }

  /// Every not-yet-covered topic across every subject — the "pending
  /// topics dashboard" the roadmap asks for.
  List<SyllabusTopic> get pendingTopics =>
      _topics.where((t) => !t.isDone).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  /// (done, total) for a subject — used for a per-subject progress bar.
  (int, int) progressForSubject(String subjectId) {
    final all = topicsForSubject(subjectId);
    return (all.where((t) => t.isDone).length, all.length);
  }

  /// (done, total) across every subject — used for an overall summary.
  (int, int) get overallProgress =>
      (_topics.where((t) => t.isDone).length, _topics.length);

  /// -----------------------------
  /// WRITE
  /// -----------------------------

  void addTopic(String subjectId, String title, {String? notes}) {
    _topics.add(
      SyllabusTopic(
        id: _uuid.v4(),
        subjectId: subjectId,
        title: title.trim(),
        notes: (notes?.trim().isEmpty ?? true) ? null : notes!.trim(),
        createdAt: DateTime.now(),
      ),
    );
    _commit();
  }

  void updateTopic(
    String id, {
    String? title,
    String? notes,
    bool clearNotes = false,
  }) {
    final index = _topics.indexWhere((t) => t.id == id);
    if (index == -1) return;
    _topics[index] = _topics[index].copyWith(
      title: title?.trim(),
      notes: notes?.trim(),
      clearNotes: clearNotes,
    );
    _commit();
  }

  void toggleDone(String id) {
    final index = _topics.indexWhere((t) => t.id == id);
    if (index == -1) return;
    _topics[index] = _topics[index].copyWith(isDone: !_topics[index].isDone);
    _commit();
  }

  void deleteTopic(String id) {
    _topics.removeWhere((t) => t.id == id);
    _commit();
  }

  /// Called when a subject is deleted from TimetableProvider — same
  /// discipline as Attendance/Notes purgeSubject.
  void purgeSubject(String subjectId) {
    final before = _topics.length;
    _topics.removeWhere((t) => t.subjectId == subjectId);
    if (_topics.length != before) _commit();
  }

  /// Safety net mirroring AttendanceProvider.purgeOrphaned.
  void purgeOrphaned(Set<String> validSubjectIds) {
    final before = _topics.length;
    _topics.removeWhere((t) => !validSubjectIds.contains(t.subjectId));
    if (_topics.length != before) _commit();
  }
}
