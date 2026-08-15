import 'lecture.dart';

enum UserRole { student, teacher }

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
  final LectureType type;
  final String? section; // e.g. "3rd Year CSE - B" (teacher use)
  final String? roomOrLabNo; // e.g. "Room 204" or "Lab 3"

  /// Index into the shared subject color palette (see app_theme.dart).
  /// Assigned once at creation and kept stable so a subject's color never
  /// shifts around as other subjects are added/removed.
  final int colorIndex;

  const Subject({
    required this.id,
    required this.name,
    required this.type,
    required this.colorIndex,
    this.section,
    this.roomOrLabNo,
  });

  Subject copyWith({
    String? name,
    LectureType? type,
    String? section,
    String? roomOrLabNo,
    bool clearSection = false,
    bool clearRoom = false,
  }) {
    return Subject(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      colorIndex: colorIndex,
      section: clearSection ? null : (section ?? this.section),
      roomOrLabNo: clearRoom ? null : (roomOrLabNo ?? this.roomOrLabNo),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'section': section,
      'roomOrLabNo': roomOrLabNo,
      'colorIndex': colorIndex,
    };
  }

  factory Subject.fromJson(Map<String, dynamic> json) {
    return Subject(
      id: json['id'],
      name: json['name'],
      type: LectureType.values.firstWhere((e) => e.name == json['type']),
      section: json['section'],
      roomOrLabNo: json['roomOrLabNo'],
      colorIndex: json['colorIndex'] ?? 0,
    );
  }
}
