import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/override_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../utils/bunk_planner.dart';
import '../widgets/animations.dart';
import '../widgets/premium.dart';

/// "What if I skip these?" — tick the classes you might miss and watch the
/// projected percentage of every subject update live.
class BunkPlannerScreen extends StatefulWidget {
  const BunkPlannerScreen({super.key});
  @override
  State<BunkPlannerScreen> createState() => _BunkPlannerScreenState();
}

class _BunkPlannerScreenState extends State<BunkPlannerScreen> {
  int _days = 14;
  final Set<String> _skip = {};

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final attendance = context.watch<AttendanceProvider>();
    final holidays = context.watch<HolidayProvider>();
    final overrides = context.watch<OverrideProvider>();
    final scheme = Theme.of(context).colorScheme;
    final target = attendance.targetPercent;

    final classes = upcomingClasses(
      timetable: timetable,
      attendance: attendance,
      isHoliday: holidays.isHoliday,
      overrides: overrides,
      now: DateTime.now(),
      days: _days,
    );
    final ids = classes.map((c) => c.id).toSet();
    _skip.retainWhere(ids.contains);
    final projections = projectBunks(classes: classes, skipIds: _skip, countsFor: attendance.countsFor);

    // Overall projection across all subjects.
    var held = 0, attended = 0;
    for (final p in projections) {
      held += p.held + p.attending + p.skipped;
      attended += p.attended + p.attending;
    }
    // subjects with no upcoming class still count toward overall
    final shown = projections.map((p) => p.subjectId).toSet();
    for (final s in timetable.subjects) {
      if (shown.contains(s.id)) continue;
      final c = attendance.countsFor(s.id);
      held += c.held;
      attended += c.attended;
    }
    final overall = percentOf(attended, held);

    return Scaffold(
      appBar: AppBar(title: const Text('Plan bunks')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
            child: Row(children: [
              for (final d in const [7, 14, 30])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('Next $d days'),
                    selected: _days == d,
                    onSelected: (_) => setState(() => _days = d),
                  ),
                ),
              const Spacer(),
              if (_skip.isNotEmpty) TextButton(onPressed: () => setState(_skip.clear), child: const Text('Reset')),
            ]),
          ),
          // Live projection
          if (projections.isNotEmpty)
            SizedBox(
              height: 112,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                children: [
                  _ProjectionCard(name: 'Overall', current: null, projected: overall, target: target, note: '${_skip.length} skipped'),
                  for (final p in projections)
                    _ProjectionCard(
                      name: p.name,
                      current: p.current,
                      projected: p.projected,
                      target: target,
                      note: p.skipped == 0 ? 'attending ${p.attending}' : 'skipping ${p.skipped} of ${p.skipped + p.attending}',
                    ),
                ],
              ),
            ),
          const SizedBox(height: AppSpace.sm),
          Expanded(
            child: classes.isEmpty
                ? const EmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No upcoming classes',
                    hint: 'Nothing is scheduled in this period (or everything is already marked).',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
                    itemCount: classes.length,
                    itemBuilder: (context, i) {
                      final c = classes[i];
                      final header = i == 0 || classes[i - 1].date != c.date;
                      final skipping = _skip.contains(c.id);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (header)
                            Padding(
                              padding: const EdgeInsets.only(top: 10, bottom: 6),
                              child: Text(DateFormat('EEEE, d MMM').format(c.date),
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: scheme.outline)),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Pressable(
                              onTap: () => setState(() => skipping ? _skip.remove(c.id) : _skip.add(c.id)),
                              child: AnimatedContainer(
                                duration: AppMotion.base,
                                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
                                decoration: BoxDecoration(
                                  color: skipping ? AppTheme.danger.withValues(alpha: 0.10) : scheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: skipping ? AppTheme.danger.withValues(alpha: 0.6) : scheme.outlineVariant),
                                ),
                                child: Row(children: [
                                  CircleAvatar(radius: 6, backgroundColor: AppTheme.subjectColor(c.subject.colorIndex)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(c.subject.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text(c.slot.formattedTime, style: TextStyle(fontSize: 12, color: scheme.outline)),
                                    ]),
                                  ),
                                  AnimatedSwitcher(
                                    duration: AppMotion.fast,
                                    child: Text(skipping ? 'SKIP' : 'ATTEND',
                                        key: ValueKey(skipping),
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: skipping ? AppTheme.danger : AppTheme.success)),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProjectionCard extends StatelessWidget {
  final String name;
  final double? current;
  final double? projected;
  final double target;
  final String note;
  const _ProjectionCard({required this.name, required this.current, required this.projected, required this.target, required this.note});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = projected;
    final color = p == null ? scheme.outline : (p < target ? AppTheme.danger : AppTheme.success);
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withValues(alpha: 0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const Spacer(),
          if (p == null)
            Text('—', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color))
          else
            AnimatedNumberText(value: p, suffix: '%', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
          Text(
            current == null ? note : 'now ${current!.toStringAsFixed(0)}% · $note',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: scheme.outline),
          ),
        ],
      ),
    );
  }
}
