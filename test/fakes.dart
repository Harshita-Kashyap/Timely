import 'package:timely/services/notification_scheduler.dart';
import 'package:timely/services/notification_service.dart';

class ScheduledCall {
  final int id;
  final String title;
  final DateTime at;
  final String? payload;
  ScheduledCall(this.id, this.title, this.at, this.payload);
}

/// Records what the app asked the OS to do (the real plugin needs a device).
class FakeScheduler implements NotificationScheduler {
  final List<ScheduledCall> scheduled = [];
  final List<int> cancelled = [];
  List<int> pending = [];

  @override
  Future<void> scheduleOneTime({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    String? payload,
    NotifChannel channel = NotifChannel.deadline,
  }) async {
    scheduled.add(ScheduledCall(id, title, at, payload));
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<List<int>> pendingIds() async => pending;
}
