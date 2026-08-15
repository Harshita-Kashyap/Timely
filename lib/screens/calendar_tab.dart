import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/holiday_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../utils/schedule_lookup.dart';

/// Body-only version of what used to be CalendarScreen. RootShell supplies
/// the Scaffold/AppBar/FAB; this widget also exposes the currently
/// selected day upward via [onSelectedDayChanged] so RootShell's FAB
/// ("Mark holiday") knows which day to act on.
class CalendarTab extends StatefulWidget {
  final void Function(DateTime day)? onSelectedDayChanged;

  const CalendarTab({super.key, this.onSelectedDayChanged});

  @override
  State<CalendarTab> createState() => CalendarTabState();
}

class CalendarTabState extends State<CalendarTab> {
  late DateTime _focusedDay;
  late DateTime selectedDay;
  CalendarFormat _format = CalendarFormat.month;

  final DateTime _firstDay = DateTime.now().subtract(const Duration(days: 365));
  final DateTime _lastDay = DateTime.now().add(const Duration(days: 365));

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedDay = now;
    selectedDay = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onSelectedDayChanged?.call(selectedDay);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TimetableProvider>();
    final holidays = context.watch<HolidayProvider>();
    final scheme = Theme.of(context).colorScheme;

    final selectedKey = dateKey(selectedDay);
    final selectedIsHoliday = holidays.isHoliday(selectedKey);
    final selectedHolidayLabel = holidays.holidayFor(selectedKey)?.label;
    final entries = entriesForDate(provider, selectedDay, isHoliday: selectedIsHoliday);

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
          ),
          clipBehavior: Clip.antiAlias,
          child: TableCalendar<(TimeSlot, Subject)>(
            firstDay: _firstDay,
            lastDay: _lastDay,
            focusedDay: _focusedDay,
            currentDay: DateTime.now(),
            calendarFormat: _format,
            selectedDayPredicate: (day) => isSameDay(selectedDay, day),
            eventLoader: (day) => entriesForDate(
              provider,
              day,
              isHoliday: holidays.isHoliday(dateKey(day)),
            ),
            onDaySelected: (selected, focused) {
              setState(() {
                selectedDay = DateTime(selected.year, selected.month, selected.day);
                _focusedDay = focused;
              });
              widget.onSelectedDayChanged?.call(selectedDay);
            },
            onFormatChanged: (format) => setState(() => _format = format),
            onPageChanged: (focused) => _focusedDay = focused,
            startingDayOfWeek: StartingDayOfWeek.monday,
            headerStyle: const HeaderStyle(
              formatButtonShowsNext: false,
              titleCentered: true,
              formatButtonDecoration: BoxDecoration(),
            ),
            calendarStyle: CalendarStyle(
              outsideDaysVisible: false,
              todayDecoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.25),
                shape: BoxShape.circle,
              ),
              selectedDecoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
              markerDecoration: BoxDecoration(
                color: scheme.secondary,
                shape: BoxShape.circle,
              ),
              markersMaxCount: 1,
            ),
            calendarBuilders: CalendarBuilders(
              // Holiday dates get a distinct look (soft orange fill) laid
              // under the default cell content, rather than replacing it
              // outright — today/selected decorations still show through.
              defaultBuilder: (context, day, focusedDay) {
                if (!holidays.isHoliday(dateKey(day))) return null;
                return Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text('${day.day}'),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('EEEE, d MMMM').format(selectedDay),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              if (selectedIsHoliday)
                TextButton.icon(
                  onPressed: () => holidays.unmark(selectedDay),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text("Remove holiday"),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: Colors.orange.shade800,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Expanded(
          child: selectedIsHoliday
              ? _HolidayBanner(label: selectedHolidayLabel)
              : entries.isEmpty
                  ? Center(
                      child: Text(
                        "No classes on this day",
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
                        return Container(
                          padding: const EdgeInsets.all(AppSpace.md),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border(
                              left: BorderSide(
                                color: AppTheme.subjectColor(subject.colorIndex),
                                width: 3,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      subject.name,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    if (subject.section != null || subject.roomOrLabNo != null)
                                      Text(
                                        [subject.section, subject.roomOrLabNo]
                                            .whereType<String>()
                                            .join(' · '),
                                        style: TextStyle(fontSize: 12, color: scheme.outline),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                slot.formattedTime,
                                style: TextStyle(fontSize: 12.5, color: scheme.outline),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _HolidayBanner extends StatelessWidget {
  final String? label;
  const _HolidayBanner({this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.celebration_outlined, size: 40, color: Colors.orange),
            const SizedBox(height: AppSpace.md),
            Text(
              label == null ? "Holiday" : label!,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              "No classes scheduled",
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
