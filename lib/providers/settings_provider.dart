import 'package:flutter/material.dart';
import '../services/prefs_store.dart';
import '../widgets/premium.dart';

/// App-wide preferences (theme, reminder timing, feedback). Kept small and
/// forgiving: unreadable or out-of-range stored values fall back to defaults.
class SettingsProvider extends ChangeNotifier {
  static const _key = 'timely_settings_v1';
  static const leadMinuteOptions = [5, 10, 15, 30];
  static const deadlineLeadOptions = [6, 12, 24, 48];

  ThemeMode themeMode = ThemeMode.system;
  int lectureLeadMinutes = 10;
  int deadlineLeadHours = 12;
  bool endOfClassReminder = false;
  bool haptics = true;
  bool weekStartsOnSunday = false;

  /// Returns true when saved settings existed (false on first launch).
  Future<bool> loadFromStorage() async {
    final raw = await PrefsStore.readJson(_key);
    if (raw is! Map) return false;
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == raw['themeMode'],
      orElse: () => ThemeMode.system,
    );
    final lead = raw['lectureLeadMinutes'];
    lectureLeadMinutes = leadMinuteOptions.contains(lead) ? lead as int : 10;
    final dl = raw['deadlineLeadHours'];
    deadlineLeadHours = deadlineLeadOptions.contains(dl) ? dl as int : 12;
    endOfClassReminder = raw['endOfClassReminder'] == true;
    haptics = raw['haptics'] != false;
    weekStartsOnSunday = raw['weekStartsOnSunday'] == true;
    Haptics.enabled = haptics;
    notifyListeners();
    return true;
  }

  void _commit() {
    notifyListeners();
    PrefsStore.writeJson(_key, {
      'themeMode': themeMode.name,
      'lectureLeadMinutes': lectureLeadMinutes,
      'deadlineLeadHours': deadlineLeadHours,
      'endOfClassReminder': endOfClassReminder,
      'haptics': haptics,
      'weekStartsOnSunday': weekStartsOnSunday,
    });
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _commit();
  }

  void setLectureLead(int minutes) {
    if (!leadMinuteOptions.contains(minutes)) return;
    lectureLeadMinutes = minutes;
    _commit();
  }

  void setDeadlineLead(int hours) {
    if (!deadlineLeadOptions.contains(hours)) return;
    deadlineLeadHours = hours;
    _commit();
  }

  void setEndOfClassReminder(bool on) {
    endOfClassReminder = on;
    _commit();
  }

  void setHaptics(bool on) {
    haptics = on;
    Haptics.enabled = on;
    _commit();
  }

  void setWeekStartsOnSunday(bool on) {
    weekStartsOnSunday = on;
    _commit();
  }
}
