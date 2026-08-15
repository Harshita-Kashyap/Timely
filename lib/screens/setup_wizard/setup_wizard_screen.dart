import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/timetable_provider.dart';
import '../../models/lecture.dart';
import '../../models/subject.dart';
import '../../theme/app_theme.dart';

class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  static const totalSteps = 5;
  int step = 0;

  UserRole? role;

  List<WeekDay> selectedDays = [
    WeekDay.monday,
    WeekDay.tuesday,
    WeekDay.wednesday,
    WeekDay.thursday,
    WeekDay.friday,
  ];

  int lecturesPerDay = 6;

  bool hasBreak = true;
  int breakAfter = 3;

  TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);
  int lectureDuration = 60;
  int breakDuration = 30;

  @override
  void initState() {
    super.initState();
    // Pre-fill from any existing provider state, so re-running the wizard
    // (the "wand" shortcut on the home screen) doesn't reset everything.
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    if (provider.isSetupComplete) {
      role = provider.role;
      selectedDays = List.of(provider.days);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Setup (${step + 1}/$totalSteps)"),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (step + 1) / totalSteps,
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              Expanded(child: _buildStep()),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (step > 0)
                    OutlinedButton(
                      onPressed: () => setState(() => step--),
                      child: const Text("Back"),
                    )
                  else
                    const SizedBox(),
                  FilledButton(
                    onPressed: _nextStep,
                    child: Text(step == totalSteps - 1 ? "Finish" : "Next"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ---------------- NAVIGATION ----------------

  void _nextStep() {
    if (step == 0 && role == null) {
      _showError("Choose whether you're a student or teacher");
      return;
    }

    if (step == 1 && selectedDays.isEmpty) {
      _showError("Select at least one day");
      return;
    }

    if (step < totalSteps - 1) {
      setState(() => step++);
    } else {
      _finishSetup();
    }
  }

  void _finishSetup() {
    final provider = Provider.of<TimetableProvider>(context, listen: false);

    selectedDays.sort((a, b) => a.index.compareTo(b.index));

    provider.generateFromWizard(
      selectedRole: role!,
      selectedDays: selectedDays,
      lecturesPerDay: lecturesPerDay,
      hasBreak: hasBreak,
      breakAfter: breakAfter,
      startTime: startTime,
      lectureDuration: lectureDuration,
      breakDuration: breakDuration,
      setupComplete: true,
    );

    Navigator.pop(context);
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  /// ---------------- STEP BUILDER ----------------

  Widget _buildStep() {
    switch (step) {
      case 0:
        return _buildRoleStep();
      case 1:
        return _buildDaysStep();
      case 2:
        return _buildLectureStep();
      case 3:
        return _buildBreakStep();
      case 4:
        return _buildTimeStep();
      default:
        return const SizedBox();
    }
  }

  /// ---------------- STEP 0: ROLE ----------------

  Widget _buildRoleStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Are you a student or a teacher?",
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          "This changes what a subject looks like — teachers can attach a "
          "section/class and room number to each subject.",
          style: TextStyle(color: Theme.of(context).colorScheme.outline),
        ),
        const SizedBox(height: AppSpace.xl),
        Row(
          children: [
            Expanded(
              child: _RoleCard(
                icon: Icons.school_outlined,
                label: "Student",
                selected: role == UserRole.student,
                onTap: () => setState(() => role = UserRole.student),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: _RoleCard(
                icon: Icons.co_present_outlined,
                label: "Teacher",
                selected: role == UserRole.teacher,
                onTap: () => setState(() => role = UserRole.teacher),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// ---------------- STEP 1: DAYS ----------------

  Widget _buildDaysStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Which days?", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpace.lg),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: WeekDay.values.map((day) {
            final isSelected = selectedDays.contains(day);
            return FilterChip(
              label: Text(_formatDay(day)),
              selected: isSelected,
              onSelected: (val) {
                setState(() {
                  if (val) {
                    selectedDays.add(day);
                  } else if (selectedDays.length > 1) {
                    selectedDays.remove(day);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  /// ---------------- STEP 2 ----------------

  Widget _buildLectureStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Classes per day: $lecturesPerDay",
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        Slider(
          value: lecturesPerDay.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          label: '$lecturesPerDay',
          onChanged: (value) => setState(() => lecturesPerDay = value.toInt()),
        ),
      ],
    );
  }

  /// ---------------- STEP 3 ----------------

  Widget _buildBreakStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Break settings", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpace.md),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text("Add a break"),
          value: hasBreak,
          onChanged: (val) => setState(() => hasBreak = val),
        ),
        if (hasBreak && lecturesPerDay > 1) ...[
          const Text("Break after class number"),
          Slider(
            value: breakAfter.clamp(1, lecturesPerDay - 1).toDouble(),
            min: 1,
            max: (lecturesPerDay - 1).toDouble(),
            divisions: lecturesPerDay - 1,
            label: '$breakAfter',
            onChanged: (val) => setState(() => breakAfter = val.toInt()),
          ),
        ],
      ],
    );
  }

  /// ---------------- STEP 4 ----------------

  Widget _buildTimeStep() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Timing", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.md),
          Card(
            child: ListTile(
              title: const Text("Start time"),
              subtitle: Text(startTime.format(context)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: startTime,
                );
                if (picked != null) setState(() => startTime = picked);
              },
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text("Class duration: $lectureDuration min"),
          Slider(
            value: lectureDuration.toDouble(),
            min: 30,
            max: 120,
            divisions: 6,
            label: '$lectureDuration min',
            onChanged: (val) => setState(() => lectureDuration = val.toInt()),
          ),
          if (hasBreak) ...[
            Text("Break duration: $breakDuration min"),
            Slider(
              value: breakDuration.toDouble(),
              min: 15,
              max: 60,
              divisions: 3,
              label: '$breakDuration min',
              onChanged: (val) => setState(() => breakDuration = val.toInt()),
            ),
          ],
        ],
      ),
    );
  }

  /// ---------------- HELPERS ----------------

  String _formatDay(WeekDay day) {
    return day.name[0].toUpperCase() + day.name.substring(1);
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected ? scheme.primary : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
