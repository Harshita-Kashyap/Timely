enum AttendanceStatus { present, absent, notHeld }

/// One mark for ONE lecture (a specific slot on a specific date).
///
/// [slotId] is null only for records written by app versions before
/// slot-level attendance; [AttendanceProvider.migrateLegacy] upgrades them.
class AttendanceRecord {
  final String dateKey; // "yyyy-MM-dd"
  final String subjectId;
  final String? slotId;
  final AttendanceStatus status;

  const AttendanceRecord({
    required this.dateKey,
    required this.subjectId,
    this.slotId,
    required this.status,
  });

  static String legacySlotFor(String subjectId) => '_legacy:$subjectId';

  AttendanceRecord copyWith({
    String? subjectId,
    String? slotId,
    AttendanceStatus? status,
  }) =>
      AttendanceRecord(
        dateKey: dateKey,
        subjectId: subjectId ?? this.subjectId,
        slotId: slotId ?? this.slotId,
        status: status ?? this.status,
      );

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'subjectId': subjectId,
        'slotId': slotId,
        'status': status.name,
      };

  /// Throws on an unknown status (the row is then skipped) instead of
  /// silently turning garbage into "present", which would inflate attendance.
  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      dateKey: json['dateKey'] as String,
      subjectId: json['subjectId'] as String,
      slotId: json['slotId'] as String?,
      status: AttendanceStatus.values.firstWhere((e) => e.name == json['status']),
    );
  }
}
