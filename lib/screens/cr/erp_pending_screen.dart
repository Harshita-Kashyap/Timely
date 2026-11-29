import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/lecture_log.dart';
import '../../providers/lecture_log_provider.dart';
import '../../providers/roll_call_provider.dart';
import '../../services/share_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/erp_pending.dart';
import '../../widgets/animations.dart';
import '../../widgets/premium.dart';

/// Attendance sheets taken in Timely that still need entering in the ERP.
/// Timely is a helper beside the ERP: copy the absentees, enter them there,
/// tick "uploaded".
class ErpPendingScreen extends StatelessWidget {
  const ErpPendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<RollCallProvider>().all;
    final logs = context.watch<LectureLogProvider>();
    final scheme = Theme.of(context).colorScheme;
    final pending = erpPending(
      calls: calls,
      hasTag: logs.hasTag,
      now: DateTime.now(),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('To upload to ERP')),
      body: pending.isEmpty
          ? const EmptyState(
              icon: Icons.cloud_done_outlined,
              title: 'All caught up',
              hint: 'Every attendance sheet from the last 30 days is marked as uploaded.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
              itemCount: pending.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final c = pending[i];
                final absentRolls = c.absentees.map((e) => e.roll).join(', ');
                return FadeSlideIn(
                  index: i < 8 ? i : 0,
                  dy: 8,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.subjectName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text(
                          [
                            DateFormat('EEE, d MMM').format(DateTime.parse(c.dateKey)),
                            if (c.timeLabel != null) c.timeLabel!,
                            if (c.batch != null) 'Batch ${c.batch}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, color: scheme.outline),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c.absentCount == 0 ? 'Everyone present (${c.total})' : 'Absent (${c.absentCount}): $absentRolls',
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Row(children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.copy, size: 18),
                              label: const FittedBox(child: Text('Copy absentees')),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await ShareService.copy(c.absentCount == 0 ? 'None' : absentRolls);
                                messenger.showSnackBar(const SnackBar(content: Text('Copied — paste it in the ERP')));
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              icon: const Icon(Icons.cloud_done_outlined, size: 18),
                              label: const FittedBox(child: Text('Mark uploaded')),
                              onPressed: () {
                                Haptics.confirm();
                                logs.addTag(c.dateKey, c.slotId!, c.subjectId ?? '', LogTag.erpUploaded);
                              },
                            ),
                          ),
                        ]),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
