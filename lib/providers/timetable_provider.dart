import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../models/subject.dart';
import '../models/scheduled_lecture.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/cell_key.dart';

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

  /// When the current semester began, if the user set one (asked as an
  /// optional field on the wizard's final step). Used to bound the date
  /// picker on the attendance screen so people can't wander into dates
  /// before the timetable existed — see roadmap item #6.
  DateTime? semesterStartDate;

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
      semesterStartDate = stored.semesterStartDate;
    }

    _sanitize();
    _backfillOccurrenceTypes();

    isLoaded = true;
    notifyListeners();
  }

  /// Data saved before "Both" subjects existed has no per-lecture
  /// `occurrenceType` (it defaults to [LectureType.lecture] on parse). For
  /// a subject that was practical-only, every one of its occurrences was
  /// actually a lab session — fix those up so old data still renders and
  /// notifies correctly. `both` subjects can't appear in pre-migration data
  /// since that type didn't exist yet, so nothing to backfill there.
  /// Drops lectures that point at a missing day/slot/subject and duplicate
  /// cells, so a half-migrated state can never show ghosts.
  void _sanitize() {
    final slotIds = slots.map((s) => s.id).toSet();
    final subjectIds = subjects.map((s) => s.id).toSet();
    final seen = <String>{};
    lectures.removeWhere((l) {
      if (!days.contains(l.day) ||
          !slotIds.contains(l.slotId) ||
          !subjectIds.contains(l.subjectId)) {
        return true;
      }
      return !seen.add(cellKey(l.day, l.slotId));
    });
  }

  /// True if [start]-[end] overlaps another slot (ignoring [excludeId]).
  bool slotOverlaps(TimeOfDay start, TimeOfDay end, {String? excludeId}) {
    final s = start.hour * 60 + start.minute;
    final e = end.hour * 60 + end.minute;
    for (final o in slots) {
      if (o.id == excludeId) continue;
      final os = o.startTime.hour * 60 + o.startTime.minute;
      final oe = o.endTime.hour * 60 + o.endTime.minute;
      if (s < oe && os < e) return true;
    }
    return false;
  }

  void _backfillOccurrenceTypes() {
    for (var i = 0; i < lectures.length; i++) {
      final lecture = lectures[i];
      final subject = getSubject(lecture.subjectId);
      if (subject?.subjectType == SubjectType.practical &&
          lecture.occurrenceType != LectureType.lab) {
        lectures[i] = lecture.copyWith(occurrenceType: LectureType.lab);
      }
    }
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
      semesterStartDate: semesterStartDate,
    );
  }

  void setSemesterStartDate(DateTime? date) {
    semesterStartDate = date;
    _commit();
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
    required SubjectType subjectType,
    String? section,
    String? roomOrLabNo,
  }) {
    final subject = Subject(
      id: _uuid.v4(),
      name: name.trim(),
      subjectType: subjectType,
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
    required SubjectType subjectType,
    String? section,
    String? roomOrLabNo,
  }) {
    final index = subjects.indexWhere((s) => s.id == id);
    if (index == -1) return;

    subjects[index] = subjects[index].copyWith(
      name: name.trim(),
      subjectType: subjectType,
      section: section?.trim(),
      roomOrLabNo: roomOrLabNo?.trim(),
      clearSection: section == null || section.trim().isEmpty,
      clearRoom: roomOrLabNo == null || roomOrLabNo.trim().isEmpty,
    );

    // If the subject switched away from `both`, every existing occurrence
    // must collapse to the single remaining type — otherwise a leftover
    // lab occurrence could survive on a now theory-only subject.
    if (subjectType != SubjectType.both) {
      final forcedType =
          subjectType == SubjectType.practical ? LectureType.lab : LectureType.lecture;
      for (var i = 0; i < lectures.length; i++) {
        if (lectures[i].subjectId == id &&
            lectures[i].occurrenceType != forcedType) {
          lectures[i] = lectures[i].copyWith(occurrenceType: forcedType);
        }
      }
    }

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

  /// The occurrence type (theory/lab) of whatever's placed at (day, slotId),
  /// or null if the cell is empty. Only meaningfully varies from the
  /// subject's own type for a `SubjectType.both` subject.
  LectureType? getOccurrenceTypeAt(WeekDay day, String slotId) {
    return _lectureAt(day, slotId)?.occurrenceType;
  }

  /// Assigns [subjectId] to occur at (day, slotId), replacing whatever was
  /// there before (a cell holds at most one subject at a time).
  ///
  /// [occurrenceType] only matters for a `SubjectType.both` subject; for
  /// theory-only/practical-only subjects it's ignored and the subject's own
  /// single type is used instead, so callers assigning those subjects don't
  /// need to work out a type first.
  void assignSubject(
    WeekDay day,
    String slotId,
    String subjectId, {
    LectureType? occurrenceType,
  }) {
    final subject = getSubject(subjectId);
    final resolvedType = _resolvedOccurrenceType(subject, occurrenceType);

    lectures.removeWhere((l) => l.day == day && l.slotId == slotId);
    lectures.add(
      Lecture(
        id: _uuid.v4(),
        subjectId: subjectId,
        day: day,
        slotId: slotId,
        occurrenceType: resolvedType,
      ),
    );
    _commit();
  }

  /// Batch version used by the cell-picker in AddSubjectScreen: applies a
  /// full add/remove diff in one notifyListeners()/save() instead of one
  /// per cell. [cells] maps a `cellKey()` string to the occurrence type for
  /// that cell (ignored for non-`both` subjects, same as [assignSubject]).
  void setSubjectCells(String subjectId, Map<String, LectureType> cells) {
    final subject = getSubject(subjectId);

    lectures.removeWhere((l) => l.subjectId == subjectId);
    for (final entry in cells.entries) {
      final parts = entry.key.split('|');
      final day = WeekDay.values.firstWhere((d) => d.name == parts[0]);
      final slotId = parts[1];
      lectures.add(
        Lecture(
          id: _uuid.v4(),
          subjectId: subjectId,
          day: day,
          slotId: slotId,
          occurrenceType: _resolvedOccurrenceType(subject, entry.value),
        ),
      );
    }
    _commit();
  }

  /// A subject that isn't `both` has exactly one valid occurrence type, so
  /// its own type always wins over whatever the caller passed in.
  LectureType _resolvedOccurrenceType(
    Subject? subject,
    LectureType? requested,
  ) {
    switch (subject?.subjectType) {
      case SubjectType.theory:
        return LectureType.lecture;
      case SubjectType.practical:
        return LectureType.lab;
      case SubjectType.both:
      case null:
        return requested ?? LectureType.lecture;
    }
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
        final lecture = _lectureAt(day, slot.id);
        if (lecture == null) continue;
        final subject = getSubject(lecture.subjectId);
        if (subject == null) continue;
        result.add(
          ScheduledLecture(
            day: day,
            slot: slot,
            subject: subject,
            occurrenceType: lecture.occurrenceType,
          ),
        );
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
    // Old lectures reference old slot ids (ids like slot_0 get reused), so
    // they would silently land on different times. Start the grid clean.
    lectures.clear();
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
