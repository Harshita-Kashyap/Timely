import 'package:flutter/foundation.dart';
import 'notification_service.dart';

/// Thin seam over [NotificationService] so providers can be unit-tested
/// with a fake (the real plugin needs a device).
abstract class NotificationScheduler {
  Future<void> scheduleOneTime({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    String? payload,
    NotifChannel channel = NotifChannel.deadline,
  });
  Future<void> cancel(int id);
  Future<List<int>> pendingIds();
}

class PlatformNotificationScheduler implements NotificationScheduler {
  const PlatformNotificationScheduler();
  @override
  Future<void> scheduleOneTime({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    String? payload,
    NotifChannel channel = NotifChannel.deadline,
  }) =>
      NotificationService.scheduleOneTimeNotification(
        id: id, title: title, body: body, dateTime: at,
        payload: payload, channel: channel,
      );
  @override
  Future<void> cancel(int id) => NotificationService.cancel(id);
  @override
  Future<List<int>> pendingIds() => NotificationService.pendingIds();
}

/// Runs [f] right away; any error is logged, never thrown into UI code.
void fireAndForget(Future<void> Function() f) {
  try {
    f().catchError((Object e) => debugPrint('Notification op failed: $e'));
  } catch (e) {
    debugPrint('Notification op failed: $e');
  }
}
