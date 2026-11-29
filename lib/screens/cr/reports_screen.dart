import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/roll_call_provider.dart';
import '../../providers/roster_provider.dart';
import '../../services/share_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/roll_call_stats.dart';
import '../../utils/share_messages.dart';
import '../../widgets/animations.dart';
import '../../widgets/message_sheet.dart';

/// Per-student attendance across the saved sheets: who is below the target.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String? _subjectId; // null = all subjects
  bool _onlyLow = false;

  @override
  Widget build(BuildContext context) {
    final calls = context.watch<RollCallProvider>().all;
    final roster = context.read<RosterProvider>();
    final target = context.read<AttendanceProvider>().targetPercent;
    final scheme = Theme.of(context).colorScheme;

    final subjects = <String, String>{
      for (final c in calls)
        if (c.subjectId != null) c.subjectId!: c.subjectName,
    };
    if (_subjectId != null && !subjects.containsKey(_subjectId)) _subjectId = null;

    final stats = computeStudentStats(calls, subjectId: _subjectId);
    final low = defaulters(stats, target);
    final shown = _onlyLow ? low : stats;
    final subjectName = _subjectId == null ? null : subjects[_subjectId];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_chart_outlined),
            tooltip: 'Share as CSV (Excel)',
            onPressed: stats.isEmpty
                ? null
                : () => ShareService.shareFile(
                      fileName: 'attendance_${subjectName ?? 'all'}.csv'.replaceAll(' ', '_'),
                      content: statsToCsv(stats),
                      mimeType: 'text/csv',
                    ),
          ),
          IconButton(
            icon: const Icon(Icons.send_outlined),
            tooltip: 'Share defaulters',
            onPressed: stats.isEmpty
                ? null
                : () => showMessageSheet(context, title: 'Share defaulters list', variants: [
                      ('Below ${target.toStringAsFixed(0)}%',
                          formatDefaultersMessage(low, target, subjectName: subjectName, className: roster.className)),
                    ]),
          ),
        ],
      ),
      body: calls.isEmpty
          ? Center(child: Text('Take and save some attendance first', style: TextStyle(color: scheme.outline)))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                  child: Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey(_subjectId),
                        initialValue: _subjectId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('All subjects')),
                          for (final e in subjects.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _subjectId = v),
                      ),
                    ),
                  ]),
                ),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  title: Text('Only below ${target.toStringAsFixed(0)}% (${low.length})'),
                  value: _onlyLow,
                  onChanged: (v) => setState(() => _onlyLow = v),
                ),
                Expanded(
                  child: shown.isEmpty
                      ? Center(child: Text(_onlyLow ? '🎉 Nobody is below the target' : 'No data', style: TextStyle(color: scheme.outline)))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                          itemCount: shown.length,
                          itemBuilder: (context, i) {
                            final s = shown[i];
                            final p = s.percent ?? 0;
                            final color = p < target ? Colors.red : Colors.green;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(children: [
                                SizedBox(width: 44, child: Text(s.roll, style: const TextStyle(fontWeight: FontWeight.w800))),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(s.name.isEmpty ? '—' : s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 4),
                                    AnimatedProgressBar(value: p / 100, height: 5, color: color),
                                  ]),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 78,
                                  child: Text('${p.toStringAsFixed(0)}%  ${s.present}/${s.held}',
                                      textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
                                ),
                              ]),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
