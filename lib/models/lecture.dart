enum LectureType { lecture, lab }

enum WeekDay { monday, tuesday, wednesday, thursday, friday, saturday, sunday }

/// A single occurrence of a [Subject] on the grid: "this subject happens on
/// this day, in this slot." Deliberately carries no subject details itself
/// (no name/type/room) — those live on Subject and are looked up via
/// [subjectId], so editing a subject's name/room updates every occurrence
/// at once instead of needing to be re-typed into each cell.
class Lecture {
  final String id;
  final String subjectId;
  final WeekDay day;
  final String slotId;

  const Lecture({
    required this.id,
    required this.subjectId,
    required this.day,
    required this.slotId,
  });

  Lecture copyWith({
    String? subjectId,
    WeekDay? day,
    String? slotId,
  }) {
    return Lecture(
      id: id,
      subjectId: subjectId ?? this.subjectId,
      day: day ?? this.day,
      slotId: slotId ?? this.slotId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'subjectId': subjectId,
      'day': day.name,
      'slotId': slotId,
    };
  }

  factory Lecture.fromJson(Map<String, dynamic> json) {
    return Lecture(
      id: json['id'],
      subjectId: json['subjectId'],
      day: WeekDay.values.firstWhere((e) => e.name == json['day']),
      slotId: json['slotId'],
    );
  }
}
