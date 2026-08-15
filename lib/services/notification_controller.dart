import 'dart:async';
import 'package:flutter/material.dart';

import '../models/lecture.dart';
import '../providers/timetable_provider.dart';
import 'notification_service.dart';

/// Listens to [TimetableProvider] and keeps scheduled lecture reminders in
/// sync, without the previous approach's "cancel everything, reschedule
/// everything" behaviour on every single edit.
///
/// Only slots whose subject or timing actually changed are touched; slots
/// that are untouched keep their original scheduled notification (and their
/// original notification id), which avoids needless churn and possible
/// duplicate/missed reminders around the cancel/reschedule window.
class NotificationController {
  final TimetableProvider provider;
  final int reminderMinutesBefore;

  NotificationController(
    this.provider, {
    this.reminderMinutesBefore = 10,
  }) {
    provider.addListener(_onProviderChanged);
    // Schedule whatever the provider already holds (e.g. after loading
    // persisted state on app start).
    _reschedule();
  }

  /// key ("Monday_slot1") -> notification id assigned to that key.
  final Map<String, int> _idsByKey = {};

  /// key -> signature that was scheduled last time, so we can tell whether
  /// a given day/slot's reminder is still up to date.
  final Map<String, String> _signaturesByKey = {};

  int _nextId = 0;
  Timer? _debounce;

  void _onProviderChanged() {
    // Multiple provider mutations often happen back-to-back (e.g. the
    // setup wizard clearing+rebuilding slots). Debounce so we diff/schedule
    // once against the settled state rather than on every intermediate one.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _reschedule);
  }

  Future<void> _reschedule() async {
    final current = provider.scheduledLectures;
    final newKeys = <String>{};

    for (final item in current) {
      newKeys.add(item.key);
      final previousSignature = _signaturesByKey[item.key];

      if (previousSignature == item.signature) {
        // Unchanged: leave the existing scheduled notification alone.
        continue;
      }

      final id = _idsByKey.putIfAbsent(item.key, () => _nextId++);

      final reminderTime = _subtractMinutes(
        item.slot.startTime,
        reminderMinutesBefore,
      );

      try {
        await NotificationService.scheduleWeeklyNotification(
          id: id,
          title: 'Upcoming: ${item.subject.name}',
          body: 'Starts at ${item.slot.formattedTime}',
          weekday: _weekDayToDateTimeWeekday(item.day),
          time: reminderTime,
        );
        _signaturesByKey[item.key] = item.signature;
      } catch (e) {
        // Scheduling can fail if exact-alarm permission was revoked, etc.
        // Don't let one bad slot crash the rest of the reschedule pass.
        debugPrint('NotificationController: failed to schedule $item: $e');
      }
    }

    // Anything previously scheduled that no longer exists (day/slot deleted,
    // or the lecture on it was cleared) gets its notification cancelled and
    // its bookkeeping removed.
    final removedKeys =
        _idsByKey.keys.where((k) => !newKeys.contains(k)).toList();
    for (final key in removedKeys) {
      final id = _idsByKey.remove(key);
      _signaturesByKey.remove(key);
      if (id != null) {
        await NotificationService.cancel(id);
      }
    }
  }

  int _weekDayToDateTimeWeekday(WeekDay day) {
    // WeekDay.monday.index == 0 in the model, but DateTime.weekday uses
    // Monday == 1 .. Sunday == 7. Mixing these two conventions up is what
    // made the old scheduling logic unreliable.
    return day.index + 1;
  }

  TimeOfDay _subtractMinutes(TimeOfDay time, int minutes) {
    final total = time.hour * 60 + time.minute - minutes;
    final wrapped = ((total % (24 * 60)) + (24 * 60)) % (24 * 60);
    return TimeOfDay(hour: wrapped ~/ 60, minute: wrapped % 60);
  }

  void dispose() {
    _debounce?.cancel();
    provider.removeListener(_onProviderChanged);
  }
}
