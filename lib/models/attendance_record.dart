enum AttendanceStatus { present, absent, notHeld }

/// One entry per (real calendar date, subject). Deliberately keyed by an
/// actual date rather than by weekday — a lecture can be cancelled on one
/// specific Tuesday without affecting any other Tuesday, so attendance has
/// to live outside the weekday-based schedule model.
class AttendanceRecord {
  final String dateKey; // "yyyy-MM-dd", see utils/date_key.dart
  final String subjectId;
  final AttendanceStatus status;

  const AttendanceRecord({
    required this.dateKey,
    required this.subjectId,
    required this.status,
  });

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'subjectId': subjectId,
        'status': status.name,
      };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      dateKey: json['dateKey'],
      subjectId: json['subjectId'],
      status: AttendanceStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => AttendanceStatus.present,
      ),
    );
  }
}
