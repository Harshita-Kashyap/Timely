import 'lecture.dart';

enum UserRole { student, teacher }

/// Whether a subject has theory sessions, practical/lab sessions, or both.
/// Replaces the old single [LectureType] on Subject: a subject that runs
/// both kinds of session no longer has to be split into two duplicate
/// subjects with the same name. When a subject is [both], individual
/// occurrences on the grid each carry their own [LectureType] (see
/// [Lecture.occurrenceType]) to say which kind that particular session is.
enum SubjectType { theory, practical, both }

/// A subject/course, created once and then assigned to one or more grid
/// cells (day+slot). This is the "subject-first" model: instead of typing
/// a subject name into each cell separately, you describe the subject once
/// and pick every cell it occurs in.
///
/// Teacher-only fields (`section`, `roomOrLabNo`) are nullable because a
/// student's Subject never needs them — a student already knows which
/// section they're in and doesn't teach multiple ones.
class Subject {
  final String id;
  final String name;
  final SubjectType subjectType;
  final String? section; // e.g. "3rd Year CSE - B" (teacher use)
  final String? roomOrLabNo; // e.g. "Room 204" or "Lab 3"

  /// Index into the shared subject color palette (see app_theme.dart).
  /// Assigned once at creation and kept stable so a subject's color never
  /// shifts around as other subjects are added/removed.
  final int colorIndex;

  const Subject({
    required this.id,
    required this.name,
    required this.subjectType,
    required this.colorIndex,
    this.section,
    this.roomOrLabNo,
  });

  Subject copyWith({
    String? name,
    SubjectType? subjectType,
    String? section,
    String? roomOrLabNo,
    bool clearSection = false,
    bool clearRoom = false,
  }) {
    return Subject(
      id: id,
      name: name ?? this.name,
      subjectType: subjectType ?? this.subjectType,
      colorIndex: colorIndex,
      section: clearSection ? null : (section ?? this.section),
      roomOrLabNo: clearRoom ? null : (roomOrLabNo ?? this.roomOrLabNo),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'subjectType': subjectType.name,
      'section': section,
      'roomOrLabNo': roomOrLabNo,
      'colorIndex': colorIndex,
    };
  }

  factory Subject.fromJson(Map<String, dynamic> json) {
    return Subject(
      id: json['id'],
      name: json['name'],
      subjectType: _parseSubjectType(json),
      section: json['section'],
      roomOrLabNo: json['roomOrLabNo'],
      colorIndex: json['colorIndex'] ?? 0,
    );
  }

  /// Reads the new `subjectType` field when present. Falls back to the old
  /// `type` field (`lecture`/`lab`, from before "Both" subjects existed) so
  /// subjects saved by earlier app versions still load correctly:
  /// `lecture` -> [theory], `lab` -> [practical].
  static SubjectType _parseSubjectType(Map<String, dynamic> json) {
    final raw = json['subjectType'] as String?;
    if (raw != null) {
      return SubjectType.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => SubjectType.theory,
      );
    }
    final legacy = json['type'] as String?;
    return legacy == 'lab' ? SubjectType.practical : SubjectType.theory;
  }
}
