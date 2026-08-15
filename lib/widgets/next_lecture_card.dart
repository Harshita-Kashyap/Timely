import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../providers/timetable_provider.dart';
import '../models/subject.dart';
import '../models/lecture.dart';
import '../models/timeslot.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';

class NextLectureCard extends StatelessWidget {
  final TimetableProvider provider;

  /// Injected rather than importing HolidayProvider directly, so this
  /// widget still works standalone if a caller doesn't care about holidays.
  final bool Function(String dateKey)? isHoliday;

  const NextLectureCard({super.key, required this.provider, this.isHoliday});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final scheme = Theme.of(context).colorScheme;

    Subject? nextSubject;
    TimeSlot? nextSlot;
    DateTime? lectureDate;

    final currentSlot = provider.getCurrentSlot();

    for (int offset = 0; offset < 7; offset++) {
      final checkingDate = now.add(Duration(days: offset));

      if (isHoliday?.call(dateKey(checkingDate)) ?? false) continue;

      // DateTime.weekday (Mon=1..Sun=7) is locale-independent, unlike
      // matching against an English weekday name string.
      final weekDay = WeekDay.values[checkingDate.weekday - 1];

      if (!provider.days.contains(weekDay)) continue;

      int startIndex = 0;
      if (offset == 0 && currentSlot != null) {
        startIndex = provider.slots.indexWhere((s) => s.id == currentSlot.id) + 1;
      }

      for (int i = startIndex; i < provider.slots.length; i++) {
        final slot = provider.slots[i];
        if (slot.isBreak) continue;

        final subject = provider.getSubjectAt(weekDay, slot.id);
        if (subject != null) {
          nextSubject = subject;
          nextSlot = slot;
          lectureDate = checkingDate;
          break;
        }
      }

      if (nextSubject != null) break;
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
