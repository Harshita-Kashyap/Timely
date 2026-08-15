import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/timetable_provider.dart';
import '../models/subject.dart';
import 'add_subject_screen.dart';
import 'attendance_screen.dart';
import 'attendance_tab.dart';
import 'calendar_tab.dart';
import 'home_tab.dart';
import 'manage_timetable_screen.dart';
import 'setup_wizard/setup_wizard_screen.dart';

/// The app's single top-level Scaffold. Owns the bottom navigation and
/// swaps between three tab bodies (Home/Calendar/Attendance) via
/// IndexedStack, which — unlike rebuilding a new widget per tap — keeps
/// each tab's scroll position and internal state alive when you switch
/// away and back.
///
/// Less-frequent actions (manage timetable, re-run setup, theme toggle,
/// reminder time, mark holiday) live in per-tab AppBar actions/FABs rather
/// than competing for space in one crowded always-visible app bar.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tabIndex = 0;
  final ScrollController _verticalController = ScrollController();
  bool _hasNavigatedToWizard = false;

  DateTime _calendarSelectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleInitialSetup();
    });
  }

  void _handleInitialSetup() async {
    final provider = Provider.of<TimetableProvider>(context, listen: false);

    if (!provider.isLoaded) {
      await Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 20));
        return !provider.isLoaded;
      });
    }

    if (!provider.isSetupComplete && !_hasNavigatedToWizard) {
      _hasNavigatedToWizard = true;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SetupWizardScreen()),
      );
      _scrollToCurrentSlot();
    } else {
      _scrollToCurrentSlot();
    }
  }

  void _scrollToCurrentSlot() {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    final currentSlot = provider.getCurrentSlot();
    if (currentSlot == null) return;

    final slotIndex = provider.slots.indexWhere((s) => s.id == currentSlot.id);
    if (slotIndex == -1 || !_verticalController.hasClients) return;

    const rowHeight = 78.0;
    _verticalController.animateTo(
      slotIndex * rowHeight,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _verticalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_titleFor(_tabIndex)),
        actions: _actionsFor(context, _tabIndex, provider),
      ),
      floatingActionButton: _fabFor(context, _tabIndex, provider),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          HomeTab(
            verticalController: _verticalController,
            onOpenAttendanceTab: () => setState(() => _tabIndex = 2),
          ),
          CalendarTab(
            onSelectedDayChanged: (day) => setState(() => _calendarSelectedDay = day),
          ),
          const AttendanceTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: "Grid"),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: "Calendar"),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), label: "Attendance"),
        ],
      ),
    );
  }

  String _titleFor(int index) {
    switch (index) {
      case 1:
        return "Calendar";
      case 2:
        return "Attendance";
      default:
        return "Timely";
    }
  }

  List<Widget> _actionsFor(BuildContext context, int index, TimetableProvider provider) {
    switch (index) {
      case 1: // Calendar
        return [];
      case 2: // Attendance
        return [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: "Reminder time",
            onPressed: () => pickAttendanceReminderTime(
              context,
              Provider.of<AttendanceProvider>(context, listen: false),
            ),
          ),
        ];
      default: // Home
        return [
          IconButton(
            icon: Icon(
              provider.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: provider.isDarkMode ? "Light mode" : "Dark mode",
            onPressed: provider.toggleTheme,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              if (value == 'manage') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ManageTimetableScreen()),
                );
              } else if (value == 'wizard') {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SetupWizardScreen()),
                );
                _scrollToCurrentSlot();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'manage',
                child: ListTile(
                  leading: Icon(Icons.tune_outlined),
                  title: Text("Manage timetable"),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'wizard',
                child: ListTile(
                  leading: Icon(Icons.auto_fix_high_outlined),
                  title: Text("Re-run setup"),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ];
    }
  }

  Widget? _fabFor(BuildContext context, int index, TimetableProvider provider) {
    switch (index) {
      case 1: // Calendar
        return FloatingActionButton.extended(
          onPressed: () => _showMarkHolidaySheet(context),
          icon: const Icon(Icons.beach_access_outlined),
          label: const Text("Mark holiday"),
        );
      case 2: // Attendance
        return FloatingActionButton.extended(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AttendanceScreen()),
          ),
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text("Mark today"),
        );
      default: // Home
        return FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddSubjectScreen()),
            );
          },
          icon: const Icon(Icons.add),
          label: Text(provider.role == UserRole.teacher ? "Add class" : "Add subject"),
        );
    }
  }

  /// Bottom sheet offering "this day" (the day currently selected on the
  /// Calendar tab) or "a date range", each with an optional label.
  void _showMarkHolidaySheet(BuildContext context) {
    final holidays = Provider.of<HolidayProvider>(context, listen: false);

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
                const Text(
                  "Mark as holiday",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.today_outlined),
                  title: const Text("This day"),
                  subtitle: Text(
                    "${_calendarSelectedDay.day}/${_calendarSelectedDay.month}/${_calendarSelectedDay.year}",
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final label = await _promptLabel(context);
                    if (label == _cancelled) return;
                    holidays.markDay(_calendarSelectedDay, label: label);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range_outlined),
                  title: const Text("A date range"),
                  subtitle: const Text("e.g. a week-long break"),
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
                    if (range == null) return;
                    if (!context.mounted) return;
                    final label = await _promptLabel(context);
                    if (label == _cancelled) return;
                    holidays.markRange(range.start, range.end, label: label);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Distinguishes "user cancelled" from "user left it blank" so a
  /// cancelled dialog doesn't still mark the holiday with no label.
  static const _cancelled = '\u0000cancelled';

  Future<String?> _promptLabel(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Reason (optional)"),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: "e.g. Diwali, semester break"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, _cancelled),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text("Save"),
          ),
        ],
      ),
    );
    return result ?? _cancelled;
  }
}
