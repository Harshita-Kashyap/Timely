import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../providers/timetable_provider.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';

class TodayCard extends StatelessWidget {
  final TimetableProvider provider;

  final bool isHoliday;
  final String? holidayLabel;

  /// Null percent means "nothing marked yet" — the badge still shows so
  /// there's a consistent, discoverable entry point into attendance.
  final double? attendancePercent;
  final double attendanceTarget;
  final VoidCallback? onAttendanceTap;
  /// Resolves the subject running in a slot today (applies one-off changes).
  final Subject? Function(TimeSlot slot)? resolveSubject;

  const TodayCard({
    super.key,
    required this.provider,
    this.isHoliday = false,
    this.holidayLabel,
    this.attendancePercent,
    this.attendanceTarget = 75,
    this.onAttendanceTap,
    this.resolveSubject,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = provider.today;

    final TimeSlot? currentSlot = isHoliday ? null : provider.getCurrentSlot();
    final Subject? currentSubject = currentSlot == null
        ? null
        : (resolveSubject != null
            ? resolveSubject!(currentSlot)
            : provider.getSubjectAt(today, currentSlot.id));

    final formattedDate = DateFormat('EEEE, d MMM').format(DateTime.now());
    final bool isOngoing = currentSubject != null;

    // Fixed gradient + white text so contrast is identical in light and dark.
    final List<Color> colors = isHoliday
        ? const [Color(0xFFF59E0B), Color(0xFFEA580C)]
        : isDark
            ? const [Color(0xFF3F3BB8), Color(0xFF5B2FB8)]
            : const [Color(0xFF4F46E5), Color(0xFF7C3AED)];

    final title = isHoliday
        ? (holidayLabel == null ? 'Holiday' : holidayLabel!)
        : (currentSubject?.name ?? 'No active class');
    final detail = isHoliday
        ? 'Enjoy the day off'
        : [
            if (currentSubject?.section != null) currentSubject!.section!,
            if (currentSubject?.roomOrLabNo != null) currentSubject!.roomOrLabNo!,
            if (currentSlot != null) currentSlot.formattedTime,
          ].join(' · ');
    final badge = isHoliday ? 'HOLIDAY' : (isOngoing ? 'ONGOING' : 'FREE');

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark
            ? null
            : [BoxShadow(color: colors.first.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(formattedDate,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: isOngoing ? 0.28 : 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOngoing) ...[
                      const Icon(Icons.circle, size: 8, color: Color(0xFF86EFAC)),
                      const SizedBox(width: 6),
                    ],
                    Text(badge,
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15, color: Colors.white)),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(detail, style: const TextStyle(fontSize: 13.5, color: Colors.white70)),
          ],
          if (onAttendanceTap != null) ...[
            const SizedBox(height: 18),
            Material(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onAttendanceTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const Icon(Icons.fact_check_outlined, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      const Text('Attendance',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white)),
                      const Spacer(),
                      if (attendancePercent != null) ...[
                        Icon(
                          attendancePercent! < attendanceTarget ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                          size: 16,
                          color: attendancePercent! < attendanceTarget ? const Color(0xFFFFD166) : const Color(0xFF86EFAC),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        attendancePercent == null ? 'Not marked yet' : '${attendancePercent!.toStringAsFixed(0)}% overall',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, size: 18, color: Colors.white70),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
