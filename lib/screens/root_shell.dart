import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/subject.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/timetable_provider.dart';
import '../utils/date_key.dart';
import 'add_exam_screen.dart';
import 'add_subject_screen.dart';
import 'attendance_screen.dart';
import 'attendance_tab.dart';
import '../providers/settings_provider.dart';
import 'backup_screen.dart';
import 'settings_screen.dart';
import 'cr/cr_tools_screen.dart';
import 'erp_check_screen.dart';
import 'calendar_tab.dart';
import 'exams_screen.dart';
import 'home_tab.dart';
import 'manage_timetable_screen.dart';
import 'setup_wizard/setup_wizard_screen.dart';
import 'syllabus_screen.dart';
import 'timetable_screen.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tabIndex = 0;
  bool _hasNavigatedToWizard = false;
  DateTime _calendarSelectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleInitialSetup());
  }

  void _handleInitialSetup() async {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    if (!provider.isLoaded) {
      await Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 20));
        return !provider.isLoaded;
      });
    }
    if (!mounted) return;
    if (!provider.isSetupComplete && !_hasNavigatedToWizard) {
      _hasNavigatedToWizard = true;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SetupWizardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();
    final isStudent = provider.role == UserRole.student;
    // Exams is a student tab; clamp if the role changed (re-run setup).
    final tabCount = isStudent ? 4 : 3;
    if (_tabIndex >= tabCount) _tabIndex = 0;

    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(_titleFor(_tabIndex), key: ValueKey(_tabIndex)),
        ),
        actions: _actionsFor(context, _tabIndex, provider),
      ),
      floatingActionButton: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim,
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: KeyedSubtree(
          key: ValueKey(_tabIndex),
          child: _fabFor(context, _tabIndex, provider),
        ),
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          HomeTab(onOpenAttendanceTab: () => setState(() => _tabIndex = 2)),
          CalendarTab(
            onSelectedDayChanged: (day) => setState(() => _calendarSelectedDay = day),
          ),
          const AttendanceTab(),
          if (isStudent) const ExamsView(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Calendar'),
          const NavigationDestination(icon: Icon(Icons.fact_check_outlined), label: 'Attendance'),
          if (isStudent)
            const NavigationDestination(icon: Icon(Icons.assignment_outlined), label: 'Exams'),
        ],
      ),
    );
  }

  String _titleFor(int index) {
    switch (index) {
      case 1:
        return 'Timely · Calendar';
      case 2:
        return 'Timely · Attendance';
      case 3:
        return 'Timely · Exams';
      default:
        return 'Timely';
    }
  }

  Future<void> _confirmRerunSetup() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Re-run setup?'),
        content: const Text(
          'This rebuilds your time slots and clears every cell of the timetable grid. '
          'Your subjects, attendance, notes and exams are kept.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continue')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SetupWizardScreen()),
    );
  }

  List<Widget> _actionsFor(BuildContext context, int index, TimetableProvider provider) {
    switch (index) {
      case 1:
      case 3:
        return [];
      case 2:
        return [
          IconButton(
            icon: const Icon(Icons.compare_arrows),
            tooltip: 'Check with ERP',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ErpCheckScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Attendance target',
            onPressed: () => pickAttendanceTarget(
              context,
              Provider.of<AttendanceProvider>(context, listen: false),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Reminder time',
            onPressed: () => pickAttendanceReminderTime(
              context,
              Provider.of<AttendanceProvider>(context, listen: false),
            ),
          ),
        ];
      default:
        return [
          IconButton(
            icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: Theme.of(context).brightness == Brightness.dark ? 'Light mode' : 'Dark mode',
            onPressed: () => context.read<SettingsProvider>().setThemeMode(
                Theme.of(context).brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              if (value == 'manage') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageTimetableScreen()));
              } else if (value == 'timetable') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const TimetableScreen()));
              } else if (value == 'syllabus') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SyllabusScreen()));
              } else if (value == 'cr') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CrToolsScreen()));
              } else if (value == 'settings') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              } else if (value == 'backup') {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen()));
              } else if (value == 'wizard') {
                await _confirmRerunSetup();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'timetable',
                child: ListTile(
                  leading: Icon(Icons.calendar_view_week_outlined),
                  title: Text('View full timetable'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'manage',
                child: ListTile(
                  leading: Icon(Icons.tune_outlined),
                  title: Text('Manage timetable'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (provider.role == UserRole.teacher)
                const PopupMenuItem(
                  value: 'syllabus',
                  child: ListTile(
                    leading: Icon(Icons.checklist_outlined),
                    title: Text('Lesson plan'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              PopupMenuItem(
                  value: 'cr',
                  child: ListTile(
                    leading: const Icon(Icons.how_to_reg_outlined),
                    title: Text(provider.role == UserRole.teacher ? 'Class register' : 'CR tools'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Settings'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'backup',
                child: ListTile(
                  leading: Icon(Icons.backup_outlined),
                  title: Text('Backup & restore'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'wizard',
                child: ListTile(
                  leading: Icon(Icons.auto_fix_high_outlined),
                  title: Text('Re-run setup'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ];
    }
  }

  Widget _fabFor(BuildContext context, int index, TimetableProvider provider) {
    switch (index) {
      case 1:
        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => _showMarkHolidaySheet(context),
          icon: const Icon(Icons.beach_access_outlined),
          label: const Text('Mark holiday'),
        );
      case 2:
        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const AttendanceScreen())),
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Mark today'),
        );
      case 3:
        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const AddExamScreen())),
          icon: const Icon(Icons.add),
          label: const Text('Add exam'),
        );
      default:
        return FloatingActionButton.extended(
          heroTag: null,
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const AddSubjectScreen())),
          icon: const Icon(Icons.add),
          label: Text(provider.role == UserRole.teacher ? 'Add class' : 'Add subject'),
        );
    }
  }

  /// Marking a day as a holiday removes any attendance already recorded for
  /// it (a holiday has no classes); ask first if there is something to lose.
  Future<bool> _confirmHolidayClears(List<String> keys) async {
    final attendance = Provider.of<AttendanceProvider>(context, listen: false);
    final withData = keys.where((k) => attendance.recordsForDate(k).isNotEmpty).length;
    if (withData == 0) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Attendance already marked'),
        content: Text(
          '$withData of these ${keys.length == 1 ? 'day has' : 'days have'} attendance recorded. '
          'Marking a holiday removes it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Mark holiday')),
        ],
      ),
    );
    return ok == true;
  }

  void _showMarkHolidaySheet(BuildContext context) {
    final holidays = Provider.of<HolidayProvider>(context, listen: false);
    final attendance = Provider.of<AttendanceProvider>(context, listen: false);
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Mark as holiday',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.today_outlined),
                  title: const Text('This day'),
                  subtitle: Text(
                    '${_calendarSelectedDay.day}/${_calendarSelectedDay.month}/${_calendarSelectedDay.year}',
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final keys = [dateKey(_calendarSelectedDay)];
                    if (!await _confirmHolidayClears(keys)) return;
                    if (!context.mounted) return;
                    final label = await _promptLabel(context);
                    if (label == _cancelled) return;
                    holidays.markDay(_calendarSelectedDay, label: label);
                    attendance.clearDates(keys);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range_outlined),
                  title: const Text('A date range'),
                  subtitle: const Text('e.g. a week-long break'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(const Duration(days: 365)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDateRange: DateTimeRange(
                        start: _calendarSelectedDay,
                        end: _calendarSelectedDay.add(const Duration(days: 1)),
                      ),
                    );
                    if (range == null || !context.mounted) return;
                    final keys = HolidayProvider.keysBetween(range.start, range.end);
                    if (!await _confirmHolidayClears(keys)) return;
                    if (!context.mounted) return;
                    final label = await _promptLabel(context);
                    if (label == _cancelled) return;
                    holidays.markRange(range.start, range.end, label: label);
                    attendance.clearDates(keys);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static const _cancelled = '\u0000cancelled';

  Future<String?> _promptLabel(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reason (optional)'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Diwali, semester break'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, _cancelled),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    return result ?? _cancelled;
  }
}
