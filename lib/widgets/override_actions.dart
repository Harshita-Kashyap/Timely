import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../utils/schedule_lookup.dart';

Future<Subject?> pickSubject(BuildContext context, List<Subject> subjects, {required String title}) {
  return showDialog<Subject>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(title),
      children: [
        if (subjects.isEmpty)
          const Padding(padding: EdgeInsets.all(20), child: Text('Add a subject first.')),
        for (final s in subjects)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, s),
            child: Text(s.name, style: const TextStyle(fontSize: 15)),
          ),
      ],
    ),
  );
}

/// "Class cancelled": removes it from the day (and any mark already made for
/// it, so it cannot count as held). Undo restores both.
void cancelClass(
  BuildContext context, {
  required String dateKey,
  required TimeSlot slot,
  required Subject subject,
}) {
  final overrides = context.read<OverrideProvider>();
  final attendance = context.read<AttendanceProvider>();
  final earlier = attendance.statusFor(dateKey, slot.id);
  overrides.cancel(dateKey, slot.id);
  attendance.clearStatus(dateKey, slot.id);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text('${subject.name} cancelled'),
      action: SnackBarAction(
        label: 'UNDO',
        onPressed: () {
          overrides.remove(dateKey, slot.id);
          if (earlier != null) attendance.setStatus(dateKey, slot.id, subject.id, earlier);
        },
      ),
    ));
}

/// Swap / substitution: another subject takes this slot on this date.
Future<void> replaceClass(
  BuildContext context, {
  required String dateKey,
  required TimeSlot slot,
  required Subject current,
}) async {
  final subjects = context.read<TimetableProvider>().subjects.where((s) => s.id != current.id).toList();
  final picked = await pickSubject(context, subjects, title: 'Replace ${current.name} with…');
  if (picked == null || !context.mounted) return;
  context.read<OverrideProvider>().replace(dateKey, slot.id, picked.id);
  // The old mark belonged to the old subject.
  context.read<AttendanceProvider>().clearStatus(dateKey, slot.id);
}

/// An additional class in a slot that is free on [date].
Future<void> addExtraClass(
  BuildContext context, {
  required String dateKey,
  required DateTime date,
}) async {
  final timetable = context.read<TimetableProvider>();
  final overrides = context.read<OverrideProvider>();
  final holidays = context.read<HolidayProvider>();
  final busy = entriesForDate(timetable, date, isHoliday: holidays.isHoliday(dateKey), overrides: overrides)
      .map((e) => e.$1.id)
      .toSet();
  final free = timetable.slots.where((s) => !s.isBreak && !busy.contains(s.id)).toList();
  if (free.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Every slot is already in use. Use "Swap / substitute" on a class instead.')));
    return;
  }
  final slot = await showDialog<TimeSlot>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('Extra class — which slot?'),
      children: [
        for (final s in free)
          SimpleDialogOption(onPressed: () => Navigator.pop(c, s), child: Text(s.formattedTime)),
      ],
    ),
  );
  if (slot == null || !context.mounted) return;
  final subject = await pickSubject(context, timetable.subjects, title: 'Extra class — which subject?');
  if (subject == null || !context.mounted) return;
  overrides.addExtra(dateKey, slot.id, subject.id);
}
