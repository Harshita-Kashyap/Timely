import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/timeslot.dart';
import '../models/lecture.dart';
import '../models/subject.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import 'add_subject_screen.dart';

class ManageTimetableScreen extends StatelessWidget {
  const ManageTimetableScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text("Manage Timetable")),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.lg),
        children: [
          _SectionHeader(
            title: provider.role == UserRole.teacher ? "Classes" : "Subjects",
            onAdd: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddSubjectScreen()),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          if (provider.subjects.isEmpty)
            _EmptyHint(text: "None added yet")
          else
            ...provider.subjects.map((subject) {
              final subjectLectures =
                  provider.lectures.where((l) => l.subjectId == subject.id);
              final occurrences = subjectLectures.length;
              final theoryCount = subjectLectures
                  .where((l) => l.occurrenceType == LectureType.lecture)
                  .length;
              final labCount = subjectLectures
                  .where((l) => l.occurrenceType == LectureType.lab)
                  .length;

              final String typeSummary;
              switch (subject.subjectType) {
                case SubjectType.theory:
                  typeSummary = "Theory · $occurrences×/week";
                  break;
                case SubjectType.practical:
                  typeSummary = "Practical · $occurrences×/week";
                  break;
                case SubjectType.both:
                  typeSummary = "Theory $theoryCount× · Lab $labCount×/week";
                  break;
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 10,
                    backgroundColor: AppTheme.subjectColor(subject.colorIndex),
                  ),
                  title: Text(subject.name),
                  subtitle: Text(
                    [
                      typeSummary,
                      if (subject.section != null) subject.section!,
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddSubjectScreen(subject: subject),
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: AppSpace.xl),

          _SectionHeader(
            title: "Days",
            onAdd: () => _showAddDayDialog(context, provider),
          ),
          const SizedBox(height: AppSpace.sm),
          ...provider.days.map(
            (day) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(_formatDay(day)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: provider.days.length > 1
                      ? () => provider.removeDay(day)
                      : null,
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSpace.xl),

          _SectionHeader(
            title: "Time slots",
            onAdd: () => _addSlot(context, provider),
          ),
          const SizedBox(height: AppSpace.sm),
          ...provider.slots.map(
            (TimeSlot slot) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  slot.isBreak ? Icons.free_breakfast_outlined : Icons.schedule_outlined,
                  color: slot.isBreak ? AppTheme.breakColor : null,
                ),
                title: Text(
                  slot.isBreak ? "Break" : "Class slot",
                ),
                subtitle: Text(slot.formattedTime),
                onTap: () => _editSlot(context, provider, slot),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        slot.isBreak ? Icons.free_breakfast : Icons.school_outlined,
                      ),
                      tooltip: slot.isBreak ? "Mark as class slot" : "Mark as break",
                      onPressed: () => provider.updateSlot(
                        slot.id,
                        slot.startTime,
                        slot.endTime,
                        isBreak: !slot.isBreak,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => provider.removeSlot(slot.id),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          OutlinedButton.icon(
            icon: const Icon(Icons.restaurant_outlined),
            label: const Text("Add lunch break"),
            onPressed: () => _addBreak(context, provider),
          ),
        ],
      ),
    );
  }

  /// ---------------- ADD DAY ----------------

  void _showAddDayDialog(BuildContext context, TimetableProvider provider) {
    WeekDay? selectedDay;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Add day"),
        content: DropdownButtonFormField<WeekDay>(
          hint: const Text("Select day"),
          items: WeekDay.values
              .where((d) => !provider.days.contains(d))
              .map((day) => DropdownMenuItem(
                    value: day,
                    child: Text(_formatDay(day)),
                  ))
              .toList(),
          onChanged: (value) => selectedDay = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () {
              if (selectedDay != null) provider.addDay(selectedDay!);
              Navigator.pop(context);
            },
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  /// ---------------- ADD / EDIT SLOT ----------------

  Future<void> _addSlot(BuildContext context, TimetableProvider provider) async {
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (start == null || !context.mounted) return;

    final end = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (end == null) return;

    provider.addSlot(start, end);
  }

  Future<void> _addBreak(BuildContext context, TimetableProvider provider) async {
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
    );
    if (start == null || !context.mounted) return;

    final end = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 13, minute: 0),
    );
    if (end == null) return;

    provider.addSlot(start, end, isBreak: true);
  }

  Future<void> _editSlot(
    BuildContext context,
    TimetableProvider provider,
    TimeSlot slot,
  ) async {
    final start = await showTimePicker(context: context, initialTime: slot.startTime);
    if (start == null || !context.mounted) return;

    final end = await showTimePicker(context: context, initialTime: slot.endTime);
    if (end == null) return;

    provider.updateSlot(slot.id, start, end, isBreak: slot.isBreak);
  }

  String _formatDay(WeekDay day) => day.name[0].toUpperCase() + day.name.substring(1);
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onAdd;

  const _SectionHeader({required this.title, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        IconButton.filledTonal(
          icon: const Icon(Icons.add, size: 20),
          onPressed: onAdd,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}
