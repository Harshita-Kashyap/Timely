import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/exam.dart';
import '../providers/exam_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import 'add_exam_screen.dart';

/// Stand-alone exams page (opened from a notification).
class ExamsScreen extends StatelessWidget {
  const ExamsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Timely · Exams')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AddExamScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add exam'),
      ),
      body: const ExamsView(),
    );
  }
}

/// Upcoming / Past tabs. Used as the 4th tab for students.
class ExamsView extends StatelessWidget {
  const ExamsView({super.key});

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamProvider>();
    final upcoming = exams.upcoming;
    final past = exams.past;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: 'Upcoming (${upcoming.length})'),
              Tab(text: 'Past (${past.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ExamList(
                  exams: upcoming,
                  emptyIcon: Icons.event_available_outlined,
                  emptyTitle: 'No upcoming exams',
                  emptyHint: 'Add your midterms, internals, externals and main exams — '
                      'Timely reminds you the evening before and an hour ahead.',
                ),
                _ExamList(
                  exams: past,
                  emptyIcon: Icons.history,
                  emptyTitle: 'No past exams yet',
                  emptyHint: 'Finished exams appear here.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamList extends StatelessWidget {
  final List<Exam> exams;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyHint;
  const _ExamList({
    required this.exams,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyHint,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (exams.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: FadeSlideIn(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(emptyIcon, size: 48, color: scheme.outlineVariant),
                const SizedBox(height: AppSpace.md),
                Text(emptyTitle,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(emptyHint,
                    textAlign: TextAlign.center, style: TextStyle(color: scheme.outline)),
              ],
            ),
          ),
        ),
      );
    }
    final provider = context.read<ExamProvider>();
    final timetable = context.watch<TimetableProvider>();
    return ListView.separated(
      // Extra bottom padding so the FAB never hides the last card.
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 96),
      itemCount: exams.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
      itemBuilder: (context, i) {
        final exam = exams[i];
        final subject = exam.subjectId == null ? null : timetable.getSubject(exam.subjectId!);
        return FadeSlideIn(
          index: i,
          child: Dismissible(
            key: ValueKey(exam.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
            ),
            onDismissed: (_) {
              provider.deleteExam(exam.id);
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(
                  content: Text('Deleted "${exam.title}"'),
                  action: SnackBarAction(
                      label: 'UNDO', onPressed: () => provider.restore(exam)),
                ));
            },
            child: _ExamCard(
              exam: exam,
              subjectName: subject?.name,
              color: subject == null
                  ? scheme.primary
                  : AppTheme.subjectColor(subject.colorIndex),
            ),
          ),
        );
      },
    );
  }
}

class _ExamCard extends StatelessWidget {
  final Exam exam;
  final String? subjectName;
  final Color color;
  const _ExamCard({required this.exam, required this.subjectName, required this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = exam.daysUntil(DateTime.now());
    final over = exam.isOver(DateTime.now());
    final badge = over ? 'Done' : countdownLabel(days);
    final badgeColor = over
        ? scheme.outline
        : days <= 2
            ? scheme.error
            : scheme.primary;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => AddExamScreen(existing: exam))),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(exam.type.label,
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700, color: color)),
                        ),
                        if (subjectName != null)
                          Text(subjectName!,
                              style: TextStyle(fontSize: 12, color: scheme.outline)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(exam.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      [
                        DateFormat('EEE, d MMM yyyy').format(exam.date),
                        exam.timeLabel,
                      ].whereType<String>().join(' · '),
                      style: TextStyle(fontSize: 12.5, color: scheme.outline),
                    ),
                    if (exam.venue != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(Icons.place_outlined, size: 13, color: scheme.outline),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(exam.venue!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: scheme.outline)),
                            ),
                          ],
                        ),
                      ),
                    if (exam.notes != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(exam.notes!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(badge,
                  style: TextStyle(fontWeight: FontWeight.w800, color: badgeColor)),
            ],
          ),
        ),
      ),
    );
  }
}
