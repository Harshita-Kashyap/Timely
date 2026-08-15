import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../providers/timetable_provider.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../theme/app_theme.dart';

class TodayCard extends StatelessWidget {
  final TimetableProvider provider;

  final bool isHoliday;
  final String? holidayLabel;

  /// Null percent means "nothing marked yet" — the badge still shows so
  /// there's a consistent, discoverable entry point into attendance.
  final double? attendancePercent;
  final VoidCallback? onAttendanceTap;

  const TodayCard({
    super.key,
    required this.provider,
    this.isHoliday = false,
    this.holidayLabel,
    this.attendancePercent,
    this.onAttendanceTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = provider.today;

    final TimeSlot? currentSlot = isHoliday ? null : provider.getCurrentSlot();
    final Subject? currentSubject =
        currentSlot == null ? null : provider.getSubjectAt(today, currentSlot.id);

    final now = DateTime.now();
    final formattedDate = DateFormat('EEEE, d MMM').format(now);
    final bool isOngoing = currentSubject != null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isHoliday)
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.celebration_outlined, color: Colors.orange),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formattedDate,
                        style: TextStyle(fontSize: 12.5, color: scheme.outline),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        holidayLabel == null ? "Holiday" : "Holiday · $holidayLabel",
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isOngoing
                            ? Colors.green.withValues(alpha: 0.15)
                            : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isOngoing ? "ONGOING" : "FREE",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                          color: isOngoing ? Colors.green.shade700 : scheme.outline,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formattedDate,
                      style: TextStyle(fontSize: 12.5, color: scheme.outline),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  currentSubject?.name ?? "No active class",
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                if (currentSubject != null &&
                    (currentSubject.section != null || currentSubject.roomOrLabNo != null))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      [currentSubject.section, currentSubject.roomOrLabNo]
                          .whereType<String>()
                          .join(' · '),
                      style: TextStyle(fontSize: 12.5, color: scheme.outline),
                    ),
                  ),
                if (currentSlot != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      currentSlot.formattedTime,
                      style: TextStyle(fontSize: 12.5, color: scheme.outline),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: (isOngoing
                      ? AppTheme.subjectColor(currentSubject.colorIndex)
                      : scheme.outlineVariant)
                  .withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isOngoing ? Icons.play_circle_fill : Icons.schedule,
              color: isOngoing
                  ? AppTheme.subjectColor(currentSubject.colorIndex)
                  : scheme.outline,
            ),
          ),
        ],
          ),
          if (onAttendanceTap != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.4)),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onAttendanceTap,
              child: Row(
                children: [
                  Icon(Icons.fact_check_outlined, size: 16, color: scheme.outline),
                  const SizedBox(width: 6),
                  Text(
                    "Attendance",
                    style: TextStyle(fontSize: 12.5, color: scheme.outline),
                  ),
                  const Spacer(),
                  Text(
                    attendancePercent == null
                        ? "Not marked yet"
                        : "${attendancePercent!.toStringAsFixed(0)}% overall",
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: attendancePercent == null
                          ? scheme.outline
                          : attendancePercent! < 75
                              ? Colors.red
                              : Colors.green,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 16, color: scheme.outline),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
