import 'package:flutter/material.dart';
import '../models/roll_call.dart';
import '../services/prefs_store.dart';

/// Saved class attendance sheets (CR tools). Stored on the phone.
class RollCallProvider extends ChangeNotifier {
  static const _key = 'timely_rollcalls_v1';
  final Map<String, RollCall> _byKey = {};
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    final list = PrefsStore.parseList(await PrefsStore.readJson(_key), RollCall.fromJson);
    _byKey
      ..clear()
      ..addEntries(list.map((c) => MapEntry(c.key, c)));
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    PrefsStore.writeJson(_key, _byKey.values.map((c) => c.toJson()).toList());
  }

  /// Newest date first, then newest edit first.
  List<RollCall> get all => _byKey.values.toList()
    ..sort((a, b) {
      final d = b.dateKey.compareTo(a.dateKey);
      return d != 0 ? d : b.updatedAt.compareTo(a.updatedAt);
    });

  RollCall? find(String dateKey, String? slotId, String? batch, [String? title]) =>
      _byKey[RollCall.keyOf(dateKey, slotId, batch, title)];

  List<RollCall> forDate(String dateKey) => all.where((c) => c.dateKey == dateKey).toList();

  /// Saves (replacing a sheet for the same date + lecture + batch).
  void save(RollCall c) {
    _byKey.removeWhere((_, v) => v.id == c.id); // key may have changed while editing
    _byKey[c.key] = c;
    _commit();
  }

  void delete(String id) {
    _byKey.removeWhere((_, v) => v.id == id);
    _commit();
  }

  void restore(RollCall c) {
    _byKey[c.key] = c;
    _commit();
  }
}
