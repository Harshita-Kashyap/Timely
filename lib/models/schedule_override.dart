/// A one-off change to the weekly timetable for a single date + slot.
enum OverrideType {
  cancelled, // class not happening
  replaced, // another subject takes the slot (swap / substitution)
  extra, // additional class in a slot that is normally empty
}

class ScheduleOverride {
  final String id;
  final String dateKey;
  final String slotId;
  final OverrideType type;
  final String? subjectId; // null for cancelled

  const ScheduleOverride({
    required this.id,
    required this.dateKey,
    required this.slotId,
    required this.type,
    this.subjectId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateKey': dateKey,
        'slotId': slotId,
        'type': type.name,
        'subjectId': subjectId,
      };

  factory ScheduleOverride.fromJson(Map<String, dynamic> json) => ScheduleOverride(
        id: json['id'] as String,
        dateKey: json['dateKey'] as String,
        slotId: json['slotId'] as String,
        type: OverrideType.values.firstWhere((t) => t.name == json['type']),
        subjectId: json['subjectId'] as String?,
      );
}
