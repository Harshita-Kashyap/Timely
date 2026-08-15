import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../providers/timetable_provider.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

/// Body-only version of what used to be AttendanceOverviewScreen.
/// RootShell supplies the Scaffold/AppBar ("reminder time" action) and FAB
/// ("Mark today", which still pushes AttendanceScreen — that one stays a
/// pushed screen since it's also reached from the notification tap).
class AttendanceTab extends StatelessWidget {
  const AttendanceTab({super.key});

  static const double warningThreshold = 75;

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final scheme = Theme.of(context).colorScheme;

    if (timetable.subjects.isEmpty) {
      return Center(
        child: Text(
          "Add a subject first to start tracking attendance",
          style: TextStyle(color: scheme.outline),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpace.lg),
      itemCount: timetable.subjects.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.sm),
      itemBuilder: (context, i) {
        final subject = timetable.subjects[i];
        final counts = attendance.countsFor(subject.id);
        final percent = attendance.percentFor(subject.id);

        final color = percent == null
            ? scheme.outline
            : percent < warningThreshold
                ? Colors.red
                : Colors.green;

        return Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 6,
                backgroundColor: AppTheme.subjectColor(subject.colorIndex),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subject.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      percent == null
                          ? "No attendance marked yet"
                          : "${counts.attended}/${counts.held} classes attended",
                      style: TextStyle(fontSize: 12, color: scheme.outline),
                    ),
                  ],
                ),
              ),
              Text(
                percent == null ? "—" : "${percent.toStringAsFixed(0)}%",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Shared with RootShell's app bar action for the Attendance tab.
Future<void> pickAttendanceReminderTime(
  BuildContext context,
  AttendanceProvider attendance,
) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: attendance.reminderHour, minute: attendance.reminderMinute),
    helpText: "Daily attendance reminder",
  );
  if (picked == null) return;

  attendance.setReminderTime(picked.hour, picked.minute);
  await NotificationService.scheduleDailyAttendanceReminder(picked);

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Reminder set for ${picked.format(context)}")),
    );
  }
}
