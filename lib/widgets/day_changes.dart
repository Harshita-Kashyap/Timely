import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/date_key.dart';
import '../utils/schedule_lookup.dart';

/// Shows today's one-off changes (cancelled / swapped / extra classes).
/// With [editable] each row has a button to undo that change.
class DayChangesStrip extends StatelessWidget {
  final DateTime date;
  final bool editable;
  const DayChangesStrip({super.key, required this.date, this.editable = false});

  @override
  Widget build(BuildContext context) {
    final overrides = context.watch<OverrideProvider>();
    final timetable = context.watch<TimetableProvider>();
    final key = dateKey(date);
    final items = overrides.forDate(key);
    final scheme = Theme.of(context).colorScheme;
    final order = {for (var i = 0; i < timetable.slots.length; i++) timetable.slots[i].id: i};
    items.sort((a, b) => (order[a.slotId] ?? 0).compareTo(order[b.slotId] ?? 0));

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      alignment: Alignment.topCenter,
      child: items.isEmpty
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppSpace.sm),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final o in items)
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(describeOverride(timetable, o, date),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        if (editable)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Undo this change',
                            icon: const Icon(Icons.undo, size: 18),
                            onPressed: () => overrides.remove(o.dateKey, o.slotId),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
