import 'package:intl/intl.dart';
import '../models/exam.dart';
import '../models/roll_call.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import 'roll_call_stats.dart';

enum RollMessageStyle { absenteesNames, absenteesRolls, presentees, full }

String _who(RollEntry e, bool names) =>
    (names && e.name.isNotEmpty) ? '${e.roll} – ${e.name}' : e.roll;

String _header(String? className) =>
    (className == null || className.trim().isEmpty) ? '' : ' — ${className.trim()}';

/// WhatsApp-friendly text (WhatsApp renders *bold*). Plain, short, no clutter.
String formatRollCallMessage(RollCall c, {RollMessageStyle style = RollMessageStyle.absenteesNames, String? className}) {
  final date = DateFormat('EEE, d MMM yyyy').format(DateTime.parse(c.dateKey));
  final b = StringBuffer();
  b.writeln('📋 *Attendance*${_header(className)}');
  b.writeln('*${c.subjectName}*');
  b.writeln('🗓 $date${c.timeLabel == null ? '' : ' · ${c.timeLabel}'}');
  if (c.batch != null) b.writeln('👥 Batch ${c.batch}');
  b.writeln('✅ Present: ${c.presentCount}   ❌ Absent: ${c.absentCount}   (Total ${c.total})');
  b.writeln();

  void list(String title, List<RollEntry> items, bool names) {
    if (items.isEmpty) return;
    b.writeln('*$title (${items.length}):*');
    if (names) {
      for (final e in items) {
        b.writeln(_who(e, true));
      }
    } else {
      b.writeln(items.map((e) => e.roll).join(', '));
    }
    b.writeln();
  }

  switch (style) {
    case RollMessageStyle.absenteesNames:
      c.absentCount == 0 ? b.writeln('🎉 Everyone present') : list('Absent', c.absentees, true);
    case RollMessageStyle.absenteesRolls:
      c.absentCount == 0 ? b.writeln('🎉 Everyone present') : list('Absent', c.absentees, false);
    case RollMessageStyle.presentees:
      list('Present', c.presentees, true);
    case RollMessageStyle.full:
      list('Present', c.presentees, true);
      list('Absent', c.absentees, true);
  }
  return b.toString().trimRight();
}

/// "Tomorrow's schedule" message for the class group.
/// [changes] are human lines such as "❌ Maths (10:00 AM) cancelled".
String formatDayScheduleMessage(
  DateTime date,
  List<(TimeSlot, Subject)> entries, {
  List<String> changes = const [],
  String? holidayLabel,
  bool isHoliday = false,
  String? className,
}) {
  final b = StringBuffer();
  b.writeln('📅 *Schedule*${_header(className)}');
  b.writeln(DateFormat('EEEE, d MMM yyyy').format(date));
  b.writeln();
  if (isHoliday) {
    b.writeln('🎉 Holiday${holidayLabel == null ? '' : ' — $holidayLabel'}');
  } else if (entries.isEmpty) {
    b.writeln('No classes.');
  } else {
    for (final (slot, subject) in entries) {
      final where = [subject.section, subject.roomOrLabNo].whereType<String>().join(' · ');
      b.writeln('• ${slot.formattedTime}  *${subject.name}*${where.isEmpty ? '' : ' ($where)'}');
    }
  }
  if (changes.isNotEmpty) {
    b.writeln();
    b.writeln('*Changes:*');
    for (final c in changes) {
      b.writeln(c);
    }
  }
  return b.toString().trimRight();
}

String formatExamScheduleMessage(List<Exam> exams, String? Function(String subjectId) subjectName, {String? className}) {
  final b = StringBuffer();
  b.writeln('📝 *Exam schedule*${_header(className)}');
  b.writeln();
  if (exams.isEmpty) b.writeln('No upcoming exams.');
  for (final e in exams) {
    final subj = e.subjectId == null ? null : subjectName(e.subjectId!);
    b.writeln('*${e.title}*${subj == null ? '' : ' ($subj)'} · ${e.type.label}');
    b.writeln('🗓 ${DateFormat('EEE, d MMM').format(e.date)}'
        '${e.timeLabel == null ? '' : ' · ${e.timeLabel}'}'
        '${e.venue == null ? '' : ' · ${e.venue}'}');
    if (e.notes != null) b.writeln('📚 ${e.notes}');
    b.writeln();
  }
  return b.toString().trimRight();
}

String formatDefaultersMessage(List<StudentStat> items, double target, {String? subjectName, String? className}) {
  final b = StringBuffer();
  b.writeln('⚠️ *Attendance below ${target.toStringAsFixed(0)}%*${_header(className)}');
  if (subjectName != null) b.writeln(subjectName);
  b.writeln();
  if (items.isEmpty) b.writeln('🎉 Nobody is below the target.');
  for (final s in items) {
    b.writeln('${s.roll}${s.name.isEmpty ? '' : ' – ${s.name}'}: '
        '${s.percent!.toStringAsFixed(0)}% (${s.present}/${s.held})');
  }
  return b.toString().trimRight();
}
