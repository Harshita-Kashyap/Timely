import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../models/subject.dart';
import '../utils/date_key.dart';
import 'prefs_store.dart';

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
    DateTime? semesterStartDate,
  }) =>
      PrefsStore.writeJson(_key, {
        'role': role.name,
        'days': days.map((d) => d.name).toList(),
        'slots': slots.map((s) => s.toJson()).toList(),
        'subjects': subjects.map((s) => s.toJson()).toList(),
        'lectures': lectures.map((l) => l.toJson()).toList(),
        'isDarkMode': isDarkMode,
        'isSetupComplete': isSetupComplete,
        'semesterStartDate':
            semesterStartDate == null ? null : dateKey(semesterStartDate),
      });

  /// Returns null when nothing is stored OR the data is unreadable (in which
  /// case the raw string has been copied to `timely_state_v2_corrupt_backup`).
  /// Individual bad rows are skipped instead of discarding everything.
  static Future<StoredTimetable?> load() async {
    final decoded = await PrefsStore.readJson(_key);
    if (decoded == null) return null;
    if (decoded is! Map) {
      await PrefsStore.backupRaw(_key);
      return null;
    }
    final json = Map<String, dynamic>.from(decoded);
    final days = <WeekDay>[];
    for (final n in (json['days'] as List? ?? const [])) {
      for (final d in WeekDay.values) {
        if (d.name == n && !days.contains(d)) days.add(d);
      }
    }
    DateTime? semesterStart;
    try {
      final s = json['semesterStartDate'];
      if (s is String) semesterStart = DateTime.parse(s);
    } catch (_) {}
    return StoredTimetable(
      role: UserRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => UserRole.student,
      ),
      days: days,
      slots: PrefsStore.parseList(json['slots'], TimeSlot.fromJson),
      subjects: PrefsStore.parseList(json['subjects'], Subject.fromJson),
      lectures: PrefsStore.parseList(json['lectures'], Lecture.fromJson),
      isDarkMode: json['isDarkMode'] as bool? ?? false,
      isSetupComplete: json['isSetupComplete'] as bool? ?? false,
      semesterStartDate: semesterStart,
    );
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
  final DateTime? semesterStartDate;
  StoredTimetable({
    required this.role,
    required this.days,
    required this.slots,
    required this.subjects,
    required this.lectures,
    required this.isDarkMode,
    required this.isSetupComplete,
    this.semesterStartDate,
  });
}
