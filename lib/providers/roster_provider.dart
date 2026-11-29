import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/student.dart';
import '../services/prefs_store.dart';

const _uuid = Uuid();

class RosterImportResult {
  final int added;
  final int updated;
  final int skipped;
  const RosterImportResult(this.added, this.updated, this.skipped);
}

/// Class roster for CR tools: students (roll, name, optional lab batch).
class RosterProvider extends ChangeNotifier {
  static const _key = 'timely_roster_v1';
  List<Student> _students = [];
  String className = '';
  String section = '';
  String year = '';
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    final raw = await PrefsStore.readJson(_key);
    if (raw is Map) {
      className = raw['className'] as String? ?? '';
      section = raw['section'] as String? ?? '';
      year = raw['year'] as String? ?? '';
      _students = PrefsStore.parseList(raw['students'], Student.fromJson);
    } else if (raw != null) {
      await PrefsStore.backupRaw(_key);
    }
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    PrefsStore.writeJson(_key, {
      'className': className,
      'section': section,
      'year': year,
      'students': _students.map((s) => s.toJson()).toList(),
    });
  }

  List<Student> get students =>
      (List<Student>.of(_students)..sort((a, b) => compareRolls(a.roll, b.roll)));

  List<String> get batches {
    final set = <String>{for (final s in _students) if (s.batch != null && s.batch!.isNotEmpty) s.batch!};
    return set.toList()..sort();
  }

  /// Students of [batch], or everyone when null.
  List<Student> inScope(String? batch) =>
      students.where((s) => batch == null || s.batch == batch).toList();

  Student? byRoll(String roll) {
    for (final s in _students) {
      if (s.roll.toLowerCase() == roll.trim().toLowerCase()) return s;
    }
    return null;
  }

  void setClassName(String name) {
    className = name.trim();
    _commit();
  }

  void setClassInfo({required String name, required String section, required String year}) {
    className = name.trim();
    this.section = section.trim();
    this.year = year.trim();
    _commit();
  }

  static String? _cleanBatch(String? b) {
    final t = b?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Returns null if the roll number already exists (use [update] instead).
  Student? addStudent({required String roll, required String name, String? batch}) {
    final r = roll.trim();
    if (r.isEmpty || byRoll(r) != null) return null;
    final s = Student(id: _uuid.v4(), roll: r, name: name.trim(), batch: _cleanBatch(batch));
    _students.add(s);
    _commit();
    return s;
  }

  /// False if the new roll number collides with a different student.
  bool update(Student updated) {
    final clash = byRoll(updated.roll);
    if (clash != null && clash.id != updated.id) return false;
    final i = _students.indexWhere((s) => s.id == updated.id);
    if (i == -1) return false;
    _students[i] = updated.copyWith(
        roll: updated.roll.trim(), name: updated.name.trim(), batch: _cleanBatch(updated.batch),
        clearBatch: _cleanBatch(updated.batch) == null);
    _commit();
    return true;
  }

  void delete(String id) {
    _students.removeWhere((s) => s.id == id);
    _commit();
  }

  void restore(Student s) {
    if (_students.any((x) => x.id == s.id) || byRoll(s.roll) != null) return;
    _students.add(s);
    _commit();
  }

  void clearAll() {
    _students = [];
    _commit();
  }

  /// Bulk import from pasted text. One student per line:
  ///   `12, Rahul Sharma`  `12, Rahul Sharma, B1`  `12 Rahul Sharma`  (tab/;/, separated also fine)
  /// Existing roll numbers are updated; blank lines are ignored.
  RosterImportResult importText(String text) {
    var added = 0, updated = 0, skipped = 0;
    var first = true;
    for (final rawLine in text.replaceAll('\uFEFF', '').split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      String roll, name;
      String? batch;
      final parts = line.split(RegExp(r'[,;\t]')).map((p) => p.trim()).toList();
      // A header row from Excel/CSV ("Roll No, Name, Batch") is not a student.
      final isFirst = first;
      first = false;
      if (isFirst && parts.length >= 2 && RegExp(r'^(student\s*)?name$', caseSensitive: false).hasMatch(parts[1])) {
        continue;
      }
      if (parts.length >= 2) {
        roll = parts[0];
        name = parts[1];
        batch = parts.length > 2 ? parts[2] : null;
      } else {
        final m = RegExp(r'^(\S+)\s+(.+)$').firstMatch(line);
        if (m == null) {
          skipped++;
          continue;
        }
        roll = m.group(1)!;
        name = m.group(2)!;
      }
      if (roll.isEmpty || name.isEmpty) {
        skipped++;
        continue;
      }
      final existing = byRoll(roll);
      if (existing == null) {
        _students.add(Student(id: _uuid.v4(), roll: roll, name: name, batch: _cleanBatch(batch)));
        added++;
      } else {
        final i = _students.indexWhere((s) => s.id == existing.id);
        _students[i] = existing.copyWith(
          name: name,
          batch: _cleanBatch(batch),
          clearBatch: batch == null ? false : _cleanBatch(batch) == null,
        );
        updated++;
      }
    }
    if (added + updated > 0) _commit();
    return RosterImportResult(added, updated, skipped);
  }
}

/// Parses "5, 12, 31-33" against the given students. Ranges work for numeric
/// rolls; other tokens match a roll exactly (case-insensitive).
/// [unknown] receives tokens that matched nobody.
Set<String> matchRollInput(String input, List<Student> scope, {List<String>? unknown}) {
  final ids = <String>{};
  for (final tokenRaw in input.split(RegExp(r'[,\s;]+'))) {
    final token = tokenRaw.trim();
    if (token.isEmpty) continue;
    final range = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(token);
    if (range != null) {
      var a = int.parse(range.group(1)!), b = int.parse(range.group(2)!);
      if (a > b) {
        final t = a;
        a = b;
        b = t;
      }
      var any = false;
      for (final s in scope) {
        final n = int.tryParse(s.roll);
        if (n != null && n >= a && n <= b) {
          ids.add(s.id);
          any = true;
        }
      }
      if (!any) unknown?.add(token);
      continue;
    }
    final hit = scope.where((s) => s.roll.toLowerCase() == token.toLowerCase());
    if (hit.isEmpty) {
      unknown?.add(token);
    } else {
      ids.add(hit.first.id);
    }
  }
  return ids;
}
