/// A single topic on a subject's syllabus/lesson plan — "what needs to be
/// covered" for that class. Teacher-facing (roadmap #10: class-wise lecture
/// planning, lesson plan tracking, topic completion progress, pending
/// topics dashboard) rather than date-based like [DailyNote] — a topic
/// doesn't belong to one lecture, it belongs to the subject as a whole and
/// gets checked off whenever it's actually covered, regardless of which
/// date that ends up being.
class SyllabusTopic {
  final String id;
  final String subjectId;
  final String title;
  final String? notes;
  final bool isDone;
  final DateTime createdAt;

  const SyllabusTopic({
    required this.id,
    required this.subjectId,
    required this.title,
    this.notes,
    this.isDone = false,
    required this.createdAt,
  });

  SyllabusTopic copyWith({
    String? title,
    String? notes,
    bool? isDone,
    bool clearNotes = false,
  }) {
    return SyllabusTopic(
      id: id,
      subjectId: subjectId,
      title: title ?? this.title,
      notes: clearNotes ? null : (notes ?? this.notes),
      isDone: isDone ?? this.isDone,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'title': title,
        'notes': notes,
        'isDone': isDone,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SyllabusTopic.fromJson(Map<String, dynamic> json) {
    return SyllabusTopic(
      id: json['id'],
      subjectId: json['subjectId'],
      title: json['title'] ?? '',
      notes: json['notes'],
      isDone: json['isDone'] as bool? ?? false,
      createdAt: json['createdAt'] == null
          ? DateTime.now()
          : DateTime.parse(json['createdAt'] as String),
    );
  }
}
