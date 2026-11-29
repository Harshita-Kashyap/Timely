import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'models/lecture.dart';
import 'providers/attendance_provider.dart';
import 'providers/erp_check_provider.dart';
import 'providers/exam_provider.dart';
import 'providers/holiday_provider.dart';
import 'providers/lecture_log_provider.dart';
import 'providers/notes_provider.dart';
import 'providers/override_provider.dart';
import 'providers/roll_call_provider.dart';
import 'providers/roster_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/syllabus_provider.dart';
import 'providers/timetable_provider.dart';
import 'screens/attendance_screen.dart';
import 'screens/daily_notes_screen.dart';
import 'screens/exams_screen.dart';
import 'screens/root_shell.dart';
import 'services/notification_controller.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final timetableProvider = TimetableProvider();
  final attendanceProvider = AttendanceProvider();
  final holidayProvider = HolidayProvider();
  final settingsProvider = SettingsProvider();
  final notesProvider = NotesProvider(leadHours: () => settingsProvider.deadlineLeadHours);
  final syllabusProvider = SyllabusProvider();
  final examProvider = ExamProvider();
  final logProvider = LectureLogProvider();
  final overrideProvider = OverrideProvider();
  final erpProvider = ErpCheckProvider();
  final rosterProvider = RosterProvider();
  final rollCallProvider = RollCallProvider();

  void handleNotificationTap(String? payload) {
    final nav = navigatorKey.currentState;
    if (nav == null || payload == null) return;
    if (payload == attendancePayload) {
      nav.push(MaterialPageRoute(builder: (_) => const AttendanceScreen()));
    } else if (isDeadlinePayload(payload)) {
      final note = notesProvider.findById(deadlineNoteIdFromPayload(payload));
      DateTime date = DateTime.now();
      if (note != null) {
        try {
          date = DateTime.parse(note.dateKey);
        } catch (_) {}
      }
      nav.push(MaterialPageRoute(builder: (_) => DailyNotesScreen(date: date)));
    } else if (isExamPayload(payload)) {
      nav.push(MaterialPageRoute(builder: (_) => const ExamsScreen()));
    }
  }

  // A notification problem must never stop the app from opening.
  try {
    await NotificationService.initialize(onNotificationTap: handleNotificationTap);
  } catch (e) {
    debugPrint('Notification init failed: $e');
  }

  var hadSettings = false;
  await Future.wait([
    settingsProvider.loadFromStorage().then((v) => hadSettings = v),
    timetableProvider.loadFromStorage(),
    attendanceProvider.loadFromStorage(),
    holidayProvider.loadFromStorage(),
    notesProvider.loadFromStorage(),
    syllabusProvider.loadFromStorage(),
    examProvider.loadFromStorage(),
    logProvider.loadFromStorage(),
    overrideProvider.loadFromStorage(),
    erpProvider.loadFromStorage(),
    rosterProvider.loadFromStorage(),
    rollCallProvider.loadFromStorage(),
  ]);

  // Carry the old dark-mode toggle over on the first launch after upgrading.
  if (!hadSettings && timetableProvider.isDarkMode) {
    settingsProvider.setThemeMode(ThemeMode.dark);
  }

  // Upgrade attendance saved per-subject-per-day to per-lecture records.
  attendanceProvider.migrateLegacy((dateKey, subjectId) {
    final d = DateTime.parse(dateKey);
    final day = WeekDay.values[d.weekday - 1];
    return timetableProvider.lectures
        .where((l) => l.day == day && l.subjectId == subjectId)
        .map((l) => l.slotId)
        .toList();
  });

  // Only clean up when the timetable actually loaded. If it failed to load
  // (no subjects), purging would wipe attendance/notes that are still valid.
  final validSubjectIds = timetableProvider.subjects.map((s) => s.id).toSet();
  if (validSubjectIds.isNotEmpty) {
    attendanceProvider.purgeOrphaned(validSubjectIds);
    notesProvider.purgeOrphaned(validSubjectIds);
    syllabusProvider.purgeOrphaned(validSubjectIds);
    logProvider.purgeOrphaned(validSubjectIds);
    examProvider.unlinkOrphaned(validSubjectIds);
    overrideProvider.purgeOrphaned(validSubjectIds);
    erpProvider.purgeOrphaned(validSubjectIds);
  }

  NotificationController(
    timetable: timetableProvider,
    holidays: holidayProvider,
    overrides: overrideProvider,
    settings: settingsProvider,
  );
  examProvider.rescheduleAll();
  try {
    await NotificationService.scheduleDailyAttendanceReminder(
      TimeOfDay(hour: attendanceProvider.reminderHour, minute: attendanceProvider.reminderMinute),
    );
  } catch (e) {
    debugPrint('Attendance reminder not scheduled: $e');
  }

  String? launchPayload;
  try {
    launchPayload = await NotificationService.getLaunchPayload();
  } catch (_) {}
  if (launchPayload != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => handleNotificationTap(launchPayload));
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<TimetableProvider>.value(value: timetableProvider),
        ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
        ChangeNotifierProvider<HolidayProvider>.value(value: holidayProvider),
        ChangeNotifierProvider<NotesProvider>.value(value: notesProvider),
        ChangeNotifierProvider<SyllabusProvider>.value(value: syllabusProvider),
        ChangeNotifierProvider<ExamProvider>.value(value: examProvider),
        ChangeNotifierProvider<LectureLogProvider>.value(value: logProvider),
        ChangeNotifierProvider<OverrideProvider>.value(value: overrideProvider),
        ChangeNotifierProvider<ErpCheckProvider>.value(value: erpProvider),
        ChangeNotifierProvider<RosterProvider>.value(value: rosterProvider),
        ChangeNotifierProvider<RollCallProvider>.value(value: rollCallProvider),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsProvider, ThemeMode>((s) => s.themeMode);
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Timely',
      themeMode: themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // Responsive: keep content readable on tablets/foldables (max 840dp wide)
      // and stop extreme system font sizes from breaking layouts.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: MediaQuery(
                data: mq.copyWith(
                  textScaler: mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.3),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
      home: const RootShell(),
    );
  }
}
