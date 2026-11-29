import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/daily_note.dart';
import '../models/lecture.dart';
import '../models/lecture_log.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/exam_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/lecture_log_provider.dart';
import '../providers/override_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/syllabus_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../utils/schedule_lookup.dart';
import '../widgets/animations.dart';
import '../widgets/day_changes.dart';
import '../widgets/lecture_log_sheet.dart';
import '../widgets/next_exam_card.dart';
import '../widgets/next_lecture_card.dart';
import '../widgets/today_card.dart';
import 'daily_notes_screen.dart';
import 'exams_screen.dart';
import 'syllabus_screen.dart';
import 'timetable_screen.dart';
import '../widgets/premium.dart';
import 'add_subject_screen.dart';

/// Body-only version of what used to be HomeScreen's Scaffold contents.
/// Lives inside RootShell's IndexedStack now, so it owns no Scaffold,
/// AppBar, or FAB of its own — RootShell supplies those per-tab.
///
/// Deliberately scoped to *today* only (TodayCard, NextLectureCard, and a
/// simple list of today's lectures) rather than the full weekly grid,
/// which used to be squeezed in here and felt cramped. The full grid now
/// lives in [TimetableScreen], one tap away.
class HomeTab extends StatelessWidget {
  final VoidCallback onOpenAttendanceTab;

  const HomeTab({super.key, required this.onOpenAttendanceTab});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();
    final notesProvider = context.watch<NotesProvider>();
    final syllabusProvider = context.watch<SyllabusProvider>();
    final examProvider = context.watch<ExamProvider>();
    final logs = context.watch<LectureLogProvider>();
    final overrides = context.watch<OverrideProvider>();

