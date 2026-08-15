/// A single calendar date marked as a holiday/off day. A range (e.g. a
/// week-long break) is stored as one Holiday per date rather than a
/// start/end pair — that keeps every lookup a simple O(1) "is this date a
/// holiday" check instead of needing range-overlap logic everywhere a
/// holiday might matter (calendar, attendance, eventually notes).
class Holiday {
  final String dateKey; // "yyyy-MM-dd"
  final String? label; // e.g. "Diwali", "Semester break" — optional

  const Holiday({required this.dateKey, this.label});

  Map<String, dynamic> toJson() => {'dateKey': dateKey, 'label': label};

  factory Holiday.fromJson(Map<String, dynamic> json) {
    return Holiday(dateKey: json['dateKey'], label: json['label']);
  }
}
