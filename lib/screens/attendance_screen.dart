import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/attendance_record.dart';
import '../models/lecture.dart';
import '../models/lecture_log.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/lecture_log_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../utils/pending_attendance.dart';
import '../utils/schedule_lookup.dart';
import '../widgets/animations.dart';
import '../widgets/day_changes.dart';
import '../widgets/lecture_log_sheet.dart';
import '../widgets/override_actions.dart';
import '../widgets/premium.dart';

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
    _date = DateTime(d.year, d.month, d.day);
  }

  bool get _isToday {
    final now = DateTime.now();
    return _date.year == now.year && _date.month == now.month && _date.day == now.day;
  }

  void _shift(int days) =>
      setState(() => _date = DateTime(_date.year, _date.month, _date.day + days));

  Future<void> _pickDate(DateTime? semesterStart) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var first = semesterStart ?? today.subtract(const Duration(days: 365 * 2));
    // showDatePicker asserts firstDate <= initialDate <= lastDate.
    if (first.isAfter(_date)) first = _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: first,
      lastDate: today,
      helpText: 'Mark attendance for',
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
  }

  void _bulk(
    AttendanceProvider attendance,
    String key,
    List<(TimeSlot, Subject)> entries,
    AttendanceStatus status,
  ) {
    final before = attendance.recordsForDate(key);
    attendance.setStatusForMany(key, entries.map((e) => (e.$1.id, e.$2.id)), status);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(
            'Marked ${entries.length} ${entries.length == 1 ? 'class' : 'classes'} '
            '${status == AttendanceStatus.present ? 'present' : 'absent'}'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => attendance.replaceDate(key, before),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();
    final logs = context.watch<LectureLogProvider>();
    final overrides = context.watch<OverrideProvider>();
    final scheme = Theme.of(context).colorScheme;
    final isTeacher = timetable.role == UserRole.teacher;

    final key = dateKey(_date);
    final isHoliday = holidays.isHoliday(key);
    final holidayLabel = holidays.holidayFor(key)?.label;
    final entries = entriesForDate(timetable, _date, isHoliday: isHoliday, overrides: overrides);
    final missing = unmarkedDates(
      timetable: timetable,
      attendance: attendance,
      isHoliday: holidays.isHoliday,
      overrides: overrides,
    ).where((d) => dateKey(d) != key).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timely · Attendance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'Add extra class',
            onPressed: () => addExtraClass(context, dateKey: key, date: _date),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: 'Pick a date',
            onPressed: () => _pickDate(timetable.semesterStartDate),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        // Swipe between days: right = previous, left = next (not into the future).
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v > 300) _shift(-1);
          if (v < -300 && !_isToday) _shift(1);
        },
        child: Column(
          children: [
            _DateHeader(
              date: _date,
              isToday: _isToday,
              onPrevious: () => _shift(-1),
              onNext: _isToday ? null : () => _shift(1),
              onPickDate: () => _pickDate(timetable.semesterStartDate),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: DayChangesStrip(date: _date, editable: true),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              child: missing.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : _MissingDaysBar(
                      days: missing,
                      onTap: (d) => setState(() => _date = d),
                    ),
            ),
            if (entries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const FittedBox(child: Text('All present')),
                        onPressed: () => _bulk(attendance, key, entries, AttendanceStatus.present),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const FittedBox(child: Text('All absent')),
                        onPressed: () => _bulk(attendance, key, entries, AttendanceStatus.absent),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOut,
                transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
                child: KeyedSubtree(
                  key: ValueKey(key),
                  child: entries.isEmpty
                      ? Center(
                          child: isHoliday
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.celebration_outlined,
                                        size: 40, color: Colors.orange),
                                    const SizedBox(height: AppSpace.md),
                                    Text(holidayLabel ?? 'Holiday',
                                        style: const TextStyle(
                                            fontSize: 16, fontWeight: FontWeight.w700)),
                                  ],
                                )
                              : Text('No classes scheduled on this day',
                                  style: TextStyle(color: scheme.outline)),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                              AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                          itemBuilder: (context, i) {
                            final (slot, subject) = entries[i];
                            final log = logs.logFor(key, slot.id);
                            return FadeSlideIn(
                              index: i,
                              child: _ClassTile(
                                slot: slot,
                                subject: subject,
                                occurrence: timetable.getOccurrenceTypeAt(
                                    WeekDay.values[_date.weekday - 1], slot.id),
                                status: attendance.statusFor(key, slot.id),
                                onChanged: (s) =>
                                    attendance.setStatus(key, slot.id, subject.id, s),
                                onClear: () => attendance.clearStatus(key, slot.id),
                                onCancel: () => cancelClass(context, dateKey: key, slot: slot, subject: subject),
                                onReplace: () => replaceClass(context, dateKey: key, slot: slot, current: subject),
                                isTeacher: isTeacher,
                                log: log,
                                onNote: () => showLectureLogSheet(
                                  context,
                                  dateKey: key,
                                  date: _date,
                                  slot: slot,
                                  subject: subject,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingDaysBar extends StatelessWidget {
  final List<DateTime> days;
  final ValueChanged<DateTime> onTap;
  const _MissingDaysBar({required this.days, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.pending_actions_outlined, size: 16, color: Colors.orange),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${days.length} earlier ${days.length == 1 ? 'day has' : 'days have'} unmarked classes',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in days.take(6))
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(DateFormat('EEE d MMM').format(d),
                      style: TextStyle(fontSize: 12, color: scheme.onSurface)),
                  onPressed: () => onTap(d),
                ),
            ],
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
  final VoidCallback onPickDate;
  const _DateHeader({
    required this.date,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.md),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous day',
              onPressed: onPrevious),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onPickDate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(isToday ? 'Today' : DateFormat('EEEE').format(date),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 4),
                      Icon(Icons.expand_more, size: 18, color: scheme.outline),
                    ],
                  ),
                  Text(DateFormat('d MMM yyyy').format(date),
                      style: TextStyle(fontSize: 12, color: scheme.outline)),
                ],
              ),
            ),
          ),
          IconButton(
              icon: const Icon(Icons.chevron_right), tooltip: 'Next day', onPressed: onNext),
        ],
      ),
    );
  }
}