    if (!provider.isLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final today = DateTime.now();
    final todayIsHoliday = holidays.isHoliday(dateKey(today));
    final holidayLabel = holidays.holidayFor(dateKey(today))?.label;
    final todayEntries = entriesForDate(provider, today, isHoliday: todayIsHoliday, overrides: overrides);
    final upcomingDeadlines = notesProvider.upcomingDeadlines(limit: 3);
    final isTeacher = provider.role == UserRole.teacher;
    final (syllabusDone, syllabusTotal) = syllabusProvider.overallProgress;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.xl,
        ),
        children: [
          TodayCard(
            provider: provider,
            isHoliday: todayIsHoliday,
            holidayLabel: holidayLabel,
            attendancePercent: attendance.overallPercent(
              provider.subjects.map((s) => s.id).toList(),
            ),
            attendanceTarget: attendance.targetPercent,
            resolveSubject: (slot) =>
                overrides.resolve(provider, today, slot.id, dateKey(today)),
            onAttendanceTap: onOpenAttendanceTab,
          ),
          const SizedBox(height: AppSpace.md),
          NextLectureCard(
            provider: provider,
            isHoliday: holidays.isHoliday, overrides: overrides),
          if (!isTeacher && examProvider.nextExam != null) ...[
            const SizedBox(height: AppSpace.md),
            NextExamCard(
              exam: examProvider.nextExam!,
              subjectName: examProvider.nextExam!.subjectId == null
                  ? null
                  : provider.getSubject(examProvider.nextExam!.subjectId!)?.name,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ExamsScreen()),
              ),
            ),
          ],
          if (upcomingDeadlines.isNotEmpty) ...[
            const SizedBox(height: AppSpace.md),
            _UpcomingDeadlinesCard(deadlines: upcomingDeadlines, subjects: provider.subjects),
          ],
          if (isTeacher && syllabusTotal > 0) ...[
            const SizedBox(height: AppSpace.md),
            _SyllabusProgressCard(done: syllabusDone, total: syllabusTotal),
          ],
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              const Expanded(
                child: Text(
                  "Today's Lectures",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TimetableScreen()),
                ),
                icon: const Icon(Icons.calendar_view_week_outlined, size: 17),
                label: const Text("Full timetable"),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          DayChangesStrip(date: today),
          if (provider.subjects.isEmpty)
            _EmptyState(role: provider.role)
          else if (todayIsHoliday)
            _TodayMessage(
              icon: Icons.celebration_outlined,
              iconColor: Colors.orange,
              text: holidayLabel == null ? "Holiday today" : "Holiday · $holidayLabel",
            )
          else if (todayEntries.isEmpty)
            const _TodayMessage(
              icon: Icons.self_improvement_outlined,
              text: "No classes today",
            )
          else
            ...todayEntries.indexed.map((indexed) {
              final (i, entry) = indexed;
              final (slot, subject) = entry;
              final occurrenceType = provider.getOccurrenceTypeAt(provider.today, slot.id);
              final isOngoing = provider.getCurrentSlot()?.id == slot.id;
              final todayKey = dateKey(today);
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: FadeSlideIn(
                  index: i,
                  child: _LectureTile(
                    subject: subject,
                    slot: slot,
                    isBoth: subject.subjectType == SubjectType.both,
                    occurrenceType: occurrenceType,
                    isOngoing: isOngoing,
                    log: isTeacher ? logs.logFor(todayKey, slot.id) : null,
                    onTap: isTeacher
                        ? () => showLectureLogSheet(
                              context,
                              dateKey: todayKey,
                              date: today,
                              slot: slot,
                              subject: subject,
                            )
                        : null,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _LectureTile extends StatelessWidget {
  final Subject subject;
  final TimeSlot slot;
  final bool isBoth;
  final LectureType? occurrenceType;
  final bool isOngoing;
  final LectureLog? log;
  final VoidCallback? onTap;

  const _LectureTile({
    required this.subject,
    required this.slot,
    required this.isBoth,
    required this.occurrenceType,
    required this.isOngoing,
    this.log,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = AppTheme.subjectColor(subject.colorIndex);
    final where = [subject.section, subject.roomOrLabNo].whereType<String>().join(' · ');

    return Material(
      color: isOngoing ? color.withValues(alpha: 0.10) : scheme.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(subject.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            if (isBoth) ...[
                              const SizedBox(width: 6),
                              Icon(
                                occurrenceType == LectureType.lab
                                    ? Icons.science_outlined
                                    : Icons.menu_book_outlined,
                                size: 13,
                                color: scheme.outline,
                              ),
                            ],
                            if (isOngoing) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text('NOW',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700)),
                              ),
                            ],
                          ],
                        ),
                        if (where.isNotEmpty)
                          Text(where, style: TextStyle(fontSize: 12, color: scheme.outline)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(slot.formattedTime,
                          style: TextStyle(fontSize: 12.5, color: scheme.outline)),
                      if (onTap != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            log == null ? Icons.edit_note_outlined : Icons.edit_note,
                            size: 18,
                            color: log == null ? scheme.outlineVariant : scheme.primary,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (log != null) ...[
                const SizedBox(height: 6),
                LectureLogSummary(log: log!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayMessage extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String text;

  const _TodayMessage({required this.icon, this.iconColor, required this.text});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(icon, size: 32, color: iconColor ?? scheme.outlineVariant),
          const SizedBox(height: AppSpace.sm),
          Text(text, style: TextStyle(color: scheme.outline)),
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
    final noun = role == UserRole.teacher ? 'class' : 'subject';
    final plural = role == UserRole.teacher ? 'classes' : 'subjects';
    return EmptyState(
      icon: Icons.calendar_month_outlined,
      title: "No $plural added yet",
      hint: "Add your first $noun to build your timetable — reminders and attendance follow from it.",
      actionLabel: "Add $noun",
      onAction: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddSubjectScreen())),
    );
  }
}

class _UpcomingDeadlinesCard extends StatelessWidget {
  final List<DailyNote> deadlines;
  final List<Subject> subjects;

  const _UpcomingDeadlinesCard({required this.deadlines, required this.subjects});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.error.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alarm_outlined, size: 16, color: scheme.error),
              const SizedBox(width: 6),
              Text(
                "Upcoming deadlines",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...deadlines.map((d) {
            final subjectName = d.subjectId == null
                ? null
                : _subjectNameOrNull(d.subjectId!);
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DailyNotesScreen(date: d.deadlineAt!),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        subjectName != null ? "${d.title} · $subjectName" : d.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      DateFormat('d MMM, h:mm a').format(d.deadlineAt!),
                      style: TextStyle(fontSize: 11.5, color: scheme.outline),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  String? _subjectNameOrNull(String id) {
    for (final s in subjects) {
      if (s.id == id) return s.name;
    }
    return null;
  }
}

class _SyllabusProgressCard extends StatelessWidget {
  final int done;
  final int total;
  const _SyllabusProgressCard({required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = total == 0 ? 0.0 : done / total;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SyllabusScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.checklist_outlined, size: 16, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(
                        "Lesson plan progress",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: fraction,
                      minHeight: 6,
                      backgroundColor: scheme.surface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "$done of $total topics covered",
                    style: TextStyle(fontSize: 11.5, color: scheme.outline),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: scheme.outline),
          ],
        ),
      ),
    );
  }
}
