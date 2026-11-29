import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/daily_note.dart';
import '../providers/notes_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import 'add_note_screen.dart';
import '../widgets/premium.dart';

/// Notes/deadlines for one specific calendar date. Reached from the
/// Calendar tab (tap the notes button under a selected day) or from a
/// tapped deadline-reminder notification.
class DailyNotesScreen extends StatelessWidget {
  final DateTime date;

  const DailyNotesScreen({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    final notesProvider = context.watch<NotesProvider>();
    final timetable = context.watch<TimetableProvider>();

    final key = dateKey(date);
    final notes = notesProvider.notesForDate(key);
    final deadlines = notes.where((n) => n.kind == NoteKind.deadline).toList();
    final generalNotes = notes.where((n) => n.kind == NoteKind.note).toList();

    String subjectName(String? id) {
      if (id == null) return 'General';
      final s = timetable.subjects.where((s) => s.id == id);
      return s.isEmpty ? 'General' : s.first.name;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text("Timely · ${DateFormat('d MMM').format(date)}"),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AddNoteScreen(date: date)),
        ),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: notes.isEmpty
            ? const EmptyState(
                icon: Icons.sticky_note_2_outlined,
                title: "No notes for this day",
                hint: "Homework, deadlines, reminders — tap + to add one.",
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.xl,
                ),
                children: [
                  if (deadlines.isNotEmpty) ...[
                    const _SectionLabel("Deadlines"),
                    ...deadlines.map((n) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: _NoteTile(
                            note: n,
                            subjectLabel: subjectName(n.subjectId),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AddNoteScreen(date: date, note: n),
                              ),
                            ),
                            onToggleDone: () => notesProvider.toggleDone(n.id),
                          ),
                        )),
                    const SizedBox(height: AppSpace.md),
                  ],
                  if (generalNotes.isNotEmpty) ...[
                    const _SectionLabel("Notes"),
                    ...generalNotes.map((n) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: _NoteTile(
                            note: n,
                            subjectLabel: subjectName(n.subjectId),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AddNoteScreen(date: date, note: n),
                              ),
                            ),
                            onToggleDone: () => notesProvider.toggleDone(n.id),
                          ),
                        )),
                  ],
                ],
              ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  final DailyNote note;
  final String subjectLabel;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;

  const _NoteTile({
    required this.note,
    required this.subjectLabel,
    required this.onTap,
    required this.onToggleDone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDeadline = note.kind == NoteKind.deadline;
    final isOverdue = isDeadline &&
        !note.isDone &&
        note.deadlineAt != null &&
        note.deadlineAt!.isBefore(DateTime.now());

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onToggleDone,
                child: Icon(
                  note.isDone ? Icons.check_circle : Icons.circle_outlined,
                  size: 22,
                  color: note.isDone ? Colors.green : scheme.outlineVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        decoration: note.isDone ? TextDecoration.lineThrough : null,
                        color: note.isDone ? scheme.outline : null,
                      ),
                    ),
                    if (note.description != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        note.description!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: scheme.outline),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _Chip(label: subjectLabel, icon: Icons.menu_book_outlined),
                        if (isDeadline && note.deadlineAt != null)
                          _Chip(
                            label: DateFormat('d MMM, h:mm a').format(note.deadlineAt!),
                            icon: Icons.alarm_outlined,
                            color: isOverdue ? Colors.red : null,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? color;

  const _Chip({required this.label, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.outline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: c),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c)),
        ],
      ),
    );
  }
}
