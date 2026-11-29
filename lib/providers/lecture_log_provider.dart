import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/lecture_log.dart';
import '../services/lecture_log_storage_service.dart';

const _uuid = Uuid();

/// Per-lecture notes for teachers ("attendance uploaded to ERP", "saved in
/// Excel", "sent to X", "event"...). One log per (date, slot).
class LectureLogProvider extends ChangeNotifier {
  final Map<String, LectureLog> _byCell = {};
  bool isLoaded = false;

  static String _k(String dateKey, String slotId) => '$dateKey|$slotId';

  Future<void> loadFromStorage() async {
    final logs = await LectureLogStorageService.load();
    _byCell.clear();
    for (final l in logs) {
      if (!l.isEmpty) _byCell[_k(l.dateKey, l.slotId)] = l;
    }
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    LectureLogStorageService.save(_byCell.values.toList());
  }

  LectureLog? logFor(String dateKey, String slotId) => _byCell[_k(dateKey, slotId)];

  bool hasLog(String dateKey, String slotId) => _byCell.containsKey(_k(dateKey, slotId));

  bool hasTag(String dateKey, String slotId, LogTag tag) =>
      _byCell[_k(dateKey, slotId)]?.tags.contains(tag) ?? false;

  /// Adds [tag] to a lecture's log, keeping any other tags and text.
  void addTag(String dateKey, String slotId, String subjectId, LogTag tag) {
    final old = _byCell[_k(dateKey, slotId)];
    upsert(
      dateKey: dateKey,
      slotId: slotId,
      subjectId: subjectId,
      tags: {...?old?.tags, tag},
      text: old?.text ?? '',
    );
  }

  List<LectureLog> logsForSubject(String subjectId) =>
      _byCell.values.where((l) => l.subjectId == subjectId).toList()
        ..sort((a, b) => b.dateKey.compareTo(a.dateKey));

  /// Saves, or removes the log when both tags and text are empty.
  void upsert({
    required String dateKey,
    required String slotId,
    required String subjectId,
    required Set<LogTag> tags,
    required String text,
  }) {
    final key = _k(dateKey, slotId);
    final log = LectureLog(
      id: _byCell[key]?.id ?? _uuid.v4(),
      dateKey: dateKey,
      slotId: slotId,
      subjectId: subjectId,
      tags: Set<LogTag>.of(tags),
      text: text.trim(),
      updatedAt: DateTime.now(),
    );
    if (log.isEmpty) {
      if (_byCell.remove(key) != null) _commit();
      return;
    }
    _byCell[key] = log;
    _commit();
  }

  void remove(String dateKey, String slotId) {
    if (_byCell.remove(_k(dateKey, slotId)) != null) _commit();
  }

  void purgeSubject(String subjectId) {
    final before = _byCell.length;
    _byCell.removeWhere((_, l) => l.subjectId == subjectId);
    if (_byCell.length != before) _commit();
  }

  void purgeOrphaned(Set<String> validSubjectIds) {
    final before = _byCell.length;
    _byCell.removeWhere((_, l) => !validSubjectIds.contains(l.subjectId));
    if (_byCell.length != before) _commit();
  }
}
