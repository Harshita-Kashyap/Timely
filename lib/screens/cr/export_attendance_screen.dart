import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/roll_call_provider.dart';
import '../../services/export_service.dart';
import '../../services/share_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/attendance_export.dart';
import '../../widgets/premium.dart';

/// Export saved attendance as CSV, Excel or text — the whole table, only the
/// present students or only the absentees — with the details you choose.
class ExportAttendanceScreen extends StatefulWidget {
  const ExportAttendanceScreen({super.key});
  @override
  State<ExportAttendanceScreen> createState() => _ExportAttendanceScreenState();
}

class _ExportAttendanceScreenState extends State<ExportAttendanceScreen> {
  String? _subject;
  String? _batch;
  DateTimeRange? _range; // null = all saved sheets
  ExportContent _content = ExportContent.fullTable;
  ExportLayout _layout = ExportLayout.list;
  ExportFormat _format = ExportFormat.xlsx;
  final Set<ExportField> _fields = {...defaultExportFields};
  bool _busy = false;

  ExportOptions get _options => ExportOptions(content: _content, layout: _layout, format: _format, fields: _fields);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (r != null) setState(() => _range = r);
  }

  @override
  Widget build(BuildContext context) {
    final all = context.watch<RollCallProvider>().all;
    final scheme = Theme.of(context).colorScheme;
    final subjects = {for (final c in all) c.subjectName}.toList()..sort();
    final batches = {for (final c in all) if (c.batch != null) c.batch!}.toList()..sort();
    if (_subject != null && !subjects.contains(_subject)) _subject = null;
    if (_batch != null && !batches.contains(_batch)) _batch = null;

    final calls = filterCalls(all, subjectName: _subject, batch: _batch, from: _range?.start, to: _range?.end);
    final o = _options;
    final gridOn = o.isGrid;
    final students = {for (final c in calls) for (final e in c.entries) e.studentId}.length;

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.lg, bottom: AppSpace.sm),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Export attendance')),
      body: all.isEmpty
          ? const EmptyState(
              icon: Icons.ios_share,
              title: 'Nothing to export yet',
              hint: 'Take and save some attendance first, then come back here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
              children: [
                title('Which classes'),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('s$_subject'),
                      initialValue: _subject,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Subject'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All subjects')),
                        for (final s in subjects) DropdownMenuItem<String?>(value: s, child: Text(s, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _subject = v),
                    ),
                  ),
                  if (batches.isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('b$_batch'),
                        initialValue: _batch,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Batch'),
                        items: [
                          const DropdownMenuItem<String?>(value: null, child: Text('All')),
                          for (final b in batches) DropdownMenuItem<String?>(value: b, child: Text(b)),
                        ],
                        onChanged: (v) => setState(() => _batch = v),
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  ActionChip(
                    avatar: const Icon(Icons.date_range, size: 16),
                    label: Text(_range == null
                        ? 'All dates'
                        : '${DateFormat('d MMM').format(_range!.start)} – ${DateFormat('d MMM').format(_range!.end)}'),
                    onPressed: _pickRange,
                  ),
                  ChoiceChip(label: const Text('This month'), selected: false, onSelected: (_) {
                    final n = DateTime.now();
                    setState(() => _range = DateTimeRange(start: DateTime(n.year, n.month, 1), end: DateTime(n.year, n.month, n.day)));
                  }),
                  ChoiceChip(label: const Text('Last 7 days'), selected: false, onSelected: (_) {
                    final n = DateTime.now();
                    setState(() => _range = DateTimeRange(start: DateTime(n.year, n.month, n.day - 7), end: DateTime(n.year, n.month, n.day)));
                  }),
                  if (_range != null) TextButton(onPressed: () => setState(() => _range = null), child: const Text('All dates')),
                ]),
                const SizedBox(height: 6),
                Text('${calls.length} class sheet${calls.length == 1 ? '' : 's'} · $students student${students == 1 ? '' : 's'}',
                    style: TextStyle(fontSize: 12.5, color: scheme.outline)),

                title('What to include'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (c, label) in const [
                    (ExportContent.fullTable, 'Entire table'),
                    (ExportContent.onlyPresent, 'Only present'),
                    (ExportContent.onlyAbsent, 'Only absent'),
                  ])
                    ChoiceChip(label: Text(label), selected: _content == c, onSelected: (_) => setState(() => _content = c)),
                ]),
                AnimatedSize(
                  duration: AppMotion.base,
                  alignment: Alignment.topCenter,
                  child: _content != ExportContent.fullTable
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: AppSpace.sm),
                          child: Wrap(spacing: 8, runSpacing: 8, children: [
                            ChoiceChip(
                                label: const Text('One row per student per class'),
                                selected: _layout == ExportLayout.list,
                                onSelected: (_) => setState(() => _layout = ExportLayout.list)),
                            ChoiceChip(
                                label: const Text('Register grid (P / A per class)'),
                                selected: _layout == ExportLayout.grid,
                                onSelected: (_) => setState(() => _layout = ExportLayout.grid)),
                          ]),
                        ),
                ),

                title('Details to include'),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in ExportField.values)
                    FilterChip(
                      label: Text(f.label),
                      selected: _fields.contains(f),
                      onSelected: (on) => setState(() => on ? _fields.add(f) : _fields.remove(f)),
                    ),
                ]),

                title('File type'),
                SegmentedButton<ExportFormat>(
                  segments: const [
                    ButtonSegment(value: ExportFormat.xlsx, label: Text('Excel'), icon: Icon(Icons.table_chart_outlined)),
                    ButtonSegment(value: ExportFormat.csv, label: Text('CSV'), icon: Icon(Icons.grid_on)),
                    ButtonSegment(value: ExportFormat.txt, label: Text('Text'), icon: Icon(Icons.notes)),
                  ],
                  selected: {_format},
                  onSelectionChanged: (s) => setState(() => _format = s.first),
                ),

                title('Preview'),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(color: scheme.surfaceContainerHighest.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      calls.isEmpty ? 'No sheets match these filters.' : previewText(calls, o),
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.35),
                    ),
                  ),
                ),
                if (gridOn && _format == ExportFormat.txt)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Tip: the grid is wide — Excel or CSV is easier to read.', style: TextStyle(fontSize: 12, color: scheme.outline)),
                  ),

                const SizedBox(height: AppSpace.xl),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy text'),
                      onPressed: calls.isEmpty
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await ShareService.copy(callsToText(calls, o));
                              messenger.showSnackBar(const SnackBar(content: Text('Copied')));
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: Text(_busy ? 'Preparing…' : 'Export & share'),
                      onPressed: calls.isEmpty || _busy
                          ? null
                          : () async {
                              final messenger = ScaffoldMessenger.of(context);
                              setState(() => _busy = true);
                              try {
                                Haptics.confirm();
                                await exportAndShare(calls, o, subject: _subject, from: _range?.start, to: _range?.end);
                              } catch (e) {
                                messenger.showSnackBar(SnackBar(content: Text('Could not create the file: $e')));
                              } finally {
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                    ),
                  ),
                ]),
              ],
            ),
    );
  }
}
