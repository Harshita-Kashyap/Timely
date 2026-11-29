import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/daily_note.dart';
import '../providers/notes_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';

/// Create or edit a single note/deadline for [date]. Editing an existing
/// note is triggered by passing [note]; otherwise this creates a new one.
class AddNoteScreen extends StatefulWidget {
  final DateTime date;
  final DailyNote? note;

  const AddNoteScreen({super.key, required this.date, this.note});

  bool get isEditing => note != null;

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController titleController;
  late final TextEditingController descriptionController;

  NoteKind kind = NoteKind.note;
  String? subjectId;
  late DateTime deadlineDate;
  TimeOfDay deadlineTime = const TimeOfDay(hour: 23, minute: 59);

  @override
  void initState() {
    super.initState();
    final n = widget.note;

    titleController = TextEditingController(text: n?.title ?? '');
    descriptionController = TextEditingController(text: n?.description ?? '');
    kind = n?.kind ?? NoteKind.note;
    subjectId = n?.subjectId;

    final initialDeadline = n?.deadlineAt ?? widget.date;
    deadlineDate = DateTime(initialDeadline.year, initialDeadline.month, initialDeadline.day);
    deadlineTime = TimeOfDay(hour: initialDeadline.hour, minute: initialDeadline.minute);
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  DateTime get _combinedDeadline => DateTime(
        deadlineDate.year,
        deadlineDate.month,
        deadlineDate.day,
        deadlineTime.hour,
        deadlineTime.minute,
      );

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final notes = Provider.of<NotesProvider>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? "Edit note" : "New note"),
        actions: [
          if (widget.isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: "Delete",
              onPressed: () => _confirmDelete(context, notes),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              SegmentedButton<NoteKind>(
                segments: const [
                  ButtonSegment(
                    value: NoteKind.note,
                    label: Text("Note"),
                    icon: Icon(Icons.sticky_note_2_outlined),
                  ),
                  ButtonSegment(
                    value: NoteKind.deadline,
                    label: Text("Deadline"),
                    icon: Icon(Icons.alarm_outlined),
                  ),
                ],
                selected: {kind},
                onSelectionChanged: (s) => setState(() => kind = s.first),
              ),
              const SizedBox(height: AppSpace.lg),
              TextFormField(
                controller: titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: kind == NoteKind.deadline ? "What's due" : "Title",
                  hintText: kind == NoteKind.deadline
                      ? "e.g. Lab report submission"
                      : "e.g. Revise chapter 4 before next class",
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? "Give it a title" : null,
              ),
              const SizedBox(height: AppSpace.lg),
              TextFormField(
                controller: descriptionController,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: "Details (optional)",
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              DropdownButtonFormField<String?>(
                initialValue: subjectId,
                decoration: const InputDecoration(labelText: "Linked subject (optional)"),
                items: [
                  const DropdownMenuItem(value: null, child: Text("General — not linked")),
                  ...timetable.subjects.map(
                    (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                  ),
                ],
                onChanged: (v) => setState(() => subjectId = v),
              ),
              if (kind == NoteKind.deadline) ...[
                const SizedBox(height: AppSpace.lg),
                Text(
                  "Due date & time",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(
                          "${deadlineDate.day}/${deadlineDate.month}/${deadlineDate.year}",
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: deadlineDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 1)),
                            lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                          );
                          if (picked != null) setState(() => deadlineDate = picked);
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 16),
                        label: Text(deadlineTime.format(context)),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: deadlineTime,
                          );
                          if (picked != null) setState(() => deadlineTime = picked);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  "You'll get a reminder 12 hours before this.",
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              FilledButton(
                onPressed: () => _save(context, notes),
                child: Text(widget.isEditing ? "Save changes" : "Add"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _save(BuildContext context, NotesProvider notes) {
    if (!_formKey.currentState!.validate()) return;

    if (widget.isEditing) {
      notes.updateNote(
        widget.note!.id,
        kind: kind,
        title: titleController.text,
        description: descriptionController.text,
        clearDescription: descriptionController.text.trim().isEmpty,
        subjectId: subjectId,
        clearSubject: subjectId == null,
        deadlineAt: kind == NoteKind.deadline ? _combinedDeadline : null,
        clearDeadline: kind != NoteKind.deadline,
      );
    } else {
      notes.addNote(
        dateKey: dateKey(widget.date),
        subjectId: subjectId,
        kind: kind,
        title: titleController.text,
        description: descriptionController.text,
        deadlineAt: kind == NoteKind.deadline ? _combinedDeadline : null,
      );
    }

    Navigator.pop(context);
  }

  void _confirmDelete(BuildContext context, NotesProvider notes) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete this note?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      notes.deleteNote(widget.note!.id);
      Navigator.pop(context);
    }
  }
}