class _ClassTile extends StatelessWidget {
  final TimeSlot slot;
  final Subject subject;
  final LectureType? occurrence;
  final AttendanceStatus? status;
  final ValueChanged<AttendanceStatus> onChanged;
  final VoidCallback onClear;
  final VoidCallback onCancel;
  final VoidCallback onReplace;
  final bool isTeacher;
  final LectureLog? log;
  final VoidCallback onNote;

  const _ClassTile({
    required this.slot,
    required this.subject,
    required this.occurrence,
    required this.status,
    required this.onChanged,
    required this.onClear,
    required this.onCancel,
    required this.onReplace,
    required this.isTeacher,
    required this.log,
    required this.onNote,
  });

  Color _tint(ColorScheme scheme) {
    switch (status) {
      case AttendanceStatus.present:
        return Colors.green;
      case AttendanceStatus.absent:
        return Colors.red;
      case AttendanceStatus.notHeld:
        return Colors.amber.shade700;
      case null:
        return scheme.outlineVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final where = [subject.section, subject.roomOrLabNo].whereType<String>().join(' · ');
    final tint = _tint(scheme);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: status == null ? scheme.surface : tint.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: status == null ? 0.4 : 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 6, backgroundColor: AppTheme.subjectColor(subject.colorIndex)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(subject.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      if (occurrence == LectureType.lab) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.science_outlined, size: 14, color: scheme.outline),
                      ],
                    ]),
                    Text(
                      where.isEmpty ? slot.formattedTime : '${slot.formattedTime} · $where',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.outline),
                    ),
                  ],
                ),
              ),
              if (status != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Clear mark',
                  icon: Icon(Icons.restart_alt, size: 20, color: scheme.outline),
                  onPressed: onClear,
                ),
              if (isTeacher)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: log == null ? 'Add lecture note' : 'Edit lecture note',
                  icon: Icon(
                    log == null ? Icons.edit_note_outlined : Icons.edit_note,
                    color: log == null ? scheme.outline : scheme.primary,
                  ),
                  onPressed: onNote,
                ),
              PopupMenuButton<String>(
                tooltip: 'Class options',
                icon: Icon(Icons.more_vert, size: 20, color: scheme.outline),
                onSelected: (v) => v == 'cancel' ? onCancel() : onReplace(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'cancel', child: Text('Class cancelled')),
                  PopupMenuItem(value: 'replace', child: Text('Swap / substitute…')),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          _StatusButtons(status: status, onChanged: onChanged),
          if (isTeacher && log != null) ...[
            const SizedBox(height: AppSpace.sm),
            InkWell(onTap: onNote, child: LectureLogSummary(log: log!)),
          ],
        ],
      ),
    );
  }
}

/// Three equal buttons that never overflow, even at 320dp wide / large fonts.
/// Icons are dropped on very narrow cards; the selected one always shows a check.
class _StatusButtons extends StatelessWidget {
  final AttendanceStatus? status;
  final ValueChanged<AttendanceStatus> onChanged;
  const _StatusButtons({required this.status, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final icons = c.maxWidth >= 340;
      return Row(
        children: [
          _chip(context, AttendanceStatus.present, 'Present', Icons.check, Colors.green, icons),
          const SizedBox(width: 6),
          _chip(context, AttendanceStatus.absent, 'Absent', Icons.close, Colors.red, icons),
          const SizedBox(width: 6),
          _chip(context, AttendanceStatus.notHeld, 'Not held', Icons.event_busy, Colors.amber.shade800, icons),
        ],
      );
    });
  }

  Widget _chip(BuildContext context, AttendanceStatus value, String label, IconData icon, Color color, bool icons) {
    final scheme = Theme.of(context).colorScheme;
    final selected = status == value;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.18) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : scheme.outlineVariant),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Haptics.tap();
                onChanged(value);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icons || selected) ...[
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Icon(selected ? Icons.check_circle : icon,
                              key: ValueKey(selected), size: 15, color: selected ? color : scheme.outline),
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(label,
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? color : scheme.onSurface)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
