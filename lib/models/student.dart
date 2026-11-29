/// A student on the class roster (used by the CR roll-call tools).
class Student {
  final String id;
  final String roll; // "12", "21CS045" ...
  final String name;
  final String? batch; // lab batch, e.g. "B1"; null = no batch

  const Student({required this.id, required this.roll, required this.name, this.batch});

  Student copyWith({String? roll, String? name, String? batch, bool clearBatch = false}) => Student(
        id: id,
        roll: roll ?? this.roll,
        name: name ?? this.name,
        batch: clearBatch ? null : (batch ?? this.batch),
      );

  Map<String, dynamic> toJson() => {'id': id, 'roll': roll, 'name': name, 'batch': batch};

  factory Student.fromJson(Map<String, dynamic> json) => Student(
        id: json['id'] as String,
        roll: (json['roll'] as Object).toString(),
        name: json['name'] as String? ?? '',
        batch: json['batch'] as String?,
      );
}

/// Natural roll-number order: 2 < 10 < 21CS045 (numbers numerically first).
int compareRolls(String a, String b) {
  final x = int.tryParse(a), y = int.tryParse(b);
  if (x != null && y != null) return x.compareTo(y);
  if (x != null) return -1;
  if (y != null) return 1;
  return a.toLowerCase().compareTo(b.toLowerCase());
}
