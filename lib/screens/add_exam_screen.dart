import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/exam.dart';
import '../providers/exam_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';

/// Create or edit an exam. Pass [existing] to edit.
class AddExamScreen extends StatefulWidget {
  final Exam? existing;
  final DateTime? initialDate;
  const AddExamScreen({super.key, this.existing, this.initialDate});
  @override
  State<AddExamScreen> createState() => _AddExamScreenState();
}

class _AddExamScreenState extends State<AddExamScreen> {
  late ExamType _type;
  late DateTime _date;
  String? _subjectId;
  int? _start;
  int? _end;
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _notes = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final today = DateTime.now();
    _type = e?.type ?? ExamType.midterm;
    final d = e?.date ?? widget.initialDate ?? today.add(const Duration(days: 7));
    _date = DateTime(d.year, d.month, d.day);
    _subjectId = e?.subjectId;
    _start = e?.startMinutes;
    _end = e?.endMinutes;
    _title.text = e?.title ?? '';
    _venue.text = e?.venue ?? '';
    _notes.text = e?.notes ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: DateTime(now.year + 3, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime(bool isStart) async {
    final cur = isStart ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (cur ?? 600) ~/ 60, minute: (cur ?? 600) % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() {
      if (isStart) {
        _start = minutes;
        // Sensible default: 3 hours.
        if (_end == null || _end! <= minutes) _end = minutes + 180 < 1440 ? minutes + 180 : null;
      } else {
        _end = minutes;
      }
    });
  }

  void _save() {
    if (_end != null && _start == null) {
      setState(() => _error = 'Set a start time too, or clear the end time.');
      return;
    }
    if (_start != null && _end != null && _end! <= _start!) {
      setState(() => _error = 'End time must be after the start time.');
      return;
    }
    final provider = context.read<ExamProvider>();
    final subject =
        _subjectId == null ? null : context.read<TimetableProvider>().getSubject(_subjectId!);
    final title = _title.text.trim().isEmpty
        ? (subject == null ? _type.label : '${_type.label} · ${subject.name}')
        : _title.text.trim();
    String? blank(String s) => s.trim().isEmpty ? null : s.trim();

    final existing = widget.existing;
    if (existing == null) {
      provider.addExam(
        subjectId: _subjectId,
        title: title,
        type: _type,
        date: _date,
        startMinutes: _start,
        endMinutes: _end,
        venue: _venue.text,
        notes: _notes.text,
      );
    } else {
      // Build a fresh Exam: copyWith cannot clear only the end time.
      provider.updateExam(Exam(
        id: existing.id,
        subjectId: _subjectId,
        title: title,
        type: _type,
        date: _date,
        startMinutes: _start,
        endMinutes: _start == null ? null : _end,
        venue: blank(_venue.text),
        notes: blank(_notes.text),
      ));
    }
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final existing = widget.existing!;
    final provider = context.read<ExamProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete exam?'),
        content: Text(existing.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    provider.deleteExam(existing.id);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text('Deleted "${existing.title}"'),
      action: SnackBarAction(label: 'UNDO', onPressed: () => provider.restore(existing)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subjects = context.watch<TimetableProvider>().subjects;
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit exam' : 'Add exam'),
        actions: [
          if (editing)
            IconButton(
                icon: const Icon(Icons.delete_outline), tooltip: 'Delete', onPressed: _delete),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [
            const Text('Type', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in ExamType.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            DropdownButtonFormField<String?>(
              initialValue: subjects.any((s) => s.id == _subjectId) ? _subjectId : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Subject (optional)'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('No specific subject')),
                for (final s in subjects)
                  DropdownMenuItem<String?>(
                    value: s.id,
                    child: Text(s.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _subjectId = v),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Title (optional)',
                hintText: 'e.g. Midterm 1 · Unit 1-3',
              ),
            ),
            const SizedBox(height: AppSpace.md),
            _Field(
              icon: Icons.event_outlined,
              label: 'Date',
              value: DateFormat('EEEE, d MMM yyyy').format(_date),
              onTap: _pickDate,
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    icon: Icons.schedule,
                    label: 'Starts',
                    value: _start == null ? 'Not set' : formatMinutes(_start!),
                    onTap: () => _pickTime(true),
                    onClear: _start == null
                        ? null
                        : () => setState(() {
                              _start = null;
                              _end = null;
                            }),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: _Field(
                    icon: Icons.schedule,
                    label: 'Ends',
                    value: _end == null ? 'Not set' : formatMinutes(_end!),
                    onTap: () => _pickTime(false),
                    onClear: _end == null ? null : () => setState(() => _end = null),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: _venue,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Venue / seat (optional)',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: _notes,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Syllabus / notes (optional)',
                alignLabelWithHint: true,
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: AppSpace.md),
                      child: Text(_error!, style: TextStyle(color: scheme.error)),
                    ),
            ),
            const SizedBox(height: AppSpace.xl),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: Text(editing ? 'Save changes' : 'Add exam'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const _Field({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.outline),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: TextStyle(fontSize: 11, color: scheme.outline)),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            if (onClear != null)
              InkWell(
                onTap: onClear,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.close, size: 18, color: scheme.outline),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
