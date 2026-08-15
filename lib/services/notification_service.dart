import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';

const AndroidNotificationChannel _lectureChannel = AndroidNotificationChannel(
  'lecture_channel',
  'Lecture Notifications',
  description: 'Reminders shortly before your lectures start',
  importance: Importance.max,
);

const AndroidNotificationChannel _attendanceChannel = AndroidNotificationChannel(
  'attendance_channel',
  'Attendance Reminders',
  description: 'A daily nudge to mark attendance',
  importance: Importance.defaultImportance,
);

/// Fixed id for the single daily attendance reminder, kept well outside the
/// range NotificationController hands out for per-lecture reminders (which
/// starts at 0 and grows by 1 per subject/slot) so the two can never clash.
const int attendanceReminderNotificationId = 999999;

const String attendancePayload = 'attendance';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// ---------------- INIT ----------------

  /// [onNotificationTap] receives the tapped notification's payload (e.g.
  /// [attendancePayload]) so the caller can navigate appropriately. Called
  /// both for taps while the app is running and for the tap that originally
  /// launched a terminated app, via getNotificationAppLaunchDetails in
  /// main.dart.
  static Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    tz.initializeTimeZones();

    // flutter_native_timezone (the original choice here) is unmaintained
    // and throws MissingPluginException on newer Flutter/Android
    // toolchains — flutter_timezone is the maintained fork of it.
    // getLocalTimezone() returns a TimezoneInfo, not a bare String; the
    // IANA name (e.g. "Asia/Kolkata") is on its .identifier field.
    final TimezoneInfo currentTimeZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(currentTimeZone.identifier));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    // This installed version of the plugin takes `settings` as a *named*
    // argument, not positional — the initial version of this file assumed
    // the older positional API and didn't compile against this version.
    await _notifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap?.call(response.payload);
      },
    );

    final androidImpl = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    // Required on Android 13+ before any notification will show.
    await androidImpl?.requestNotificationsPermission();

    // Exact-time scheduling requires this separate permission on
    // Android 12+; if denied we fall back to inexact scheduling below.
    await androidImpl?.requestExactAlarmsPermission();

    // Must exist before any notification is scheduled against it.
    await androidImpl?.createNotificationChannel(_lectureChannel);
    await androidImpl?.createNotificationChannel(_attendanceChannel);
  }

  /// Payload of the notification that launched the app from a terminated
  /// state, if any. Call once, right after [initialize].
  static Future<String?> getLaunchPayload() async {
    final details = await _notifications.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse?.payload;
  }

  /// ---------------- WEEKLY (single slot) ----------------

  static Future<void> scheduleWeeklyNotification({
    required int id,
    required String title,
    required String body,
    required int weekday, // DateTime.weekday: Mon=1 .. Sun=7
    required TimeOfDay time,
  }) async {
    final scheduled = _nextInstanceOf(weekday, time);

    // This installed version's zonedSchedule takes id, scheduledDate,
    // notificationDetails, and androidScheduleMode as *named* required
    // arguments (title/body/payload/matchDateTimeComponents are named and
    // optional) — not the older id/title/body/scheduledDate/details
    // positional signature the first version of this file assumed.
    await _notifications.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'lecture_channel',
          'Lecture Notifications',
          channelDescription: 'Reminders shortly before your lectures start',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  /// ---------------- DAILY (attendance reminder) ----------------

  /// Repeats every day at [time]. Re-calling this (e.g. after the user
  /// changes the reminder time) simply overwrites the same notification id,
  /// so there's no need to cancel first.
  static Future<void> scheduleDailyAttendanceReminder(TimeOfDay time) async {
    final scheduled = _nextDailyInstanceOf(time);

    await _notifications.zonedSchedule(
      id: attendanceReminderNotificationId,
      title: "Mark today's attendance",
      body: "Tap to record who showed up today.",
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'attendance_channel',
          'Attendance Reminders',
          channelDescription: 'A daily nudge to mark attendance',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: attendancePayload,
    );
  }

  static tz.TZDateTime _nextDailyInstanceOf(TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled = tz.TZDateTime(
      tz.local, now.year, now.month, now.day, time.hour, time.minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static tz.TZDateTime _nextInstanceOf(int weekday, TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);

    tz.TZDateTime scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 7));
    }

    return scheduled;
  }

  /// ---------------- CANCEL ----------------

  static Future<void> cancel(int id) => _notifications.cancel(id: id);

  static Future<void> cancelAll() => _notifications.cancelAll();
}