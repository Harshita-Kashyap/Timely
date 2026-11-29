import 'dart:async';
import 'package:flutter/widgets.dart';
import '../providers/holiday_provider.dart';
import '../providers/override_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/timetable_provider.dart';
import '../utils/reminder_planner.dart';
import 'notification_scheduler.dart';
import 'notification_service.dart';

/// Keeps lecture reminders in sync with the timetable and holidays.
///
/// Re-plans (debounced) when either changes and whenever the app resumes,
/// so the rolling window always covers the coming days.
class NotificationController with WidgetsBindingObserver {
  final TimetableProvider timetable;
  final HolidayProvider holidays;
  final OverrideProvider? overrides;
  final SettingsProvider? settings;
  final NotificationScheduler scheduler;
  final int leadMinutes;
  final int lookaheadDays;
  final int maxItems;

  NotificationController({
    required this.timetable,
    required this.holidays,
    this.overrides,
    this.settings,
    NotificationScheduler? scheduler,
    this.leadMinutes = 10,
    this.lookaheadDays = 14,
    this.maxItems = 400,
  }) : scheduler = scheduler ?? const PlatformNotificationScheduler() {
    timetable.addListener(_onChanged);
    holidays.addListener(_onChanged);
    overrides?.addListener(_onChanged);
    settings?.addListener(_onChanged);
    WidgetsBinding.instance.addObserver(this);
    reschedule();
  }

  Timer? _debounce;
  String? _lastPlan;
  bool _running = false;
  bool _again = false;

  void _onChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), reschedule);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) reschedule();
  }

  Future<void> reschedule() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        final plan = planLectureReminders(
          lectures: timetable.scheduledLectures,
          now: DateTime.now(),
          isHoliday: (k) => holidays.isHoliday(k),
          overrides: overrides?.all ?? const [],
          subjectOf: timetable.getSubject,
          slotOf: (id) {
            for (final s in timetable.slots) {
              if (s.id == id) return s;
            }
            return null;
          },
          leadMinutes: settings?.lectureLeadMinutes ?? leadMinutes,
          endReminders: settings?.endOfClassReminder ?? false,
          lookaheadDays: lookaheadDays,
          maxItems: maxItems,
        );
        final signature = plan
            .map((p) => '${p.at.millisecondsSinceEpoch}|${p.title}|${p.body}')
            .join(';');
        if (signature == _lastPlan) continue;

        // Remove our previous reminders AND the old repeating weekly ones.
        for (final id in await scheduler.pendingIds()) {
          if (isLectureReminderId(id) || isLegacyLectureReminderId(id)) {
            await scheduler.cancel(id);
          }
        }
        for (var i = 0; i < plan.length; i++) {
          await scheduler.scheduleOneTime(
            id: lectureReminderBaseId + i,
            title: plan[i].title,
            body: plan[i].body,
            at: plan[i].at,
            payload: plan[i].payload,
            channel: NotifChannel.lecture,
          );
        }
        _lastPlan = signature;
      } while (_again);
    } catch (e) {
      debugPrint('NotificationController: reschedule failed: $e');
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _debounce?.cancel();
    timetable.removeListener(_onChanged);
    holidays.removeListener(_onChanged);
    overrides?.removeListener(_onChanged);
    settings?.removeListener(_onChanged);
    WidgetsBinding.instance.removeObserver(this);
  }
}
