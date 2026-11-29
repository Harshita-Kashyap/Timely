import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/exam.dart';
import '../theme/app_theme.dart';

/// Home-screen summary of the next upcoming exam (students).
class NextExamCard extends StatelessWidget {
  final Exam exam;
  final String? subjectName;
  final VoidCallback onTap;
  const NextExamCard({super.key, required this.exam, this.subjectName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = exam.daysUntil(DateTime.now());
    final urgent = days <= 2;
    final accent = urgent ? scheme.error : scheme.tertiary;
    final detail = [
      DateFormat('EEE, d MMM').format(exam.date),
      exam.timeLabel,
      exam.venue,
    ].whereType<String>().join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.assignment_outlined, color: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Next exam · ${exam.type.label}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
                  const SizedBox(height: 2),
                  Text(
                    subjectName == null ? exam.title : '${exam.title} · $subjectName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.outline)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(countdownLabel(days),
                style: TextStyle(fontWeight: FontWeight.w800, color: accent)),
          ],
        ),
      ),
    );
  }
}
