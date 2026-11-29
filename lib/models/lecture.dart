enum LectureType { lecture, lab }

enum WeekDay { monday, tuesday, wednesday, thursday, friday, saturday, sunday }

/// A single occurrence of a [Subject] on the grid: "this subject happens on
/// this day, in this slot." Deliberately carries no subject details itself
/// (no name/room) — those live on Subject and are looked up via
/// [subjectId], so editing a subject's name/room updates every occurrence
/// at once instead of needing to be re-typed into each cell.
///
/// [occurrenceType] says whether *this particular session* is a theory
/// class or a lab. For subjects that are theory-only or practical-only it
/// always matches the subject's single type; it only varies per-occurrence
/// for a `SubjectType.both` subject, where some placed sessions are theory
/// and others are lab.
class Lecture {
  final String id;
  final String subjectId;
  final WeekDay day;
  final String slotId;
  final LectureType occurrenceType;

  const Lecture({
    required this.id,
    required this.subjectId,
    required this.day,
    required this.slotId,
    this.occurrenceType = LectureType.lecture,
  });

  Lecture copyWith({
    String? subjectId,
    WeekDay? day,
    String? slotId,
    LectureType? occurrenceType,
  }) {
    return Lecture(
      id: id,
      subjectId: subjectId ?? this.subjectId,
      day: day ?? this.day,
      slotId: slotId ?? this.slotId,
      occurrenceType: occurrenceType ?? this.occurrenceType,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'subjectId': subjectId,
      'day': day.name,
      'slotId': slotId,
      'occurrenceType': occurrenceType.name,
    };
  }

  /// `occurrenceType` is missing on data saved before "Both" subjects
  /// existed; defaults to [LectureType.lecture] here and gets corrected by
  /// [TimetableProvider]'s post-load pass, which knows each lecture's
  /// subject and can backfill practical-only subjects' occurrences as
  /// [LectureType.lab].
  factory Lecture.fromJson(Map<String, dynamic> json) {
    return Lecture(
      id: json['id'],
      subjectId: json['subjectId'],
      day: WeekDay.values.firstWhere((e) => e.name == json['day']),
      slotId: json['slotId'],
      occurrenceType: LectureType.values.firstWhere(
        (e) => e.name == json['occurrenceType'],
        orElse: () => LectureType.lecture,
      ),
    );
  }
}
