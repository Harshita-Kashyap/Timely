import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/lecture.dart';
import '../models/subject.dart';
import '../providers/attendance_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/cell_key.dart';
import '../widgets/timetable_grid.dart';

/// Two-step "subject-first" flow:
///
///  1. Describe the subject (name, type, and — for teachers — section +
///     room/lab number), plus how many classes/week as a target count.
///  2. Tap the cells on the grid where it occurs. A running counter shows
///     progress against the target; saving is allowed at any count (the
///     target is a guide, not a hard constraint — schedules have
///     exceptions).
///
/// Passing an existing [subject] switches this into edit mode: the form is
/// pre-filled and the cell picker starts with that subject's current cells
/// already selected.
class AddSubjectScreen extends StatefulWidget {
  final Subject? subject;

  const AddSubjectScreen({super.key, this.subject});

  bool get isEditing => subject != null;

  @override
  State<AddSubjectScreen> createState() => _AddSubjectScreenState();
}

class _AddSubjectScreenState extends State<AddSubjectScreen> {
  int step = 0; // 0 = details, 1 = cell picker

  late final TextEditingController nameController;
  late final TextEditingController sectionController;
  late final TextEditingController roomController;

  LectureType type = LectureType.lecture;
  int targetPerWeek = 3;
  final _formKey = GlobalKey<FormState>();

  late Set<String> selectedKeys;
  final ScrollController _pickerScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final s = widget.subject;

    nameController = TextEditingController(text: s?.name ?? '');
    sectionController = TextEditingController(text: s?.section ?? '');
    roomController = TextEditingController(text: s?.roomOrLabNo ?? '');
    type = s?.type ?? LectureType.lecture;

    selectedKeys = {};
    if (s != null) {
      final provider = Provider.of<TimetableProvider>(context, listen: false);
      for (final lecture in provider.lectures) {
        if (lecture.subjectId == s.id) {
          selectedKeys.add(cellKey(lecture.day, lecture.slotId));
        }
      }
      targetPerWeek = selectedKeys.isEmpty ? 3 : selectedKeys.length;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    sectionController.dispose();
    roomController.dispose();
    _pickerScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();
    final isTeacher = provider.role == UserRole.teacher;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? "Edit subject" : "New subject"),
        actions: [
          if (widget.isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: "Delete subject",
              onPressed: () => _confirmDelete(context, provider),
            ),
        ],
      ),
      body: SafeArea(
        child: step == 0
            ? _buildDetailsStep(context, isTeacher)
            : _buildPickerStep(context, provider),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppSpace.lg),
        child: step == 0
            ? FilledButton(
                onPressed: _goToPicker,
                child: const Text("Next: choose classes"),
              )
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => step = 0),
                      child: const Text("Back"),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: selectedKeys.isEmpty
                          ? null
                          : () => _save(context, provider),
                      child: Text(
                        "Save (${selectedKeys.length} selected)",
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// ---------------- STEP 1: DETAILS ----------------

  Widget _buildDetailsStep(BuildContext context, bool isTeacher) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: "Subject name",
                hintText: "e.g. Data Structures",
              ),
              validator: (value) =>
                  (value == null || value.trim().isEmpty)
                      ? "Subject name is required"
                      : null,
            ),
            const SizedBox(height: AppSpace.lg),

            SegmentedButton<LectureType>(
              segments: const [
                ButtonSegment(
                  value: LectureType.lecture,
                  label: Text("Lecture"),
                  icon: Icon(Icons.menu_book_outlined),
                ),
                ButtonSegment(
                  value: LectureType.lab,
                  label: Text("Lab"),
                  icon: Icon(Icons.science_outlined),
                ),
              ],
              selected: {type},
              onSelectionChanged: (s) => setState(() => type = s.first),
            ),

            if (isTeacher) ...[
              const SizedBox(height: AppSpace.lg),
              TextFormField(
                controller: sectionController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: "Class / section",
                  hintText: "e.g. 3rd Year CSE - B",
                ),
              ),
            ],

            const SizedBox(height: AppSpace.lg),
            TextFormField(
              controller: roomController,
              decoration: InputDecoration(
                labelText: type == LectureType.lab
                    ? "Lab number"
                    : "Room number (optional)",
                hintText: type == LectureType.lab ? "e.g. Lab 3" : "e.g. Room 204",
              ),
            ),

            const SizedBox(height: AppSpace.xl),
            Text(
              "Classes per week: $targetPerWeek",
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              "Just a guide for the next step — you can select more or "
              "fewer cells if the real schedule is uneven.",
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            Slider(
              value: targetPerWeek.toDouble(),
              min: 1,
              max: 10,
              divisions: 9,
              label: '$targetPerWeek',
              onChanged: (v) => setState(() => targetPerWeek = v.toInt()),
            ),
          ],
        ),
      ),
    );
  }

  void _goToPicker() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => step = 1);
  }

  /// ---------------- STEP 2: CELL PICKER ----------------

  Widget _buildPickerStep(BuildContext context, TimetableProvider provider) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  "Tap every cell ${nameController.text.trim()} occurs in",
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${selectedKeys.length}/$targetPerWeek',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: TimetableGrid(
              provider: provider,
              verticalController: _pickerScrollController,
              selectedKeys: selectedKeys,
              editingSubjectId: widget.subject?.id,
              onCellTap: (day, slot) {
                setState(() {
                  final key = cellKey(day, slot.id);
                  if (selectedKeys.contains(key)) {
                    selectedKeys.remove(key);
                  } else {
                    selectedKeys.add(key);
                  }
                });
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    );
  }

  /// ---------------- SAVE / DELETE ----------------

  void _save(BuildContext context, TimetableProvider provider) {
    final Subject subject;

    if (widget.isEditing) {
      provider.updateSubject(
        widget.subject!.id,
        name: nameController.text,
        type: type,
        section: sectionController.text,
        roomOrLabNo: roomController.text,
      );
      subject = widget.subject!;
    } else {
      subject = provider.createSubject(
        name: nameController.text,
        type: type,
        section: sectionController.text,
        roomOrLabNo: roomController.text,
      );
    }

    provider.setSubjectCells(subject.id, selectedKeys);
    Navigator.pop(context);
  }

  void _confirmDelete(BuildContext context, TimetableProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Delete subject?"),
        content: Text(
          'This removes "${widget.subject!.name}" from every slot it\'s in.',
        ),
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
      provider.deleteSubject(widget.subject!.id);
      Provider.of<AttendanceProvider>(context, listen: false)
          .purgeSubject(widget.subject!.id);
      Navigator.pop(context);
    }
  }
}
