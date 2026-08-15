import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/attendance_record.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../utils/schedule_lookup.dart';

/// Mark attendance for one specific date — defaults to today (this is what
/// both the manual "Add attendance" entry point and the daily notification
/// open), but the arrows let you correct a previous day too.
class AttendanceScreen extends StatefulWidget {
  final DateTime? date;

  const AttendanceScreen({super.key, this.date});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final d = widget.date ?? DateTime.now();
    _date = DateTime(d.year, d.month, d.day); // strip time-of-day
  }

  bool get _isToday {
    final now = DateTime.now();
    return _date.year == now.year && _date.month == now.month && _date.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();
    final scheme = Theme.of(context).colorScheme;

    final key = dateKey(_date);
    final isHoliday = holidays.isHoliday(key);
    final holidayLabel = holidays.holidayFor(key)?.label;

    // Every non-break slot that has a subject on this weekday.
    final entries = entriesForDate(timetable, _date, isHoliday: isHoliday);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Attendance"),
      ),
      body: Column(
        children: [
          _DateHeader(
            date: _date,
            isToday: _isToday,
            onPrevious: () => setState(() => _date = _date.subtract(const Duration(days: 1))),
            onNext: _isToday
                ? null
                : () => setState(() => _date = _date.add(const Duration(days: 1))),
          ),
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text("Mark all present"),
                      onPressed: () => attendance.setStatusForMany(
                        key,
                        entries.map((e) => e.$2.id),
                        AttendanceStatus.present,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text("Mark all absent"),
                      onPressed: () => attendance.setStatusForMany(
                        key,
                        entries.map((e) => e.$2.id),
                        AttendanceStatus.absent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: isHoliday
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.celebration_outlined, size: 40, color: Colors.orange),
                              const SizedBox(height: AppSpace.md),
                              Text(
                                holidayLabel == null ? "Holiday" : holidayLabel,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                            ],
                          )
                        : Text(
                      "No classes scheduled on this day",
                      style: TextStyle(color: scheme.outline),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.lg,
                    ),
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: AppSpace.sm),
                    itemBuilder: (context, i) {
                      final (slot, subject) = entries[i];
                      final status = attendance.statusFor(key, subject.id);
                      return _SubjectAttendanceTile(
                        slot: slot,
                        subject: subject,
                        status: status,
                        onChanged: (newStatus) =>
                            attendance.setStatus(key, subject.id, newStatus),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  final DateTime date;
  final bool isToday;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  const _DateHeader({
    required this.date,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: onPrevious),
          Column(
            children: [
              Text(
                isToday ? "Today" : DateFormat('EEEE').format(date),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Text(
                DateFormat('d MMM yyyy').format(date),
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
              ),
            ],
          ),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: onNext),
        ],
      ),
    );
  }
}

class _SubjectAttendanceTile extends StatelessWidget {
  final TimeSlot slot;
  final Subject subject;
  final AttendanceStatus? status;
  final void Function(AttendanceStatus) onChanged;

  const _SubjectAttendanceTile({
    required this.slot,
    required this.subject,
    required this.status,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 6,
                backgroundColor: AppTheme.subjectColor(subject.colorIndex),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.name,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    Text(
                      slot.formattedTime,
                      style: TextStyle(fontSize: 12, color: scheme.outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          SegmentedButton<AttendanceStatus>(
            segments: const [
              ButtonSegment(
                value: AttendanceStatus.present,
                label: Text("Present"),
                icon: Icon(Icons.check, size: 16),
              ),
              ButtonSegment(
                value: AttendanceStatus.absent,
                label: Text("Absent"),
                icon: Icon(Icons.close, size: 16),
              ),
              ButtonSegment(
                value: AttendanceStatus.notHeld,
                label: Text("Not held"),
                icon: Icon(Icons.event_busy, size: 16),
              ),
            ],
            selected: status == null ? {} : {status!},
            emptySelectionAllowed: true,
            style: const ButtonStyle(
              visualDensity: VisualDensity.compact,
            ),
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) onChanged(selection.first);
            },
          ),
        ],
      ),
    );
  }
}
