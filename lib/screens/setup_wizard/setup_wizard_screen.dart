import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/lecture.dart';
import '../../models/subject.dart';
import '../../providers/timetable_provider.dart';
import '../../theme/app_theme.dart';
import '../add_subject_screen.dart';

/// First-run setup: six short, one-question screens with a live preview of
/// the resulting day. Logic (grid generation, draft-then-finish) is unchanged;
/// only the presentation was rebuilt.
class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  // 0 role, 1 days, 2 classes/day, 3 breaks, 4 timing, 5 subjects/classes
  static const totalSteps = 6;
  static const _subjectsStepIndex = totalSteps - 1;
  int step = 0;
  bool _forward = true;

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

  /// The break position actually used (always between 1 and classes-1).
  int get _effectiveBreakAfter => breakAfter.clamp(1, math.max(1, lecturesPerDay - 1)).toInt();
  bool get _effectiveHasBreak => hasBreak && lecturesPerDay > 1;

  @override
  void initState() {
    super.initState();
    // Pre-fill from any existing provider state, so re-running the wizard
    // doesn't reset everything.
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    if (provider.isSetupComplete) {
      role = provider.role;
      selectedDays = List.of(provider.days);
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meta = _meta();
    final isLast = step == totalSteps - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.lg, 0),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: step > 0
                        ? IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: 'Back',
                            onPressed: () => _go(-1),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        for (var i = 0; i < totalSteps; i++)
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i <= step ? scheme.primary : scheme.outlineVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Text('${step + 1}/$totalSteps',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: scheme.outline)),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: Offset(_forward ? 0.06 : -0.06, 0), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: SingleChildScrollView(
                  key: ValueKey(step),
                  padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(meta.icon, color: scheme.primary, size: 28),
                      ),
                      const SizedBox(height: AppSpace.lg),
                      Text(meta.title,
                          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15)),
                      const SizedBox(height: AppSpace.sm),
                      Text(meta.subtitle, style: TextStyle(fontSize: 15, height: 1.4, color: scheme.outline)),
                      const SizedBox(height: AppSpace.xl),
                      _buildStep(),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.lg),
              child: FilledButton(
                onPressed: _nextStep,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(isLast ? 'Finish setup' : 'Continue',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Icon(isLast ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ({IconData icon, String title, String subtitle}) _meta() {
    final teacher = role == UserRole.teacher;
    switch (step) {
      case 0:
        return (
          icon: Icons.waving_hand_outlined,
          title: 'Welcome to Timely',
          subtitle: "Let's build your timetable in about a minute. First, who is it for?",
        );
      case 1:
        return (
          icon: Icons.calendar_month_outlined,
          title: 'Which days do you have classes?',
          subtitle: 'Tap to switch days on or off. You can change this any time.',
        );
      case 2:
        return (
          icon: Icons.view_agenda_outlined,
          title: 'How many classes in a day?',
          subtitle: 'Count your busiest day. Free periods are easy to leave empty.',
        );
      case 3:
        return (
          icon: Icons.free_breakfast_outlined,
          title: 'Is there a break?',
          subtitle: 'A lunch or tea break shows up as its own row in your day.',
        );
      case 4:
        return (
          icon: Icons.schedule_outlined,
          title: 'When does the day run?',
          subtitle: "Set the start and lengths. The preview below is exactly what you'll get.",
        );
      default:
        return (
          icon: teacher ? Icons.co_present_outlined : Icons.menu_book_outlined,
          title: teacher ? 'Add your classes' : 'Add your subjects',
          subtitle: 'Create each one and place it on the timetable. You can skip this and add more later.',
        );
    }
  }

  // ----------------------------------------------------------- navigation

  void _go(int delta) {
    setState(() {
      _forward = delta > 0;
      step += delta;
    });
  }

  void _nextStep() {
    if (step == 0 && role == null) {
      _showError("Choose whether you're a student or a teacher");
      return;
    }

    if (step == 1 && selectedDays.isEmpty) {
      _showError('Select at least one day');
      return;
    }

    if (step < totalSteps - 1) {
      if (step == _subjectsStepIndex - 1) {
        // The subjects step needs a real grid to place things onto, so build a
        // draft now. `complete: false` means quitting mid-wizard re-opens the
        // wizard next launch instead of treating the draft as finished.
        _generateGrid(complete: false);
      }
      _go(1);
    } else {
      _finishSetup();
    }
  }

  void _finishSetup() {
    // Regenerate in case the user went Back and changed days/timing.
    _generateGrid(complete: true);
    Navigator.pop(context);
  }

  void _generateGrid({required bool complete}) {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    selectedDays.sort((a, b) => a.index.compareTo(b.index));
    provider.generateFromWizard(
      selectedRole: role!,
      selectedDays: selectedDays,
      lecturesPerDay: lecturesPerDay,
      hasBreak: _effectiveHasBreak,
      breakAfter: _effectiveBreakAfter,
      startTime: startTime,
      lectureDuration: lectureDuration,
      breakDuration: breakDuration,
      setupComplete: complete,
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------------------------------------------------------------- steps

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
      case 5:
        return _buildSubjectsStep();
      default:
        return const SizedBox();
    }
  }

  Widget _buildRoleStep() {
    return Column(
      children: [
        _RoleCard(
          icon: Icons.school_outlined,
          label: 'Student',
          description: 'Track attendance, exams and deadlines. CRs get class tools too.',
          selected: role == UserRole.student,
          onTap: () => setState(() => role = UserRole.student),
        ),
        const SizedBox(height: AppSpace.md),
        _RoleCard(
          icon: Icons.co_present_outlined,
          label: 'Teacher',
          description: 'Manage classes with section and room, a class register and lesson plans.',
          selected: role == UserRole.teacher,
          onTap: () => setState(() => role = UserRole.teacher),
        ),
      ],
    );
  }

  static const _dayShort = {
    WeekDay.monday: 'Mon',
    WeekDay.tuesday: 'Tue',
    WeekDay.wednesday: 'Wed',
    WeekDay.thursday: 'Thu',
    WeekDay.friday: 'Fri',
    WeekDay.saturday: 'Sat',
    WeekDay.sunday: 'Sun',
  };

  Widget _buildDaysStep() {
    void preset(List<WeekDay> days) => setState(() => selectedDays = List.of(days));
    const week = WeekDay.values;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(label: const Text('Mon–Fri'), onPressed: () => preset(week.take(5).toList())),
            ActionChip(label: const Text('Mon–Sat'), onPressed: () => preset(week.take(6).toList())),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: week.map((day) {
            final on = selectedDays.contains(day);
            return FilterChip(
              showCheckmark: false,
              label: SizedBox(
                width: 44,
                child: Text(_dayShort[day] ?? day.name, textAlign: TextAlign.center),
              ),
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              padding: const EdgeInsets.symmetric(vertical: 10),
              selected: on,
              onSelected: (val) => setState(() {
                if (val) {
                  selectedDays.add(day);
                } else if (selectedDays.length > 1) {
                  selectedDays.remove(day);
                }
              }),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLectureStep() {
    return Center(
      child: _Stepper(
        value: lecturesPerDay,
        min: 1,
        max: 10,
        unit: lecturesPerDay == 1 ? 'class' : 'classes',
        onChanged: (v) => setState(() => lecturesPerDay = v),
      ),
    );
  }

  Widget _buildBreakStep() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: SwitchListTile(
            title: const Text('Add a break', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: lecturesPerDay > 1 ? null : const Text('Needs at least 2 classes'),
            value: _effectiveHasBreak,
            onChanged: lecturesPerDay > 1 ? (v) => setState(() => hasBreak = v) : null,
          ),
        ),
        if (_effectiveHasBreak) ...[
          const SizedBox(height: AppSpace.xl),
          Text('Break comes after class number', style: TextStyle(fontWeight: FontWeight.w600, color: scheme.outline)),
          const SizedBox(height: AppSpace.md),
          Center(
            child: _Stepper(
              value: _effectiveBreakAfter,
              min: 1,
              max: lecturesPerDay - 1,
              unit: '',
              onChanged: (v) => setState(() => breakAfter = v),
            ),
          ),
        ],
      ],
    );
  }

  /// Mirrors TimetableProvider.generateFromWizard so the preview is exact.
  List<({TimeOfDay start, TimeOfDay end, bool isBreak, int? number})> _previewRows() {
    final rows = <({TimeOfDay start, TimeOfDay end, bool isBreak, int? number})>[];
    var cur = startTime.hour * 60 + startTime.minute;
    TimeOfDay at(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);
    for (var i = 1; i <= lecturesPerDay; i++) {
      final end = cur + lectureDuration;
      if (end >= 24 * 60) break;
      rows.add((start: at(cur), end: at(end), isBreak: false, number: i));
      cur = end;
      if (_effectiveHasBreak && i == _effectiveBreakAfter) {
        final bEnd = cur + breakDuration;
        if (bEnd >= 24 * 60) break;
        rows.add((start: at(cur), end: at(bEnd), isBreak: true, number: null));
        cur = bEnd;
      }
    }
    return rows;
  }

  Widget _buildTimeStep() {
    final scheme = Theme.of(context).colorScheme;
    final rows = _previewRows();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: ListTile(
            leading: Icon(Icons.wb_sunny_outlined, color: scheme.primary),
            title: const Text('First class starts', style: TextStyle(fontWeight: FontWeight.w600)),
            trailing: Text(startTime.format(context),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: scheme.primary)),
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: startTime);
              if (picked != null) setState(() => startTime = picked);
            },
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Row(
          children: [
            const Expanded(child: Text('Each class', style: TextStyle(fontWeight: FontWeight.w600))),
            _Stepper(
              compact: true,
              value: lectureDuration,
              min: 30,
              max: 120,
              step: 5,
              unit: 'min',
              onChanged: (v) => setState(() => lectureDuration = v),
            ),
          ],
        ),
        if (_effectiveHasBreak) ...[
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              const Expanded(child: Text('Break', style: TextStyle(fontWeight: FontWeight.w600))),
              _Stepper(
                compact: true,
                value: breakDuration,
                min: 10,
                max: 90,
                step: 5,
                unit: 'min',
                onChanged: (v) => setState(() => breakDuration = v),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpace.xl),
        Text('YOUR DAY',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: scheme.outline)),
        const SizedBox(height: AppSpace.sm),
        if (rows.length < lecturesPerDay + (_effectiveHasBreak ? 1 : 0))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: Text('Some classes would run past midnight, so they are left out.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.warning)),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
            child: Column(
              children: [
                for (final r in rows)
                  ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    leading: Container(
                      width: 4,
                      height: 28,
                      decoration: BoxDecoration(
                        color: r.isBreak ? AppTheme.breakColor : scheme.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    title: Text(r.isBreak ? 'Break' : 'Class ${r.number}',
                        style: TextStyle(fontWeight: FontWeight.w600, color: r.isBreak ? AppTheme.breakColor : null)),
                    trailing: Text('${r.start.format(context)} – ${r.end.format(context)}',
                        style: TextStyle(color: scheme.outline, fontWeight: FontWeight.w500)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectsStep() {
    // Watches the provider so the list refreshes as soon as AddSubjectScreen
    // pops back after saving.
    final provider = context.watch<TimetableProvider>();
    final scheme = Theme.of(context).colorScheme;
    final isTeacher = role == UserRole.teacher;
    final subjects = provider.subjects;
    final noun = isTeacher ? 'class' : 'subject';

    void openAdd([Subject? subject]) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => subject == null ? const AddSubjectScreen() : AddSubjectScreen(subject: subject)),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SemesterStartDateRow(provider: provider),
        const SizedBox(height: AppSpace.lg),
        if (subjects.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xl, horizontal: AppSpace.lg),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Icon(Icons.add_circle_outline, size: 40, color: scheme.primary),
                const SizedBox(height: AppSpace.sm),
                Text('No ${noun}s yet', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 4),
                Text('Add your first $noun below.', style: TextStyle(color: scheme.outline)),
              ],
            ),
          )
        else
          for (final s in subjects)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Card(
                child: ListTile(
                  leading: Container(
                    width: 6,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.subjectColor(s.colorIndex),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([
                    '${provider.lectures.where((l) => l.subjectId == s.id).length}×/week',
                    if (s.section != null) s.section!,
                  ].join(' · ')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openAdd(s),
                ),
              ),
            ),
        const SizedBox(height: AppSpace.md),
        FilledButton.tonalIcon(
          onPressed: openAdd,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.add),
          label: Text(isTeacher ? 'Add a class' : 'Add a subject'),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  final int value, min, max, step;
  final String unit;
  final bool compact;
  final ValueChanged<int> onChanged;

  const _Stepper({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
    this.step = 1,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final big = !compact;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          iconSize: big ? 28 : 20,
          tooltip: 'Less',
          onPressed: value - step >= min ? () => onChanged(value - step) : null,
          icon: const Icon(Icons.remove),
        ),
        Container(
          constraints: BoxConstraints(minWidth: big ? 110 : 76),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$value',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: big ? 52 : 20, fontWeight: FontWeight.w800, color: scheme.primary, height: 1.1)),
              if (unit.isNotEmpty)
                Text(unit, style: TextStyle(fontSize: big ? 14 : 11.5, color: scheme.outline)),
            ],
          ),
        ),
        IconButton.filledTonal(
          iconSize: big ? 28 : 20,
          tooltip: 'More',
          onPressed: value + step <= max ? () => onChanged(value + step) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: selected ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 28, color: selected ? scheme.onPrimary : scheme.onSurfaceVariant),
            ),
            const SizedBox(width: AppSpace.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(description, style: TextStyle(fontSize: 13.5, height: 1.35, color: scheme.outline)),
                ],
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: selected ? 1 : 0,
              child: Icon(Icons.check_circle_rounded, color: scheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional field on the subjects step: when set, bounds the date picker
/// on the attendance screen so people can't browse to dates before the
/// timetable existed. Purely informational for the semester's start — it
/// doesn't create any records, since entries are derived from the
/// recurring weekly schedule for any date on demand rather than needing
/// to be pre-generated.
class _SemesterStartDateRow extends StatelessWidget {
  final TimetableProvider provider;
  const _SemesterStartDateRow({required this.provider});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = provider.semesterStartDate;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime.now().subtract(const Duration(days: 365 * 3)),
          lastDate: DateTime.now().add(const Duration(days: 30)),
          helpText: "When does your semester start?",
        );
        if (picked != null) provider.setSemesterStartDate(picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.event_outlined, size: 20, color: scheme.outline),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Semester start date (optional)",
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  Text(
                    date == null
                        ? "Not set — attendance history won't be bounded"
                        : "${date.day}/${date.month}/${date.year}",
                    style: TextStyle(fontSize: 12, color: scheme.outline),
                  ),
                ],
              ),
            ),
            if (date != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => provider.setSemesterStartDate(null),
                tooltip: "Clear",
              )
            else
              Icon(Icons.chevron_right, color: scheme.outline),
          ],
        ),
      ),
    );
  }
}
