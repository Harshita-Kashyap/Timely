import 'package:flutter/material.dart';
import '../models/holiday.dart';
import '../services/holiday_storage_service.dart';
import '../utils/date_key.dart';

class HolidayProvider extends ChangeNotifier {
  List<Holiday> _holidays = [];
  bool isLoaded = false;

  Future<void> loadFromStorage() async {
    _holidays = await HolidayStorageService.load();
    isLoaded = true;
    notifyListeners();
  }

  void _commit() {
    notifyListeners();
    HolidayStorageService.save(_holidays);
  }

  bool isHoliday(String key) => _holidays.any((h) => h.dateKey == key);

  Holiday? holidayFor(String key) {
    for (final h in _holidays) {
      if (h.dateKey == key) return h;
    }
    return null;
  }

  List<Holiday> get all => List.unmodifiable(_holidays);

  /// Inclusive, order-insensitive list of date keys (capped at 366 days).
  static List<String> keysBetween(DateTime start, DateTime end) {
    var from = DateTime(start.year, start.month, start.day);
    var to = DateTime(end.year, end.month, end.day);
    if (from.isAfter(to)) {
      final tmp = from;
      from = to;
      to = tmp;
    }
    final keys = <String>[];
    var current = from;
    while (!current.isAfter(to) && keys.length < 366) {
      keys.add(dateKey(current));
      current = DateTime(current.year, current.month, current.day + 1);
    }
    return keys;
  }

  static String? _clean(String? label) {
    final t = label?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Returns the key that was marked.
  String markDay(DateTime date, {String? label}) {
    final key = dateKey(date);
    _holidays.removeWhere((h) => h.dateKey == key);
    _holidays.add(Holiday(dateKey: key, label: _clean(label)));
    _commit();
    return key;
  }

  /// Returns the keys that were marked.
  List<String> markRange(DateTime start, DateTime end, {String? label}) {
    final keys = keysBetween(start, end);
    final clean = _clean(label);
    _holidays.removeWhere((h) => keys.contains(h.dateKey));
    for (final k in keys) {
      _holidays.add(Holiday(dateKey: k, label: clean));
    }
    _commit();
    return keys;
  }

  void unmark(DateTime date) {
    _holidays.removeWhere((h) => h.dateKey == dateKey(date));
    _commit();
  }
}
