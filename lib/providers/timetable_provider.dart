import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../models/subject.dart';
import '../models/scheduled_lecture.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

const _uuid = Uuid();

class TimetableProvider extends ChangeNotifier {
  /// -----------------------------
  /// STATE
  /// -----------------------------

  UserRole role = UserRole.student;

  List<WeekDay> days = [
    WeekDay.monday,
    WeekDay.tuesday,
    WeekDay.wednesday,
    WeekDay.thursday,
    WeekDay.friday,
  ];

  List<TimeSlot> slots = [
    TimeSlot(
      id: "slot1",
      startTime: const TimeOfDay(hour: 10, minute: 15),
      endTime: const TimeOfDay(hour: 11, minute: 15),
    ),
    TimeSlot(
      id: "slot2",
      startTime: const TimeOfDay(hour: 11, minute: 15),
      endTime: const TimeOfDay(hour: 12, minute: 15),
    ),
    TimeSlot(
      id: "slot3",
      startTime: const TimeOfDay(hour: 12, minute: 45),
      endTime: const TimeOfDay(hour: 13, minute: 45),
    ),
    TimeSlot(
      id: "slot4",
      startTime: const TimeOfDay(hour: 13, minute: 45),
      endTime: const TimeOfDay(hour: 14, minute: 45),
    ),
  ];

  List<Subject> subjects = [];
  List<Lecture> lectures = [];

  bool isDarkMode = false;
  bool isSetupComplete = false;

  /// True once persisted state (or the lack of it) has been loaded.
  bool isLoaded = false;

  /// -----------------------------
  /// PERSISTENCE
  /// -----------------------------

  Future<void> loadFromStorage() async {
    final stored = await StorageService.load();

    if (stored != null) {
      role = stored.role;
      days = stored.days;
      slots = stored.slots;
      subjects = stored.subjects;
      lectures = stored.lectures;
      isDarkMode = stored.isDarkMode;
      isSetupComplete = stored.isSetupComplete;
    }

    isLoaded = true;
    notifyListeners();
  }

  Future<void> _persist() {
    return StorageService.save(
      role: role,
      days: days,
      slots: slots,
      subjects: subjects,
      lectures: lectures,
      isDarkMode: isDarkMode,
      isSetupComplete: isSetupComplete,
    );
  }

  /// Every mutation goes through this single chokepoint so nothing can
  /// forget to notify listeners (UI + NotificationController) or persist.
  void _commit() {
    notifyListeners();
    _persist();
  }

  /// -----------------------------
  /// SUBJECTS
  /// -----------------------------

