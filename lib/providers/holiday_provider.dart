import 'package:flutter/material.dart';

import '../models/holiday.dart';
import '../services/holiday_storage_service.dart';
import '../utils/date_key.dart';

/// Kept separate from TimetableProvider/AttendanceProvider for the same
/// reason as the rest of this app's data: holidays are date-specific facts
/// ("Oct 20 is off"), not part of the recurring weekly template, so they
/// don't belong on the grid — only on date-aware screens (Calendar,
/// Attendance).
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

  /// -----------------------------
  /// READ
  /// -----------------------------

  bool isHoliday(String key) => _holidays.any((h) => h.dateKey == key);

  Holiday? holidayFor(String key) {
    for (final h in _holidays) {
      if (h.dateKey == key) return h;
    }
    return null;
  }

  List<Holiday> get all => List.unmodifiable(_holidays);

  /// -----------------------------
  /// WRITE
  /// -----------------------------

  void markDay(DateTime date, {String? label}) {
    final key = dateKey(date);
    _holidays.removeWhere((h) => h.dateKey == key);
    _holidays.add(Holiday(dateKey: key, label: label?.trim().isEmpty ?? true ? null : label!.trim()));
    _commit();
  }

  /// Inclusive of both [start] and [end]; order doesn't matter, this
  /// normalizes it. Capped at 366 days as a sanity guard against an
  /// accidental multi-year range picker selection.
  void markRange(DateTime start, DateTime end, {String? label}) {
    var from = DateTime(start.year, start.month, start.day);
    var to = DateTime(end.year, end.month, end.day);
    if (from.isAfter(to)) {
      final tmp = from;
      from = to;
      to = tmp;
    }

    final cleanLabel = label?.trim().isEmpty ?? true ? null : label!.trim();

    var current = from;
    var daysAdded = 0;
    while (!current.isAfter(to) && daysAdded < 366) {
      final key = dateKey(current);
      _holidays.removeWhere((h) => h.dateKey == key);
      _holidays.add(Holiday(dateKey: key, label: cleanLabel));
      current = current.add(const Duration(days: 1));
      daysAdded++;
    }

    _commit();
  }

  void unmark(DateTime date) {
    _holidays.removeWhere((h) => h.dateKey == dateKey(date));
    _commit();
  }
}
