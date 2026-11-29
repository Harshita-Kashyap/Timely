import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/pending_attendance.dart';
import '../widgets/animations.dart';
import 'attendance_screen.dart';
import 'bunk_planner_screen.dart';
import '../widgets/premium.dart';
import 'add_subject_screen.dart';

class AttendanceTab extends StatelessWidget {
  const AttendanceTab({super.key});

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();
    final overrides = context.watch<OverrideProvider>();
    final scheme = Theme.of(context).colorScheme;
    final target = attendance.targetPercent;

    if (timetable.subjects.isEmpty) {
      return EmptyState(
        icon: Icons.fact_check_outlined,
        title: 'Nothing to track yet',
        hint: 'Add a subject to your timetable, then mark attendance here.',
        actionLabel: 'Add subject',
        onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddSubjectScreen())),
      );
    }

    final ids = timetable.subjects.map((s) => s.id).toList();
    final overall = attendance.overallPercent(ids);
    final missing = unmarkedDates(
      timetable: timetable,
      attendance: attendance,
      isHoliday: holidays.isHoliday,
      overrides: overrides,
    );

    Color colorFor(double? p) => p == null
        ? scheme.outline
        : p < target
            ? Colors.red
            : Colors.green;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 96),
      children: [
        FadeSlideIn(
          child: Container(
            padding: const EdgeInsets.all(AppSpace.lg),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (overall == null)
                      Text('—',
                          style: TextStyle(
                              fontSize: 36, fontWeight: FontWeight.w800, color: scheme.outline))
                    else
                      AnimatedNumberText(
                        value: overall,
                        suffix: '%',
                        style: TextStyle(
                            fontSize: 36, fontWeight: FontWeight.w800, color: colorFor(overall)),
                      ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('overall · target ${target.toStringAsFixed(0)}%',
                          style: TextStyle(fontSize: 12.5, color: scheme.outline)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedProgressBar(
                    value: (overall ?? 0) / 100, color: colorFor(overall), height: 8),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        FadeSlideIn(
          index: 1,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.event_busy_outlined, size: 18),
            label: const Text('Plan bunks — what if I skip?'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BunkPlannerScreen())),
          ),
        ),
        if (missing.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          FadeSlideIn(
            index: 1,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AttendanceScreen(date: missing.first)),
              ),
              child: Container(
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pending_actions_outlined, color: Colors.orange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${missing.length} earlier ${missing.length == 1 ? 'day' : 'days'} '
                        'not marked · latest ${DateFormat('EEE d MMM').format(missing.first)}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        for (var i = 0; i < timetable.subjects.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: FadeSlideIn(
              index: i + 2,
              child: _SubjectCard(
                name: timetable.subjects[i].name,
                dotColor: AppTheme.subjectColor(timetable.subjects[i].colorIndex),
                counts: attendance.countsFor(timetable.subjects[i].id),
                percent: attendance.percentFor(timetable.subjects[i].id),
                target: target,
                canSkip: attendance.classesCanSkip(timetable.subjects[i].id),
                needed: attendance.classesNeeded(timetable.subjects[i].id),
              ),
            ),
          ),
      ],
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final String name;
  final Color dotColor;
  final ({int held, int attended}) counts;
  final double? percent;
  final double target;
  final int canSkip;
  final int needed;
  const _SubjectCard({
    required this.name,
    required this.dotColor,
    required this.counts,
    required this.percent,
    required this.target,
    required this.canSkip,
    required this.needed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = percent;
    final color = p == null ? scheme.outline : (p < target ? Colors.red : Colors.green);
    String advice;
    if (p == null) {
      advice = 'No attendance marked yet';
    } else if (p < target) {
      advice = 'Attend the next $needed ${needed == 1 ? 'class' : 'classes'} to reach ${target.toStringAsFixed(0)}%';
    } else if (canSkip == 0) {
      advice = "Right on the edge — don't skip the next one";
    } else {
      advice = 'You can skip $canSkip more ${canSkip == 1 ? 'class' : 'classes'}';
    }
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(radius: 6, backgroundColor: dotColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      p == null
                          ? 'No attendance marked yet'
                          : '${counts.attended}/${counts.held} classes attended',
                      style: TextStyle(fontSize: 12, color: scheme.outline),
                    ),
                  ],
                ),
              ),
              if (p == null)
                Text('—',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color))
              else
                AnimatedNumberText(
                  value: p,
                  suffix: '%',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
                ),
            ],
          ),
          if (p != null) ...[
            const SizedBox(height: 10),
            AnimatedProgressBar(value: p / 100, color: color, height: 6),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(advice, style: TextStyle(fontSize: 12, color: scheme.outline)),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> pickAttendanceReminderTime(
  BuildContext context,
  AttendanceProvider attendance,
) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: attendance.reminderHour, minute: attendance.reminderMinute),
    helpText: 'Daily attendance reminder',
  );
  if (picked == null) return;
  attendance.setReminderTime(picked.hour, picked.minute);
  try {
    await NotificationService.scheduleDailyAttendanceReminder(picked);
  } catch (e) {
    debugPrint('Could not schedule attendance reminder: $e');
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Reminder set for ${picked.format(context)}')),
    );
  }
}

/// Lets the user choose their attendance target (default 75%).
Future<void> pickAttendanceTarget(BuildContext context, AttendanceProvider attendance) async {
  var value = attendance.targetPercent;
  final result = await showDialog<double>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: const Text('Attendance target'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${value.toStringAsFixed(0)}%',
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            Slider(
              min: 50,
              max: 100,
              divisions: 50,
              value: value.clamp(50, 100).toDouble(),
              label: '${value.toStringAsFixed(0)}%',
              onChanged: (v) => setState(() => value = v),
            ),
            const Text('Used for the red/green colours and the "can skip / need to attend" hints.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, value), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (result != null) attendance.setTarget(result);
}
