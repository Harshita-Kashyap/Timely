import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../providers/erp_check_provider.dart';
import '../providers/timetable_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/animations.dart';
import '../widgets/premium.dart';

/// Type the numbers your college portal shows; Timely tells you where they
/// differ from your own record so you can raise it while there is time.
class ErpCheckScreen extends StatelessWidget {
  const ErpCheckScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final timetable = context.watch<TimetableProvider>();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Check with ERP')),
      body: timetable.subjects.isEmpty
          ? const EmptyState(icon: Icons.compare_arrows, title: 'No subjects yet', hint: 'Add subjects and mark attendance first.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
              children: [
                Text(
                  'Copy "classes held" and "classes attended" for each subject from your college portal. '
                  'Timely compares them with your own record.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpace.lg),
                for (var i = 0; i < timetable.subjects.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: FadeSlideIn(index: i, child: _SubjectErpCard(subjectId: timetable.subjects[i].id, name: timetable.subjects[i].name, colorIndex: timetable.subjects[i].colorIndex)),
                  ),
              ],
            ),
    );
  }
}

class _SubjectErpCard extends StatefulWidget {
  final String subjectId;
  final String name;
  final int colorIndex;
  const _SubjectErpCard({required this.subjectId, required this.name, required this.colorIndex});
  @override
  State<_SubjectErpCard> createState() => _SubjectErpCardState();
}

class _SubjectErpCardState extends State<_SubjectErpCard> {
  late final TextEditingController _held;
  late final TextEditingController _attended;

  @override
  void initState() {
    super.initState();
    final e = context.read<ErpCheckProvider>().forSubject(widget.subjectId);
    _held = TextEditingController(text: e?.held.toString() ?? '');
    _attended = TextEditingController(text: e?.attended.toString() ?? '');
  }

  @override
  void dispose() {
    _held.dispose();
    _attended.dispose();
    super.dispose();
  }

  void _save() {
    final h = int.tryParse(_held.text.trim());
    final a = int.tryParse(_attended.text.trim());
    final erp = context.read<ErpCheckProvider>();
    if (h == null || a == null) {
      if (_held.text.isEmpty && _attended.text.isEmpty) erp.clear(widget.subjectId);
      return;
    }
    erp.set(widget.subjectId, h, a);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final attendance = context.watch<AttendanceProvider>();
    final erp = context.watch<ErpCheckProvider>().forSubject(widget.subjectId);
    final mine = attendance.countsFor(widget.subjectId);
    final diff = erp == null ? null : compareWithErp((held: mine.held, attended: mine.attended), erp), ok = diff?.verdict == ErpVerdict.match;
    final color = diff == null ? scheme.outline : (ok ? AppTheme.success : AppTheme.warning);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            CircleAvatar(radius: 6, backgroundColor: AppTheme.subjectColor(widget.colorIndex)),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            Text('Timely: ${mine.attended}/${mine.held}', style: TextStyle(fontSize: 12.5, color: scheme.outline)),
          ]),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _attended,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ERP attended'),
                onChanged: (_) => _save(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _held,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'ERP held'),
                onChanged: (_) => _save(),
              ),
            ),
          ]),
          AnimatedSize(
            duration: AppMotion.base,
            alignment: Alignment.topCenter,
            child: diff == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(ok ? Icons.check_circle : Icons.info_outline, size: 18, color: color),
                      const SizedBox(width: 6),
                      Expanded(child: Text(diff.message, style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600))),
                    ]),
                  ),
          ),
        ],
      ),
    );
  }
}
