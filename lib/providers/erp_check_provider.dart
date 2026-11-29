import 'package:flutter/material.dart';
import '../services/prefs_store.dart';

/// What the college portal (ERP) currently shows for one subject.
class ErpEntry {
  final int held;
  final int attended;
  const ErpEntry(this.held, this.attended);
}

enum ErpVerdict { match, erpLowerAttended, erpHigherAttended, differentHeld }

class ErpDiff {
  final ErpVerdict verdict;
  final int attendedDiff; // erp - timely
  final int heldDiff; // erp - timely
  const ErpDiff(this.verdict, this.attendedDiff, this.heldDiff);

  String get message {
    switch (verdict) {
      case ErpVerdict.match:
        return 'Matches the ERP ✓';
      case ErpVerdict.erpLowerAttended:
        return 'ERP shows ${-attendedDiff} fewer present than you recorded — check those dates with your teacher';
      case ErpVerdict.erpHigherAttended:
        return 'ERP shows $attendedDiff more present than you recorded — you may have missed marking some';
      case ErpVerdict.differentHeld:
        return heldDiff > 0
            ? 'ERP counts $heldDiff more classes than you marked'
            : 'ERP counts ${-heldDiff} fewer classes than you marked';
    }
  }
}

/// Compares Timely's numbers with the ERP's. Timely is a helper beside the
/// college system, so the point is to spot mismatches early.
ErpDiff compareWithErp(({int held, int attended}) mine, ErpEntry erp) {
  final held = mine.held;
  final attended = mine.attended;
  final dA = erp.attended - attended;
  final dH = erp.held - held;
  if (dA == 0 && dH == 0) return const ErpDiff(ErpVerdict.match, 0, 0);
  // Same number of classes but different presents: a marking mismatch.
  if (dH == 0) {
    return ErpDiff(dA < 0 ? ErpVerdict.erpLowerAttended : ErpVerdict.erpHigherAttended, dA, dH);
  }
  // Different number of classes held. If absences are the same, it's just a
  // class-count difference; otherwise report the difference in presents.
  final absentTimely = held - attended;
  final absentErp = erp.held - erp.attended;
  if (absentTimely == absentErp) return ErpDiff(ErpVerdict.differentHeld, dA, dH);
  return ErpDiff(dA < 0 ? ErpVerdict.erpLowerAttended : ErpVerdict.erpHigherAttended, dA, dH);
}

class ErpCheckProvider extends ChangeNotifier {
  static const _key = 'timely_erp_v1';
  final Map<String, ErpEntry> _entries = {};
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    _entries.clear();
    final raw = await PrefsStore.readJson(_key);
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is Map && v['held'] is int && v['attended'] is int) {
          _entries[e.key.toString()] = ErpEntry(v['held'] as int, v['attended'] as int);
        }
      }
    }
    isLoaded = true;
    notifyListeners();
  }

  ErpEntry? forSubject(String id) => _entries[id];

  void set(String subjectId, int held, int attended) {
    if (held < 0 || attended < 0 || attended > held) return;
    _entries[subjectId] = ErpEntry(held, attended);
    _commit();
  }

  void clear(String subjectId) {
    if (_entries.remove(subjectId) != null) _commit();
  }

  void purgeOrphaned(Set<String> valid) {
    final before = _entries.length;
    _entries.removeWhere((k, _) => !valid.contains(k));
    if (_entries.length != before) _commit();
  }

  void _commit() {
    notifyListeners();
    PrefsStore.writeJson(_key, {
      for (final e in _entries.entries) e.key: {'held': e.value.held, 'attended': e.value.attended},
    });
  }
}
