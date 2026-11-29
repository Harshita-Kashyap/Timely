import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/lecture.dart';
import '../models/subject.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/cell_key.dart';
import '../utils/subject_deletion.dart';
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

  SubjectType subjectType = SubjectType.theory;

  /// Guide counts shown as sliders in step 1 and as a running counter in
  /// step 2. Purely advisory (not persisted) — same as the original
  /// single-count design, just split in two so a "Both" subject can guide
  /// theory and lab placement separately.
  int theoryTargetPerWeek = 3;
  int labTargetPerWeek = 2;
  final _formKey = GlobalKey<FormState>();

  /// Maps a `cellKey()` to the occurrence type placed there. For
  /// theory-only/practical-only subjects every value is the same (the
  /// subject's own type); only a `Both` subject has a genuine mix.
  late Map<String, LectureType> selectedCells;
  final ScrollController _pickerScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final s = widget.subject;

    nameController = TextEditingController(text: s?.name ?? '');
    sectionController = TextEditingController(text: s?.section ?? '');
    roomController = TextEditingController(text: s?.roomOrLabNo ?? '');
    subjectType = s?.subjectType ?? SubjectType.theory;

    selectedCells = {};
    if (s != null) {
      final provider = Provider.of<TimetableProvider>(context, listen: false);
      for (final lecture in provider.lectures) {
        if (lecture.subjectId == s.id) {
          selectedCells[cellKey(lecture.day, lecture.slotId)] =
              lecture.occurrenceType;
        }
      }
      final theoryCount = selectedCells.values
          .where((t) => t == LectureType.lecture)
          .length;
      final labCount =
          selectedCells.values.where((t) => t == LectureType.lab).length;
      theoryTargetPerWeek = theoryCount > 0 ? theoryCount : 3;
      labTargetPerWeek = labCount > 0 ? labCount : 2;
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
                      onPressed: selectedCells.isEmpty
                          ? null
                          : () => _save(context, provider),
                      child: Text(
                        "Save (${selectedCells.length} selected)",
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

            SegmentedButton<SubjectType>(
              segments: const [
                ButtonSegment(
                  value: SubjectType.theory,
                  label: Text("Theory"),
                  icon: Icon(Icons.menu_book_outlined),
                ),
                ButtonSegment(
                  value: SubjectType.practical,
                  label: Text("Practical"),
                  icon: Icon(Icons.science_outlined),
                ),
                ButtonSegment(
                  value: SubjectType.both,
                  label: Text("Both"),
                  icon: Icon(Icons.dashboard_customize_outlined),
                ),
              ],
              selected: {subjectType},
              onSelectionChanged: (s) => setState(() => subjectType = s.first),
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
                labelText: switch (subjectType) {
                  SubjectType.practical => "Lab number",
                  SubjectType.both => "Room / lab number (optional)",
                  SubjectType.theory => "Room number (optional)",
                },
                hintText: subjectType == SubjectType.practical
                    ? "e.g. Lab 3"
                    : "e.g. Room 204",
              ),
            ),

            const SizedBox(height: AppSpace.xl),
            Text(
              "Just a guide for the next step — you can select more or "
              "fewer cells if the real schedule is uneven.",
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            if (subjectType != SubjectType.practical)
              _TargetSlider(
                label: "Theory classes per week: $theoryTargetPerWeek",
                value: theoryTargetPerWeek,
                onChanged: (v) => setState(() => theoryTargetPerWeek = v),
              ),
            if (subjectType != SubjectType.theory)
              _TargetSlider(
                label: "Lab sessions per week: $labTargetPerWeek",
                value: labTargetPerWeek,
                onChanged: (v) => setState(() => labTargetPerWeek = v),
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
    final isBoth = subjectType == SubjectType.both;
    final theoryCount =
        selectedCells.values.where((t) => t == LectureType.lecture).length;
    final labCount = selectedCells.values.where((t) => t == LectureType.lab).length;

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
                  isBoth
                      ? "Tap each cell once for theory, twice for lab"
                      : "Tap every cell ${nameController.text.trim()} occurs in",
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
                  isBoth
                      ? 'T $theoryCount/$theoryTargetPerWeek · L $labCount/$labTargetPerWeek'
                      : '${selectedCells.length}/${subjectType == SubjectType.practical ? labTargetPerWeek : theoryTargetPerWeek}',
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
              selectedCells: selectedCells,
              editingSubjectId: widget.subject?.id,
              onCellTap: (day, slot) {
                setState(() {
                  final key = cellKey(day, slot.id);

                  if (!isBoth) {
                    final fixedType = subjectType == SubjectType.practical
                        ? LectureType.lab
                        : LectureType.lecture;
                    if (selectedCells.containsKey(key)) {
                      selectedCells.remove(key);
                    } else {
                      selectedCells[key] = fixedType;
                    }
                    return;
                  }

                  // `Both`: cycle empty -> theory -> lab -> empty so a
                  // single tap sequence can place either kind without a
                  // separate mode switch.
                  final current = selectedCells[key];
                  if (current == null) {
                    selectedCells[key] = LectureType.lecture;
                  } else if (current == LectureType.lecture) {
                    selectedCells[key] = LectureType.lab;
                  } else {
                    selectedCells.remove(key);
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
        subjectType: subjectType,
        section: sectionController.text,
        roomOrLabNo: roomController.text,
      );
      subject = widget.subject!;
    } else {
      subject = provider.createSubject(
        name: nameController.text,
        subjectType: subjectType,
        section: sectionController.text,
        roomOrLabNo: roomController.text,
      );
    }

    provider.setSubjectCells(subject.id, selectedCells);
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
      deleteSubjectEverywhere(context, provider, widget.subject!.id);
      Navigator.pop(context);
    }
  }
}

/// A labeled 1–10 slider, used twice on the details step (once for theory,
/// once for lab) when a subject is "Both".
class _TargetSlider extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  const _TargetSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Slider(
          value: value.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: '$value',
          onChanged: (v) => onChanged(v.toInt()),
        ),
      ],
    );
  }
}