  Subject? getSubject(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Picks the next unused color in the palette so subjects stay visually
  /// distinct for as long as possible before colors start repeating.
  int _nextColorIndex() {
    final used = subjects.map((s) => s.colorIndex).toSet();
    for (var i = 0; i < AppTheme.subjectPalette.length; i++) {
      if (!used.contains(i)) return i;
    }
    return subjects.length % AppTheme.subjectPalette.length;
  }

  /// Creates a subject. Returns it so the caller (AddSubjectScreen) can
  /// immediately assign it to the cells the user picks next.
  Subject createSubject({
    required String name,
    required LectureType type,
    String? section,
    String? roomOrLabNo,
  }) {
    final subject = Subject(
      id: _uuid.v4(),
      name: name.trim(),
      type: type,
      section: (section?.trim().isEmpty ?? true) ? null : section!.trim(),
      roomOrLabNo:
          (roomOrLabNo?.trim().isEmpty ?? true) ? null : roomOrLabNo!.trim(),
      colorIndex: _nextColorIndex(),
    );
    subjects.add(subject);
    _commit();
    return subject;
  }

  void updateSubject(
    String id, {
    required String name,
    required LectureType type,
    String? section,
    String? roomOrLabNo,
  }) {
    final index = subjects.indexWhere((s) => s.id == id);
    if (index == -1) return;

    subjects[index] = subjects[index].copyWith(
      name: name.trim(),
      type: type,
      section: section?.trim(),
      roomOrLabNo: roomOrLabNo?.trim(),
      clearSection: section == null || section.trim().isEmpty,
      clearRoom: roomOrLabNo == null || roomOrLabNo.trim().isEmpty,
    );
    _commit();
  }

  /// Deletes a subject and every occurrence of it on the grid.
  void deleteSubject(String id) {
    subjects.removeWhere((s) => s.id == id);
    lectures.removeWhere((l) => l.subjectId == id);
    _commit();
  }

  /// -----------------------------
  /// LECTURE (OCCURRENCE) OPERATIONS
  /// -----------------------------

  Lecture? _lectureAt(WeekDay day, String slotId) {
    for (final l in lectures) {
      if (l.day == day && l.slotId == slotId) return l;
    }
    return null;
  }

  Subject? getSubjectAt(WeekDay day, String slotId) {
    final lecture = _lectureAt(day, slotId);
    if (lecture == null) return null;
    return getSubject(lecture.subjectId);
  }

  /// Assigns [subjectId] to occur at (day, slotId), replacing whatever was
  /// there before (a cell holds at most one subject at a time).
  void assignSubject(WeekDay day, String slotId, String subjectId) {
    lectures.removeWhere((l) => l.day == day && l.slotId == slotId);
    lectures.add(
      Lecture(id: _uuid.v4(), subjectId: subjectId, day: day, slotId: slotId),
    );
    _commit();
  }

  /// Batch version used by the cell-picker in AddSubjectScreen: applies a
  /// full add/remove diff in one notifyListeners()/save() instead of one
  /// per cell.
  void setSubjectCells(String subjectId, Set<String> keys) {
    lectures.removeWhere((l) => l.subjectId == subjectId);
    for (final key in keys) {
      final parts = key.split('|');
      final day = WeekDay.values.firstWhere((d) => d.name == parts[0]);
      final slotId = parts[1];
      lectures.add(
        Lecture(id: _uuid.v4(), subjectId: subjectId, day: day, slotId: slotId),
      );
    }
    _commit();
  }

  void clearCell(WeekDay day, String slotId) {
    lectures.removeWhere((l) => l.day == day && l.slotId == slotId);
    _commit();
  }

  /// -----------------------------
  /// DAY MANAGEMENT
  /// -----------------------------

  void addDay(WeekDay day) {
    if (!days.contains(day)) {
      days.add(day);
      _commit();
    }
  }

  void removeDay(WeekDay day) {
    days.remove(day);
    lectures.removeWhere((l) => l.day == day);
    _commit();
  }

  /// -----------------------------
  /// SLOT MANAGEMENT
  /// -----------------------------

  TimeSlot addSlot(TimeOfDay start, TimeOfDay end, {bool isBreak = false}) {
    final newSlot = TimeSlot(
      id: _uuid.v4(),
      startTime: start,
      endTime: end,
      isBreak: isBreak,
    );

    slots.add(newSlot);
    _sortSlots();
    _commit();
    return newSlot;
  }

  void removeSlot(String slotId) {
    slots.removeWhere((s) => s.id == slotId);
    lectures.removeWhere((l) => l.slotId == slotId);
    _commit();
  }

  void updateSlot(
    String slotId,
    TimeOfDay start,
    TimeOfDay end, {
    bool? isBreak,
  }) {
    final index = slots.indexWhere((s) => s.id == slotId);
    if (index == -1) return;

    final old = slots[index];

    slots[index] = TimeSlot(
      id: old.id,
      startTime: start,
      endTime: end,
      isBreak: isBreak ?? old.isBreak,
    );

    _sortSlots();
    _commit();
  }

  void _sortSlots() {
    slots.sort();
  }

  /// -----------------------------
  /// CURRENT DAY / SLOT
  /// -----------------------------

  /// DateTime.weekday is Monday=1..Sunday=7 and is locale-independent.
  WeekDay get today => WeekDay.values[DateTime.now().weekday - 1];

  TimeSlot? getCurrentSlot() {
    final now = TimeOfDay.now();
    final currentMinutes = now.hour * 60 + now.minute;

    for (final slot in slots) {
      final start = slot.startTime.hour * 60 + slot.startTime.minute;
      final end = slot.endTime.hour * 60 + slot.endTime.minute;
      if (currentMinutes >= start && currentMinutes < end) return slot;
    }
    return null;
  }

  /// -----------------------------
  /// NOTIFICATIONS
  /// -----------------------------

  List<ScheduledLecture> get scheduledLectures {
    final result = <ScheduledLecture>[];
    for (final day in days) {
      for (final slot in slots) {
        if (slot.isBreak) continue;
        final subject = getSubjectAt(day, slot.id);
        if (subject == null) continue;
        result.add(ScheduledLecture(day: day, slot: slot, subject: subject));
      }
    }
    return result;
  }

  /// -----------------------------
  /// THEME
  /// -----------------------------

  void toggleTheme() {
    isDarkMode = !isDarkMode;
    _commit();
  }

  /// -----------------------------
  /// SETUP WIZARD GENERATION
  /// -----------------------------

  void generateFromWizard({
    required UserRole selectedRole,
    required List<WeekDay> selectedDays,
    required int lecturesPerDay,
    required bool hasBreak,
    required int breakAfter,
    required TimeOfDay startTime,
    required int lectureDuration,
    required int breakDuration,
    required bool setupComplete,
  }) {
    role = selectedRole;
    days = selectedDays;
    slots.clear();
    // Deliberately not clearing subjects/lectures: re-running the wizard
    // (via the "wand" shortcut) to change days/times shouldn't wipe out
    // subjects someone already set up.
    isSetupComplete = setupComplete;

    TimeOfDay currentTime = startTime;
    int slotCounter = 0;

    for (int i = 1; i <= lecturesPerDay; i++) {
      final endTime = _addMinutes(currentTime, lectureDuration);
      if (_wrapsPastMidnight(currentTime, endTime)) break;

      slots.add(
        TimeSlot(
          id: "slot_${slotCounter++}",
          startTime: currentTime,
          endTime: endTime,
        ),
      );

      currentTime = endTime;

      if (hasBreak && i == breakAfter) {
        final breakEnd = _addMinutes(currentTime, breakDuration);
        if (_wrapsPastMidnight(currentTime, breakEnd)) break;

        slots.add(
          TimeSlot(
            id: "break_${slotCounter++}",
            startTime: currentTime,
            endTime: breakEnd,
            isBreak: true,
          ),
        );

        currentTime = breakEnd;
      }
    }

    _sortSlots();
    _commit();
  }

  /// -----------------------------
  /// HELPERS
  /// -----------------------------

  TimeOfDay _addMinutes(TimeOfDay time, int minutes) {
    final totalMinutes = time.hour * 60 + time.minute + minutes;
    return TimeOfDay(hour: (totalMinutes ~/ 60) % 24, minute: totalMinutes % 60);
  }

  bool _wrapsPastMidnight(TimeOfDay start, TimeOfDay end) {
    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;
    return endMinutes <= startMinutes;
  }
}
