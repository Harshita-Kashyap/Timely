import '../utils/date_key.dart';

enum ExamType { midterm, internal, external, finalExam, other }

extension ExamTypeInfo on ExamType {
  String get label {
    switch (this) {
      case ExamType.midterm:
        return 'Midterm';
      case ExamType.internal:
        return 'Internal';
      case ExamType.external:
        return 'External';
      case ExamType.finalExam:
        return 'Main exam';
      case ExamType.other:
        return 'Other';
    }
  }
}

/// "10:05 AM" from minutes since midnight.
String formatMinutes(int minutes) {
  final h24 = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h:${m.toString().padLeft(2, '0')} ${h24 < 12 ? 'AM' : 'PM'}';
}

String countdownLabel(int days) {
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days == -1) return 'Yesterday';
  if (days > 1) return 'in $days days';
  return '${-days} days ago';
}

class Exam {
  final String id;
  final String? subjectId; // null = not tied to one subject
  final String title;
  final ExamType type;
  final DateTime date; // date only (local midnight)
  final int? startMinutes; // minutes since midnight
  final int? endMinutes;
  final String? venue;
  final String? notes; // syllabus / portion / instructions

  const Exam({
    required this.id,
    this.subjectId,
    required this.title,
    required this.type,
    required this.date,
    this.startMinutes,
    this.endMinutes,
    this.venue,
    this.notes,
  });

  DateTime get startsAt => DateTime(date.year, date.month, date.day)
      .add(Duration(minutes: startMinutes ?? 0));

  /// When the exam is over: its end time, else start (+3h), else end of day.
  DateTime get endsAt {
    final base = DateTime(date.year, date.month, date.day);
    if (endMinutes != null) return base.add(Duration(minutes: endMinutes!));
    if (startMinutes != null) return base.add(Duration(minutes: startMinutes! + 180));
    return base.add(const Duration(days: 1));
  }

  bool isOver(DateTime now) => now.isAfter(endsAt);

  /// Calendar days from [now]'s date to the exam date (0 = today).
  int daysUntil(DateTime now) => DateTime(date.year, date.month, date.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;

  String? get timeLabel {
    if (startMinutes == null) return null;
    final s = formatMinutes(startMinutes!);
    return endMinutes == null ? s : '$s - ${formatMinutes(endMinutes!)}';
  }

  Exam copyWith({
    String? subjectId,
    String? title,
    ExamType? type,
    DateTime? date,
    int? startMinutes,
    int? endMinutes,
    String? venue,
    String? notes,
    bool clearSubject = false,
    bool clearTimes = false,
    bool clearVenue = false,
    bool clearNotes = false,
  }) =>
      Exam(
        id: id,
        subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
        title: title ?? this.title,
        type: type ?? this.type,
        date: date ?? this.date,
        startMinutes: clearTimes ? null : (startMinutes ?? this.startMinutes),
        endMinutes: clearTimes ? null : (endMinutes ?? this.endMinutes),
        venue: clearVenue ? null : (venue ?? this.venue),
        notes: clearNotes ? null : (notes ?? this.notes),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'title': title,
        'type': type.name,
        'date': dateKey(date),
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
        'venue': venue,
        'notes': notes,
      };

  factory Exam.fromJson(Map<String, dynamic> json) {
    final d = DateTime.parse(json['date'] as String);
    return Exam(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String?,
      title: json['title'] as String? ?? '',
      type: ExamType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => ExamType.other,
      ),
      date: DateTime(d.year, d.month, d.day),
      startMinutes: json['startMinutes'] as int?,
      endMinutes: json['endMinutes'] as int?,
      venue: json['venue'] as String?,
      notes: json['notes'] as String?,
    );
  }
}
