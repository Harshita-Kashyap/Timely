import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../utils/schedule_lookup.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';

class NextLectureCard extends StatelessWidget {
  final TimetableProvider provider;

  /// Injected rather than importing HolidayProvider directly, so this
  /// widget still works standalone if a caller doesn't care about holidays.
  final bool Function(String dateKey)? isHoliday;

  final OverrideProvider? overrides;

  const NextLectureCard({super.key, required this.provider, this.isHoliday, this.overrides});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;

    Subject? nextSubject;
    TimeSlot? nextSlot;
    DateTime? lectureDate;

    // Today's lectures that have not started yet + the next 7 days. (The old
    // loop could report a lecture that had already ended earlier today, and
    // ignored cancelled / replaced / extra classes.)
    for (int offset = 0; offset <= 7 && nextSubject == null; offset++) {
      final d = DateTime(now.year, now.month, now.day + offset);
      final entries = entriesForDate(
        provider,
        d,
        isHoliday: isHoliday?.call(dateKey(d)) ?? false,
        overrides: overrides,
      );
      for (final (slot, subject) in entries) {
        final start = DateTime(d.year, d.month, d.day, slot.startTime.hour, slot.startTime.minute);
        if (offset == 0 && !start.isAfter(now)) continue;
        nextSubject = subject;
        nextSlot = slot;
        lectureDate = d;
        break;
      }
    }

    if (nextSubject == null || nextSlot == null || lectureDate == null) {
      return const SizedBox();
    }

    final formattedDate = DateFormat('EEEE, d MMM').format(lectureDate);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.subjectColor(nextSubject.colorIndex),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "NEXT UP",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                    color: scheme.outline,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  nextSubject.name,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  "$formattedDate · ${nextSlot.formattedTime}",
                  style: TextStyle(fontSize: 12.5, color: scheme.outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
