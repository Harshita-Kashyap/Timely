import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/subject.dart';
import '../models/syllabus_topic.dart';
import '../providers/syllabus_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/premium.dart';

/// Roadmap #10 (teacher productivity): class-wise lecture planning, lesson
/// plan tracking, topic completion progress, and a pending-topics
/// dashboard, all in one screen — a subject's syllabus is just its list of
/// [SyllabusTopic]s, checked off as they're actually covered in class.
class SyllabusScreen extends StatelessWidget {
  const SyllabusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final syllabus = context.watch<SyllabusProvider>();
    final (done, total) = syllabus.overallProgress;

    return Scaffold(
      appBar: AppBar(title: const Text("Timely · Lesson Plan")),
      floatingActionButton: timetable.subjects.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showAddTopicSheet(context, timetable.subjects, syllabus),
              icon: const Icon(Icons.add),
              label: const Text("Add topic"),
            ),
      body: SafeArea(
        child: timetable.subjects.isEmpty
            ? const EmptyState(
                icon: Icons.checklist_outlined,
                title: "No classes yet",
                hint: "Add a class first — then you can plan its syllabus here.",
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.xl,
                ),
                children: [
                  if (total > 0) ...[
                    _OverallProgressCard(done: done, total: total),
                    const SizedBox(height: AppSpace.lg),
                  ],
                  ...timetable.subjects.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.md),
                      child: _SubjectSyllabusCard(
                        subject: s,
                        topics: syllabus.topicsForSubject(s.id),
                        onToggle: syllabus.toggleDone,
                        onDelete: syllabus.deleteTopic,
                        onAddTopic: () =>
                            _showAddTopicSheet(context, timetable.subjects, syllabus, initialSubjectId: s.id),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  void _showAddTopicSheet(
    BuildContext context,
    List<Subject> subjects,
    SyllabusProvider syllabus, {
    String? initialSubjectId,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _AddTopicSheet(
        subjects: subjects,
        initialSubjectId: initialSubjectId ?? subjects.first.id,
        onAdd: (subjectId, title, notes) {
          syllabus.addTopic(subjectId, title, notes: notes);
          Navigator.pop(sheetContext);
        },
      ),
    );
  }
}

class _OverallProgressCard extends StatelessWidget {
  final int done;
  final int total;
  const _OverallProgressCard({required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = total == 0 ? 0.0 : done / total;

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "$done of $total topics covered",
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: scheme.surface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectSyllabusCard extends StatelessWidget {
  final Subject subject;
  final List<SyllabusTopic> topics;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onDelete;
  final VoidCallback onAddTopic;

  const _SubjectSyllabusCard({
    required this.subject,
    required this.topics,
    required this.onToggle,
    required this.onDelete,
    required this.onAddTopic,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = topics.where((t) => t.isDone).length;
    final color = AppTheme.subjectColor(subject.colorIndex);

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const RoundedRectangleBorder(side: BorderSide.none),
          leading: CircleAvatar(radius: 8, backgroundColor: color),
          title: Text(subject.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            topics.isEmpty ? "No topics yet" : "$done/${topics.length} covered",
            style: TextStyle(fontSize: 12, color: scheme.outline),
          ),
          children: [
            ...topics.map((t) => ListTile(
                  dense: true,
                  leading: GestureDetector(
                    onTap: () => onToggle(t.id),
                    child: Icon(
                      t.isDone ? Icons.check_circle : Icons.circle_outlined,
                      size: 20,
                      color: t.isDone ? Colors.green : scheme.outlineVariant,
                    ),
                  ),
                  title: Text(
                    t.title,
                    style: TextStyle(
                      decoration: t.isDone ? TextDecoration.lineThrough : null,
                      color: t.isDone ? scheme.outline : null,
                    ),
                  ),
                  subtitle: t.notes != null ? Text(t.notes!) : null,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => onDelete(t.id),
                  ),
                )),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onAddTopic,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text("Add topic"),
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddTopicSheet extends StatefulWidget {
  final List<Subject> subjects;
  final String initialSubjectId;
  final void Function(String subjectId, String title, String? notes) onAdd;

  const _AddTopicSheet({
    required this.subjects,
    required this.initialSubjectId,
    required this.onAdd,
  });

  @override
  State<_AddTopicSheet> createState() => _AddTopicSheetState();
}

class _AddTopicSheetState extends State<_AddTopicSheet> {
  late String subjectId;
  final titleController = TextEditingController();
  final notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    subjectId = widget.initialSubjectId;
  }

  @override
  void dispose() {
    titleController.dispose();
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.lg, AppSpace.lg,
          AppSpace.lg + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Add syllabus topic", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.lg),
            DropdownButtonFormField<String>(
              initialValue: subjectId,
              decoration: const InputDecoration(labelText: "Class"),
              items: widget.subjects
                  .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                  .toList(),
              onChanged: (v) => setState(() => subjectId = v!),
            ),
            const SizedBox(height: AppSpace.lg),
            TextField(
              controller: titleController,
              textCapitalization: TextCapitalization.sentences,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: "Topic",
                hintText: "e.g. Newton's laws of motion",
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            TextField(
              controller: notesController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: "Notes (optional)"),
            ),
            const SizedBox(height: AppSpace.xl),
            FilledButton(
              onPressed: titleController.text.trim().isEmpty
                  ? null
                  : () => widget.onAdd(subjectId, titleController.text, notesController.text),
              child: const Text("Add"),
            ),
          ],
        ),
      ),
    );
  }
}
