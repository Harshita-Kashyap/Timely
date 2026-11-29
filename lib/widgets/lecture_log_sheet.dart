import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/lecture_log.dart';
import '../models/subject.dart';
import '../models/timeslot.dart';
import '../providers/lecture_log_provider.dart';

IconData logTagIcon(LogTag t) {
  switch (t) {
    case LogTag.erpUploaded:
      return Icons.cloud_done_outlined;
    case LogTag.savedExcel:
      return Icons.table_chart_outlined;
    case LogTag.sentToSomeone:
      return Icons.send_outlined;
    case LogTag.event:
      return Icons.event_outlined;
    case LogTag.topicCovered:
      return Icons.menu_book_outlined;
    case LogTag.substitution:
      return Icons.swap_horiz;
    case LogTag.other:
      return Icons.label_outline;
  }
}

/// Bottom sheet where a teacher records what happened in one lecture.
Future<void> showLectureLogSheet(
  BuildContext context, {
  required String dateKey,
  required DateTime date,
  required TimeSlot slot,
  required Subject subject,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LogSheet(dateKey: dateKey, date: date, slot: slot, subject: subject),
  );
}

class _LogSheet extends StatefulWidget {
  final String dateKey;
  final DateTime date;
  final TimeSlot slot;
  final Subject subject;
  const _LogSheet({
    required this.dateKey,
    required this.date,
    required this.slot,
    required this.subject,
  });
  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  late final Set<LogTag> _tags;
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    final existing = context
        .read<LectureLogProvider>()
        .logFor(widget.dateKey, widget.slot.id);
    _tags = Set<LogTag>.of(existing?.tags ?? const <LogTag>{});
    _text = TextEditingController(text: existing?.text ?? '');
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    context.read<LectureLogProvider>().upsert(
          dateKey: widget.dateKey,
          slotId: widget.slot.id,
          subjectId: widget.subject.id,
          tags: _tags,
          text: _text.text,
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasExisting =
        context.read<LectureLogProvider>().hasLog(widget.dateKey, widget.slot.id);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.subject.name,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              '${DateFormat('EEE, d MMM').format(widget.date)} · ${widget.slot.formattedTime}',
              style: TextStyle(color: scheme.outline, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in LogTag.values)
                  FilterChip(
                    avatar: Icon(logTagIcon(t), size: 16),
                    label: Text(t.label),
                    selected: _tags.contains(t),
                    onSelected: (on) =>
                        setState(() => on ? _tags.add(t) : _tags.remove(t)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Details — e.g. "Sent attendance sheet to Prof. Rao on WhatsApp"',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (hasExisting)
                  TextButton(
                    onPressed: () {
                      context
                          .read<LectureLogProvider>()
                          .remove(widget.dateKey, widget.slot.id);
                      Navigator.pop(context);
                    },
                    child: const Text('Remove'),
                  ),
                const Spacer(),
                TextButton(
                    onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 8),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact read-only summary (icons + first line of text) for tiles.
class LectureLogSummary extends StatelessWidget {
  final LectureLog log;
  const LectureLogSummary({super.key, required this.log});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (log.tags.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final t in log.tags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(logTagIcon(t), size: 11, color: scheme.primary),
                      const SizedBox(width: 3),
                      Text(t.label, style: TextStyle(fontSize: 10.5, color: scheme.primary)),
                    ],
                  ),
                ),
            ],
          ),
        if (log.text.trim().isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: log.tags.isEmpty ? 0 : 4),
            child: Text(
              log.text.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
          ),
      ],
    );
  }
}
