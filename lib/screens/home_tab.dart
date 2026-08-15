import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/timetable_provider.dart';
import '../models/subject.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../widgets/cell_action_sheet.dart';
import '../widgets/next_lecture_card.dart';
import '../widgets/timetable_grid.dart';
import '../widgets/today_card.dart';

/// Body-only version of what used to be HomeScreen's Scaffold contents.
/// Lives inside RootShell's IndexedStack now, so it owns no Scaffold,
/// AppBar, or FAB of its own — RootShell supplies those per-tab.
class HomeTab extends StatelessWidget {
  final ScrollController verticalController;
  final VoidCallback onOpenAttendanceTab;

  const HomeTab({
    super.key,
    required this.verticalController,
    required this.onOpenAttendanceTab,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();

    final todayIsHoliday = holidays.isHoliday(dateKey(DateTime.now()));
    final holidayLabel = holidays.holidayFor(dateKey(DateTime.now()))?.label;

    if (!provider.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    return SafeArea(
      child: Column(
        children: [
          const SizedBox(height: AppSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Column(
              children: [
                TodayCard(
                  provider: provider,
                  isHoliday: todayIsHoliday,
                  holidayLabel: holidayLabel,
                  attendancePercent: attendance.overallPercent(
                    provider.subjects.map((s) => s.id).toList(),
                  ),
                  onAttendanceTap: onOpenAttendanceTab,
                ),
                const SizedBox(height: AppSpace.md),
                NextLectureCard(
                  provider: provider,
                  isHoliday: holidays.isHoliday,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Expanded(
            child: provider.subjects.isEmpty
                ? _EmptyState(role: provider.role)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                    child: TimetableGrid(
                      provider: provider,
                      verticalController: verticalController,
                      onCellTap: (day, slot) => showCellActionSheet(
                        context: context,
                        provider: provider,
                        day: day,
                        slot: slot,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final UserRole role;
  const _EmptyState({required this.role});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_month_outlined, size: 48, color: scheme.outlineVariant),
            const SizedBox(height: AppSpace.lg),
            Text(
              role == UserRole.teacher ? "No classes added yet" : "No subjects added yet",
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              "Tap \"Add ${role == UserRole.teacher ? 'class' : 'subject'}\" to fill in "
              "your grid.",
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
