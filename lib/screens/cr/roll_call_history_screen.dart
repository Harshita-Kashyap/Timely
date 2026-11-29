import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/roll_call.dart';
import '../../providers/roll_call_provider.dart';
import '../../providers/roster_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations.dart';
import 'export_attendance_screen.dart';
import 'roll_call_screen.dart';

/// Attendance sheets saved on this phone (newest first).
class RollCallHistoryScreen extends StatefulWidget {
  const RollCallHistoryScreen({super.key});
  @override
  State<RollCallHistoryScreen> createState() => _RollCallHistoryScreenState();
}

class _RollCallHistoryScreenState extends State<RollCallHistoryScreen> {
  String? _subject;

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<RollCallProvider>();
    final roster = context.read<RosterProvider>();
    final scheme = Theme.of(context).colorScheme;
    final all = calls.all;
    final names = {for (final c in all) c.subjectName}.toList()..sort();
    if (_subject != null && !names.contains(_subject)) _subject = null;
    final list = all.where((c) => _subject == null || c.subjectName == _subject).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved attendance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExportAttendanceScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RollCallScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Take attendance'),
      ),
      body: all.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.fact_check_outlined, size: 56, color: scheme.outlineVariant),
                  const SizedBox(height: 12),
                  const Text('Nothing saved yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('Every attendance sheet you take is stored here on your phone.',
                      textAlign: TextAlign.center, style: TextStyle(color: scheme.outline)),
                ]),
              ),
            )
          : Column(
              children: [
                if (names.length > 1)
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: 6),
                      children: [
                        Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(label: const Text('All'), selected: _subject == null, onSelected: (_) => setState(() => _subject = null))),
                        for (final n in names)
                          Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(label: Text(n), selected: _subject == n, onSelected: (_) => setState(() => _subject = n))),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 96),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
                    itemBuilder: (context, i) {
                      final c = list[i];
                      final showHeader = i == 0 || list[i - 1].dateKey != c.dateKey;
                      return FadeSlideIn(
                        index: i < 8 ? i : 0,
                        dy: 8,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showHeader)
                              Padding(
                                padding: const EdgeInsets.only(top: 6, bottom: 6),
                                child: Text(DateFormat('EEEE, d MMM yyyy').format(DateTime.parse(c.dateKey)),
                                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: scheme.outline)),
                              ),
                            Dismissible(
                              key: ValueKey(c.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(16)),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
                              ),
                              onDismissed: (_) {
                                calls.delete(c.id);
                                ScaffoldMessenger.of(context)
                                  ..clearSnackBars()
                                  ..showSnackBar(SnackBar(
                                    content: const Text('Attendance sheet deleted'),
                                    action: SnackBarAction(label: 'UNDO', onPressed: () => calls.restore(c)),
                                  ));
                              },
                              child: _CallCard(
                                call: c,
                                onOpen: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RollCallScreen(existing: c))),
                                onShare: () => shareRollCall(context, c, roster.className),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _CallCard extends StatelessWidget {
  final RollCall call;
  final VoidCallback onOpen;
  final VoidCallback onShare;
  const _CallCard({required this.call, required this.onOpen, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = call.total == 0 ? 0.0 : call.presentCount / call.total;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(call.subjectName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(
                  [if (call.timeLabel != null) call.timeLabel!, if (call.batch != null) 'Batch ${call.batch}'].join(' · '),
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
                const SizedBox(height: 8),
                AnimatedProgressBar(value: pct, height: 5, color: Colors.green, background: Colors.red.withValues(alpha: 0.35)),
                const SizedBox(height: 4),
                Text('${call.presentCount} present · ${call.absentCount} absent · ${call.total} total',
                    style: TextStyle(fontSize: 12, color: scheme.outline)),
              ]),
            ),
            IconButton(icon: const Icon(Icons.send_outlined), tooltip: 'Share', onPressed: onShare),
          ]),
        ),
      ),
    );
  }
}
