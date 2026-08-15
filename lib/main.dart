import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/timetable_provider.dart';
import 'providers/attendance_provider.dart';
import 'providers/holiday_provider.dart';
import 'screens/root_shell.dart';
import 'screens/attendance_screen.dart';
import 'services/notification_service.dart';
import 'services/notification_controller.dart';
import 'theme/app_theme.dart';

/// Lets a notification tap navigate even when it doesn't originate from
/// inside a widget's BuildContext (e.g. a cold app-launch tap).
final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final timetableProvider = TimetableProvider();
  final attendanceProvider = AttendanceProvider();
  final holidayProvider = HolidayProvider();

  await NotificationService.initialize(
    onNotificationTap: _handleNotificationTap,
  );

  // Load persisted state before the UI builds, so screens don't flash
  // fresh/empty state before real data arrives.
  await Future.wait([
    timetableProvider.loadFromStorage(),
    attendanceProvider.loadFromStorage(),
    holidayProvider.loadFromStorage(),
  ]);

  // Keeps per-lecture notifications in sync with the timetable for the
  // whole app lifetime. Deliberately never disposed.
  NotificationController(timetableProvider);

  // (Re)schedule the daily attendance reminder against whatever time is
  // saved (defaults to 8:00 PM on first run).
  await NotificationService.scheduleDailyAttendanceReminder(
    TimeOfDay(hour: attendanceProvider.reminderHour, minute: attendanceProvider.reminderMinute),
  );

  // If the app was launched *by* tapping the attendance notification
  // (rather than tapped while already running), handle that too.
  final launchPayload = await NotificationService.getLaunchPayload();
  if (launchPayload == attendancePayload) {
    // Deferred until after the first frame, once navigatorKey has a state.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleNotificationTap(launchPayload);
    });
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<TimetableProvider>.value(value: timetableProvider),
        ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
        ChangeNotifierProvider<HolidayProvider>.value(value: holidayProvider),
      ],
      child: const MyApp(),
    ),
  );
}

void _handleNotificationTap(String? payload) {
  if (payload == attendancePayload) {
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const AttendanceScreen()),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.select<TimetableProvider, bool>(
      (provider) => provider.isDarkMode,
    );

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Timely',
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const RootShell(),
    );
  }
}
