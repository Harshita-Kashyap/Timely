import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/timetable_provider.dart';
import '../screens/add_subject_screen.dart';
import '../theme/app_theme.dart';

/// Bottom sheet shown when tapping a grid cell in normal (non-selection)
/// mode. What it offers depends on whether the cell already has a subject:
///
/// - Empty cell: quick-assign any existing subject, or create a new one.
/// - Occupied cell: edit the subject, remove just this occurrence, or
///   delete the subject everywhere.
void showCellActionSheet({
  required BuildContext context,
  required TimetableProvider provider,
  required WeekDay day,
  required TimeSlot slot,
}) {
  final subject = provider.getSubjectAt(day, slot.id);

  showModalBottomSheet(
    context: context,
    builder: (sheetContext) {
      if (subject == null) {
        final otherSubjects = provider.subjects;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_shortDay(day)} · ${slot.formattedTime}',
                  style: TextStyle(
                    color: Theme.of(sheetContext).colorScheme.outline,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Empty slot",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpace.md),
                if (otherSubjects.isNotEmpty) ...[
                  Text(
                    "Assign an existing subject",
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(sheetContext).colorScheme.outline,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: otherSubjects.map((s) {
                      return ActionChip(
                        avatar: CircleAvatar(
                          radius: 6,
                          backgroundColor: AppTheme.subjectColor(s.colorIndex),
                        ),
                        label: Text(s.name),
                        onPressed: () {
                          provider.assignSubject(day, slot.id, s.id);
                          Navigator.pop(sheetContext);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpace.lg),
                ],
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text("Create new subject"),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddSubjectScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      }

      // Occupied cell.
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 6,
                    backgroundColor: AppTheme.subjectColor(subject.colorIndex),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      subject.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (subject.section != null || subject.roomOrLabNo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 18),
                  child: Text(
                    [subject.section, subject.roomOrLabNo]
                        .whereType<String>()
                        .join(' · '),
                    style: TextStyle(
                      color: Theme.of(sheetContext).colorScheme.outline,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.lg),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit_outlined),
                title: const Text("Edit subject"),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AddSubjectScreen(subject: subject),
                    ),
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text("Remove from this slot only"),
                onTap: () {
                  provider.clearCell(day, slot.id);
                  Navigator.pop(sheetContext);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  "Delete subject everywhere",
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  final confirmed = await showDialog<bool>(
                    context: sheetContext,
                    builder: (_) => AlertDialog(
                      title: const Text("Delete subject?"),
                      content: Text(
                        'This removes "${subject.name}" from every slot it\'s in.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, false),
                          child: const Text("Cancel"),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, true),
                          child: const Text(
                            "Delete",
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    provider.deleteSubject(subject.id);
                    Provider.of<AttendanceProvider>(context, listen: false)
                        .purgeSubject(subject.id);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _shortDay(WeekDay day) => day.name.substring(0, 3).toUpperCase();
