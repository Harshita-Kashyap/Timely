import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../models/subject.dart';

/// Persists the whole timetable as one JSON blob under a single
/// SharedPreferences key. The dataset is tiny (a handful of days/slots/
/// subjects/lectures), so there is no real benefit to a database here.
class StorageService {
  static const _key = 'timely_state_v2';

  static Future<void> save({
    required UserRole role,
    required List<WeekDay> days,
    required List<TimeSlot> slots,
    required List<Subject> subjects,
    required List<Lecture> lectures,
    required bool isDarkMode,
    required bool isSetupComplete,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    final payload = {
      'role': role.name,
      'days': days.map((d) => d.name).toList(),
      'slots': slots.map((s) => s.toJson()).toList(),
      'subjects': subjects.map((s) => s.toJson()).toList(),
      'lectures': lectures.map((l) => l.toJson()).toList(),
      'isDarkMode': isDarkMode,
      'isSetupComplete': isSetupComplete,
    };

    await prefs.setString(_key, jsonEncode(payload));
  }

  /// Returns null if nothing has been saved yet (first launch), or if the
  /// old pre-Subject schema (`timely_state_v1`) is all that's on disk —
  /// that shape can't be migrated meaningfully since it never stored a
  /// role, so those users simply see the wizard again.
  static Future<StoredTimetable?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;

    try {
      final Map<String, dynamic> json = jsonDecode(raw);

      final days = (json['days'] as List)
          .map((name) => WeekDay.values.firstWhere((e) => e.name == name))
          .toList();

      final slots = (json['slots'] as List)
          .map((s) => TimeSlot.fromJson(s as Map<String, dynamic>))
          .toList();

      final subjects = (json['subjects'] as List? ?? [])
          .map((s) => Subject.fromJson(s as Map<String, dynamic>))
          .toList();

      final lectures = (json['lectures'] as List)
          .map((l) => Lecture.fromJson(l as Map<String, dynamic>))
          .toList();

      final role = UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.student,
      );

      return StoredTimetable(
        role: role,
        days: days,
        slots: slots,
        subjects: subjects,
        lectures: lectures,
        isDarkMode: json['isDarkMode'] as bool? ?? false,
        isSetupComplete: json['isSetupComplete'] as bool? ?? false,
      );
    } catch (e) {
      // Corrupt/old-format data shouldn't crash app start.
      return null;
    }
  }
}

class StoredTimetable {
  final UserRole role;
  final List<WeekDay> days;
  final List<TimeSlot> slots;
  final List<Subject> subjects;
  final List<Lecture> lectures;
  final bool isDarkMode;
  final bool isSetupComplete;

  StoredTimetable({
    required this.role,
    required this.days,
    required this.slots,
    required this.subjects,
    required this.lectures,
    required this.isDarkMode,
    required this.isSetupComplete,
  });
}
