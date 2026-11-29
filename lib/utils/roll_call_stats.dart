import '../models/roll_call.dart';
import '../models/student.dart';

class StudentStat {
  final String studentId;
  final String roll;
  final String name;
  final int held;
  final int present;
  const StudentStat(this.studentId, this.roll, this.name, this.held, this.present);
  double? get percent => held == 0 ? null : present / held * 100;
}

/// Per-student totals over the given saved roll calls (optionally one subject).
/// A student only counts for sheets they were part of (e.g. their lab batch).
List<StudentStat> computeStudentStats(Iterable<RollCall> calls, {String? subjectId}) {
  final held = <String, int>{}, present = <String, int>{};
  final info = <String, RollEntry>{};
  for (final c in calls) {
    if (subjectId != null && c.subjectId != subjectId) continue;
    for (final e in c.entries) {
      info[e.studentId] = e;
      held[e.studentId] = (held[e.studentId] ?? 0) + 1;
      if (e.present) present[e.studentId] = (present[e.studentId] ?? 0) + 1;
    }
  }
  final out = [
    for (final id in held.keys)
      StudentStat(id, info[id]!.roll, info[id]!.name, held[id]!, present[id] ?? 0),
  ]..sort((a, b) => compareRolls(a.roll, b.roll));
  return out;
}

List<StudentStat> defaulters(List<StudentStat> stats, double target) =>
    stats.where((s) => s.percent != null && s.percent! < target).toList()
      ..sort((a, b) => a.percent!.compareTo(b.percent!));

String _csv(String v) => '"${v.replaceAll('"', '""')}"';

/// Excel-friendly CSV: roll,name,held,present,percent.
String statsToCsv(List<StudentStat> stats) {
  final b = StringBuffer('Roll,Name,Classes,Present,Percent\n');
  for (final s in stats) {
    b.writeln('${_csv(s.roll)},${_csv(s.name)},${s.held},${s.present},'
        '${s.percent == null ? '' : s.percent!.toStringAsFixed(1)}');
  }
  return b.toString();
}
