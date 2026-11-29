import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';

enum NotifChannel { lecture, deadline, exam }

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
const AndroidNotificationChannel _deadlineChannel = AndroidNotificationChannel(
  'deadline_channel',
  'Deadline Reminders',
  description: 'Reminders before a submission deadline',
  importance: Importance.max,
);
const AndroidNotificationChannel _examChannel = AndroidNotificationChannel(
  'exam_channel',
  'Exam Reminders',
  description: 'Reminders the day before and on the day of an exam',
  importance: Importance.max,
);

// ---- ID ranges (keep disjoint) -------------------------------------------
// < 100000            legacy weekly lecture reminders (cleaned up on upgrade)
// 100000 - 199999     rolling lecture reminders (NotificationController)
const int lectureReminderBaseId = 100000;
const int lectureReminderMaxCount = 100000;
const int attendanceReminderNotificationId = 999999;
// 2,000,000+          deadlines (12 h before)   3,000,000+  deadlines (1 h before)
// 4,000,000+          exam day-before           5,000,000+  exam morning-of

bool isLectureReminderId(int id) =>
    id >= lectureReminderBaseId && id < lectureReminderBaseId + lectureReminderMaxCount;
bool isLegacyLectureReminderId(int id) => id >= 0 && id < lectureReminderBaseId;

const String attendancePayload = 'attendance';
const String _deadlinePayloadPrefix = 'deadline:';
const String _examPayloadPrefix = 'exam:';
String deadlinePayload(String noteId) => '$_deadlinePayloadPrefix$noteId';
bool isDeadlinePayload(String? payload) =>
    payload != null && payload.startsWith(_deadlinePayloadPrefix);
String deadlineNoteIdFromPayload(String payload) =>
    payload.substring(_deadlinePayloadPrefix.length);
String examPayload(String examId) => '$_examPayloadPrefix$examId';
bool isExamPayload(String? payload) =>
    payload != null && payload.startsWith(_examPayloadPrefix);
String examIdFromPayload(String payload) =>
    payload.substring(_examPayloadPrefix.length);

/// FNV-1a: stable across launches (String.hashCode is NOT guaranteed to be),
/// so cancel() after an app restart hits the same notification.
int stableHash(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h;
}

int deadlineNotificationId(String noteId) =>
    2000000 + (stableHash(noteId) % 900000);
int deadlineSoonNotificationId(String noteId) =>
    3000000 + (stableHash(noteId) % 900000);

/// [which] 0 = evening before, 1 = morning of.
int examNotificationId(String examId, int which) =>
    (4000000 + which * 1000000) + (stableHash(examId) % 900000);

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  /// True only after a successful [initialize]. Everything below is a quiet
  /// no-op until then, so desktop/web runs (no notification support) and
  /// init failures never throw into the rest of the app.
  static bool _ready = false;
  static bool get isReady => _ready;

  static bool get _platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (!_platformSupported) {
      debugPrint('Notifications are only available on Android/iOS; skipping.');
      return;
    }
    tz.initializeTimeZones();
    await _initTimeZone();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(
      android: android,
      iOS: DarwinInitializationSettings(),
    );
    await _notifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        onNotificationTap?.call(response.payload);
      },
    );
    _ready = true;

    final androidImpl = _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    for (final step in <Future<void> Function()>[
      () async => await androidImpl?.requestNotificationsPermission(),
      () async => await androidImpl?.requestExactAlarmsPermission(),
      () async => await androidImpl?.createNotificationChannel(_lectureChannel),
      () async => await androidImpl?.createNotificationChannel(_attendanceChannel),
      () async => await androidImpl?.createNotificationChannel(_deadlineChannel),
      () async => await androidImpl?.createNotificationChannel(_examChannel),
    ]) {
      try {
        await step();
      } catch (e) {
        debugPrint('NotificationService init step failed: $e');
      }
    }
  }

  /// Never lets a timezone problem crash app start-up.
  static Future<void> _initTimeZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      var name = info.identifier;
      if (name == 'Asia/Calcutta') name = 'Asia/Kolkata';
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      debugPrint('Timezone lookup failed ($e); falling back');
      final offset = DateTime.now().timeZoneOffset;
      tz.setLocalLocation(tz.getLocation(
          offset == const Duration(hours: 5, minutes: 30) ? 'Asia/Kolkata' : 'UTC'));
    }
  }

  static Future<String?> getLaunchPayload() async {
    if (!_ready) return null;
    final details = await _notifications.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse?.payload;
  }

  static NotificationDetails _details(NotifChannel c) {
    switch (c) {
      case NotifChannel.lecture:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'lecture_channel', 'Lecture Notifications',
            channelDescription: 'Reminders shortly before your lectures start',
            importance: Importance.max, priority: Priority.high,
          ),
        );
      case NotifChannel.deadline:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'deadline_channel', 'Deadline Reminders',
            channelDescription: 'Reminders before a submission deadline',
            importance: Importance.max, priority: Priority.high,
          ),
        );
      case NotifChannel.exam:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'exam_channel', 'Exam Reminders',
            channelDescription: 'Reminders the day before and on the day of an exam',
            importance: Importance.max, priority: Priority.high,
          ),
        );
    }
  }

  /// Exact alarm if allowed; falls back to an inexact one instead of failing
  /// when the user has revoked the exact-alarm permission.
  static Future<void> _zoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required NotificationDetails details,
    DateTimeComponents? match,
    String? payload,
  }) async {
    Future<void> go(AndroidScheduleMode mode) => _notifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: when,
          notificationDetails: details,
          androidScheduleMode: mode,
          matchDateTimeComponents: match,
          payload: payload,
        );
    try {
      await go(AndroidScheduleMode.exactAllowWhileIdle);
    } on PlatformException catch (e) {
      if (e.code == 'exact_alarms_not_permitted') {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
      } else {
        rethrow;
      }
    }
  }

  static Future<void> scheduleOneTimeNotification({
    required int id,
    required String title,
    required String body,
    required DateTime dateTime,
    String? payload,
    NotifChannel channel = NotifChannel.deadline,
  }) async {
    if (!_ready) return;
    final scheduled = tz.TZDateTime.from(dateTime, tz.local);
    if (scheduled.isBefore(tz.TZDateTime.now(tz.local))) return;
    await _zoned(
      id: id, title: title, body: body, when: scheduled,
      details: _details(channel), payload: payload,
    );
  }

  static Future<void> scheduleDailyAttendanceReminder(TimeOfDay time) async {
    if (!_ready) return;
    await _zoned(
      id: attendanceReminderNotificationId,
      title: "Mark today's attendance",
      body: 'Tap to record your classes for today.',
      when: _nextDailyInstanceOf(time),
      details: const NotificationDetails(
        android: AndroidNotificationDetails(
          'attendance_channel', 'Attendance Reminders',
          channelDescription: 'A daily nudge to mark attendance',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      match: DateTimeComponents.time,
      payload: attendancePayload,
    );
  }

  static tz.TZDateTime _nextDailyInstanceOf(TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, time.hour, time.minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static Future<List<int>> pendingIds() async => !_ready
      ? <int>[]
      : (await _notifications.pendingNotificationRequests()).map((r) => r.id).toList();

  static Future<void> cancel(int id) async {
    if (_ready) await _notifications.cancel(id: id);
  }

  static Future<void> cancelAll() async {
    if (_ready) await _notifications.cancelAll();
  }
}
