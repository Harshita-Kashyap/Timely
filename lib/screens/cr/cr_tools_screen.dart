import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/exam_provider.dart';
import '../../providers/holiday_provider.dart';
import '../../providers/override_provider.dart';
import '../../providers/roll_call_provider.dart';
import '../../providers/roster_provider.dart';
import '../../providers/timetable_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_key.dart';
import '../../utils/schedule_lookup.dart';
import '../../utils/share_messages.dart';
import '../../widgets/animations.dart';
import '../../widgets/message_sheet.dart';
import '../../models/subject.dart';
import '../../widgets/premium.dart';
import 'erp_pending_screen.dart';
import 'export_attendance_screen.dart';
import 'reports_screen.dart';
import 'roll_call_history_screen.dart';
import 'roll_call_screen.dart';
import 'roster_screen.dart';

/// Everything a Class Representative needs in one place.
class CrToolsScreen extends StatelessWidget {
  const CrToolsScreen({super.key});

  void _shareSchedule(BuildContext context) {
    final t = context.read<TimetableProvider>();
    final h = context.read<HolidayProvider>();
    final o = context.read<OverrideProvider>();
    final cls = context.read<RosterProvider>().className;
    final today = DateTime.now();
    String msg(DateTime d) {
      final key = dateKey(d);
      final hol = h.isHoliday(key);
      return formatDayScheduleMessage(
        d,
        entriesForDate(t, d, isHoliday: hol, overrides: o),
        changes: describeChanges(t, o, d),
        isHoliday: hol,
        holidayLabel: h.holidayFor(key)?.label,
        className: cls,
      );
    }

    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    showMessageSheet(context, title: 'Share schedule', variants: [
      ('Tomorrow', msg(tomorrow)),
      ('Today', msg(DateTime(today.year, today.month, today.day))),
    ]);
  }

  void _shareExams(BuildContext context) {
    final exams = context.read<ExamProvider>().upcoming;
    final t = context.read<TimetableProvider>();
    final cls = context.read<RosterProvider>().className;
    showMessageSheet(context, title: 'Share exam schedule', variants: [
      ('Upcoming exams', formatExamScheduleMessage(exams, (id) => t.getSubject(id)?.name, className: cls)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final roster = context.watch<RosterProvider>();
    final saved = context.watch<RollCallProvider>().all.length;
    final isTeacher = context.watch<TimetableProvider>().role == UserRole.teacher;
    final tools = <(IconData, String, String, VoidCallback)>[
      (Icons.how_to_reg_outlined, 'Take attendance', 'Mark the class or a lab batch · share to WhatsApp',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RollCallScreen()))),
      (Icons.groups_2_outlined, 'Class roster', '${roster.students.length} students${roster.batches.isEmpty ? '' : ' · ${roster.batches.length} batches'}',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RosterScreen()))),
      (Icons.history, 'Saved attendance', '$saved sheet${saved == 1 ? '' : 's'} on this phone',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RollCallHistoryScreen()))),
      (Icons.warning_amber_rounded, 'Defaulters & reports', 'Who is below target · export CSV for Excel',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen()))),
      (Icons.ios_share, 'Export attendance', 'Excel, CSV or text · whole table, only present or only absent',
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExportAttendanceScreen()))),
      // Teachers enter attendance in the ERP themselves; a CR cannot, so only
      // teachers see this list.
      if (isTeacher)
        (Icons.cloud_upload_outlined, 'To upload to ERP', 'Sheets not yet entered in the college portal',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ErpPendingScreen()))),
      (Icons.calendar_today_outlined, 'Share schedule', "Tomorrow's / today's classes with changes",
          () => _shareSchedule(context)),
      if (!isTeacher)
        (Icons.assignment_outlined, 'Share exam schedule', 'Upcoming exams for the group',
            () => _shareExams(context)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(isTeacher ? 'Class register' : 'CR tools')),
      body: ListView.separated(
        padding: const EdgeInsets.all(AppSpace.lg),
        itemCount: tools.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (context, i) {
          final (icon, title, sub, onTap) = tools[i];
          final scheme = Theme.of(context).colorScheme;
          return FadeSlideIn(
            index: i,
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(16),
              child: Pressable(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(icon, color: scheme.onPrimaryContainer)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text(sub, style: TextStyle(fontSize: 12.5, color: scheme.outline)),
                      ]),
                    ),
                    Icon(Icons.chevron_right, color: scheme.outline),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
