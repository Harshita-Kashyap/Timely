/// What a teacher wants to remember about ONE lecture on ONE day.
enum LogTag {
  erpUploaded,
  savedExcel,
  sentToSomeone,
  event,
  topicCovered,
  substitution,
  other,
}

extension LogTagInfo on LogTag {
  String get label {
    switch (this) {
      case LogTag.erpUploaded:
        return 'Uploaded to ERP';
      case LogTag.savedExcel:
        return 'Saved in Excel';
      case LogTag.sentToSomeone:
        return 'Sent to someone';
      case LogTag.event:
        return 'Event / activity';
      case LogTag.topicCovered:
        return 'Topic covered';
      case LogTag.substitution:
        return 'Substitution';
      case LogTag.other:
        return 'Other';
    }
  }
}

class LectureLog {
  final String id;
  final String dateKey;
  final String slotId;
  final String subjectId;
  final Set<LogTag> tags;
  final String text;
  final DateTime updatedAt;

  const LectureLog({
    required this.id,
    required this.dateKey,
    required this.slotId,
    required this.subjectId,
    this.tags = const {},
    this.text = '',
    required this.updatedAt,
  });

  bool get isEmpty => tags.isEmpty && text.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'slotId': slotId,
        'subjectId': subjectId,
        'tags': tags.map((t) => t.name).toList(),
        'text': text,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory LectureLog.fromJson(Map<String, dynamic> json) {
    final names = (json['tags'] as List? ?? const []).whereType<String>();
    return LectureLog(
      id: json['id'] as String,
      dateKey: json['dateKey'] as String,
      slotId: json['slotId'] as String,
      subjectId: json['subjectId'] as String,
      tags: {
        for (final t in LogTag.values)
          if (names.contains(t.name)) t,
      },
      text: json['text'] as String? ?? '',
      updatedAt: json['updatedAt'] == null
          ? DateTime.now()
          : DateTime.parse(json['updatedAt'] as String),
    );
  }
}
