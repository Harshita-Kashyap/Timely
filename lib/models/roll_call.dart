import 'student.dart';

/// One student's status inside a saved roll call (a snapshot, so the sheet
/// stays correct even if the roster changes later).
class RollEntry {
  final String studentId;
  final String roll;
  final String name;
  final bool present;
  const RollEntry({required this.studentId, required this.roll, required this.name, required this.present});

  RollEntry copyWith({bool? present}) => RollEntry(
      studentId: studentId, roll: roll, name: name, present: present ?? this.present);

  Map<String, dynamic> toJson() =>
      {'studentId': studentId, 'roll': roll, 'name': name, 'present': present};

  factory RollEntry.fromJson(Map<String, dynamic> j) => RollEntry(
        studentId: j['studentId'] as String,
        roll: (j['roll'] as Object).toString(),
        name: j['name'] as String? ?? '',
        present: j['present'] as bool,
      );
}

/// Attendance of the class (or one lab batch) for ONE lecture.
class RollCall {
  final String id;
  final String dateKey;
  final String? slotId; // null for a manual / other class
  final String? subjectId;
  final String subjectName; // snapshot
  final String? timeLabel; // snapshot, e.g. "10:00 AM - 11:00 AM"
  final String? batch; // null = entire class
  final int? lectureNo; // period number in the day (1st, 2nd ...)
  final String? className; // snapshots, for exports
  final String? section;
  final String? year;
  final List<RollEntry> entries;
  final DateTime updatedAt;

  const RollCall({
    required this.id,
    required this.dateKey,
    this.slotId,
    this.subjectId,
    required this.subjectName,
    this.timeLabel,
    this.batch,
    this.lectureNo,
    this.className,
    this.section,
    this.year,
    required this.entries,
    required this.updatedAt,
  });

  int get total => entries.length;
  int get presentCount => entries.where((e) => e.present).length;
  int get absentCount => total - presentCount;
  List<RollEntry> get absentees => _sorted(entries.where((e) => !e.present));
  List<RollEntry> get presentees => _sorted(entries.where((e) => e.present));

  static List<RollEntry> _sorted(Iterable<RollEntry> l) =>
      l.toList()..sort((a, b) => compareRolls(a.roll, b.roll));

  /// Identity of a roll call: same date + lecture + batch = same sheet.
  static String keyOf(String dateKey, String? slotId, String? batch, [String? title]) =>
      '$dateKey|${slotId ?? 'x:${title ?? ''}'}|${batch ?? '*'}';
  String get key => keyOf(dateKey, slotId, batch, subjectName);

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'slotId': slotId,
        'subjectId': subjectId,
        'subjectName': subjectName,
        'timeLabel': timeLabel,
        'batch': batch,
        'lectureNo': lectureNo,
        'className': className,
        'section': section,
        'year': year,
        'entries': entries.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory RollCall.fromJson(Map<String, dynamic> j) {
    final raw = j['entries'] as List? ?? const [];
    final entries = <RollEntry>[];
    for (final e in raw) {
      try {
        entries.add(RollEntry.fromJson(Map<String, dynamic>.from(e as Map)));
      } catch (_) {}
    }
    return RollCall(
      id: j['id'] as String,
      dateKey: j['dateKey'] as String,
      slotId: j['slotId'] as String?,
      subjectId: j['subjectId'] as String?,
      subjectName: j['subjectName'] as String? ?? 'Class',
      timeLabel: j['timeLabel'] as String?,
      batch: j['batch'] as String?,
      lectureNo: j['lectureNo'] as int?,
      className: j['className'] as String?,
      section: j['section'] as String?,
      year: j['year'] as String?,
      entries: entries,
      updatedAt: j['updatedAt'] == null ? DateTime.now() : DateTime.parse(j['updatedAt'] as String),
    );
  }
}
