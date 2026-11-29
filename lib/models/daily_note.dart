enum NoteKind { note, deadline }

/// A freeform note or a submission deadline, attached to a specific
/// calendar date and optionally to one subject on it (mirrors how
/// [AttendanceRecord] is keyed by dateKey+subjectId — "the lecture that
/// happened on this real date", not a recurring weekday slot).
///
/// Covers every use case in the roadmap (homework, topics covered/planned,
/// reminders, announcements, quizzes) as freeform [title]/[description]
/// text rather than a dedicated field per use case — the one case that
/// genuinely needs structure is [NoteKind.deadline], which carries a real
/// [deadlineAt] so a reminder can be scheduled against it.
class DailyNote {
  final String id;
  final String dateKey; // "yyyy-MM-dd" — the day this note is about
  final String? subjectId; // null = general note for the day, not one class
  final NoteKind kind;
  final String title;
  final String? description;
  final DateTime? deadlineAt; // only meaningful when kind == deadline
  final bool isDone;
  final DateTime createdAt;

  const DailyNote({
    required this.id,
    required this.dateKey,
    this.subjectId,
    required this.kind,
    required this.title,
    this.description,
    this.deadlineAt,
    this.isDone = false,
    required this.createdAt,
  });

  DailyNote copyWith({
    String? dateKey,
    String? subjectId,
    NoteKind? kind,
    String? title,
    String? description,
    DateTime? deadlineAt,
    bool? isDone,
    bool clearSubject = false,
    bool clearDescription = false,
    bool clearDeadline = false,
  }) {
    return DailyNote(
      id: id,
      dateKey: dateKey ?? this.dateKey,
      subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
      kind: kind ?? this.kind,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      deadlineAt: clearDeadline ? null : (deadlineAt ?? this.deadlineAt),
      isDone: isDone ?? this.isDone,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'subjectId': subjectId,
        'kind': kind.name,
        'title': title,
        'description': description,
        'deadlineAt': deadlineAt?.toIso8601String(),
        'isDone': isDone,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DailyNote.fromJson(Map<String, dynamic> json) {
    return DailyNote(
      id: json['id'],
      dateKey: json['dateKey'],
      subjectId: json['subjectId'],
      kind: NoteKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => NoteKind.note,
      ),
      title: json['title'] ?? '',
      description: json['description'],
      deadlineAt: json['deadlineAt'] == null
          ? null
          : DateTime.parse(json['deadlineAt'] as String),
      isDone: json['isDone'] as bool? ?? false,
      createdAt: json['createdAt'] == null
          ? DateTime.now()
          : DateTime.parse(json['createdAt'] as String),
    );
  }
}
