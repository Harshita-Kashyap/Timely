import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/student.dart';
import '../../providers/roster_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations.dart';

class RosterScreen extends StatefulWidget {
  const RosterScreen({super.key});
  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  String? _batch;

  Future<void> _import() async {
    final roster = context.read<RosterProvider>();
    final c = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Paste student list'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'One student per line:\n12, Rahul Sharma\n13, Asha Verma, B1\n(roll, name, optional batch — copy straight from Excel or WhatsApp)',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(controller: c, minLines: 6, maxLines: 10, autofocus: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Import')),
        ],
      ),
    );
    c.dispose();
    if (text == null || text.trim().isEmpty) return;
    final r = roster.importText(text);
    messenger.showSnackBar(SnackBar(
        content: Text('${r.added} added, ${r.updated} updated${r.skipped > 0 ? ', ${r.skipped} skipped' : ''}')));
  }

  /// Import a .csv / .txt exported from Excel or Google Sheets
  /// (columns: roll, name, optional batch; a header row is ignored).
  Future<void> _importFile() async {
    final roster = context.read<RosterProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv', 'txt'],
        withData: true,
      );
      final bytes = res?.files.single.bytes;
      if (bytes == null) return;
      final r = roster.importText(utf8.decode(bytes, allowMalformed: true));
      messenger.showSnackBar(SnackBar(
          content: Text(r.added + r.updated == 0
              ? 'No students found. Use columns: roll, name, batch (optional).'
              : '${r.added} added, ${r.updated} updated${r.skipped > 0 ? ', ${r.skipped} skipped' : ''}')));
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not read that file.')));
    }
  }

  Future<void> _classDetails() async {
    final roster = context.read<RosterProvider>();
    final name = TextEditingController(text: roster.className);
    final section = TextEditingController(text: roster.section);
    final year = TextEditingController(text: roster.year);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Class details'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Class / branch', hintText: 'e.g. CSE')),
            const SizedBox(height: 10),
            TextField(controller: section, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Section', hintText: 'e.g. A')),
            const SizedBox(height: 10),
            TextField(controller: year, decoration: const InputDecoration(labelText: 'Year / semester', hintText: 'e.g. 2nd year')),
            const SizedBox(height: 8),
            const Text('Shown in shared messages and exported files.', style: TextStyle(fontSize: 12)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) roster.setClassInfo(name: name.text, section: section.text, year: year.text);
    name.dispose();
    section.dispose();
    year.dispose();
  }

  Future<void> _clearAll() async {
    final roster = context.read<RosterProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete the whole roster?'),
        content: const Text('Saved attendance sheets are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete all')),
        ],
      ),
    );
    if (ok == true) roster.clearAll();
  }

  @override
  Widget build(BuildContext context) {
    final roster = context.watch<RosterProvider>();
    final scheme = Theme.of(context).colorScheme;
    final batches = roster.batches;
    if (_batch != null && !batches.contains(_batch)) _batch = null;
    final students = roster.inScope(_batch);

    return Scaffold(
      appBar: AppBar(
        title: Text(roster.className.isEmpty ? 'Class roster' : roster.className),
        actions: [
          IconButton(icon: const Icon(Icons.upload_file_outlined), tooltip: 'Import CSV file', onPressed: _importFile),
          IconButton(icon: const Icon(Icons.content_paste), tooltip: 'Paste list', onPressed: _import),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'name' ? _classDetails() : _clearAll(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'name', child: Text('Class details (name, section, year)')),
              PopupMenuItem(value: 'clear', child: Text('Delete all students')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showStudentDialog(context, roster, defaultBatch: _batch),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add student'),
      ),
      body: roster.students.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.groups_2_outlined, size: 56, color: scheme.outlineVariant),
                    const SizedBox(height: AppSpace.md),
                    const Text('No students yet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text('Paste your class list once (roll, name, batch) — then taking attendance takes seconds.',
                        textAlign: TextAlign.center, style: TextStyle(color: scheme.outline)),
                    const SizedBox(height: AppSpace.lg),
                    Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                      FilledButton.icon(onPressed: _importFile, icon: const Icon(Icons.upload_file_outlined), label: const Text('Import CSV file')),
                      OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.content_paste), label: const Text('Paste list')),
                    ]),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                if (batches.isNotEmpty)
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: 6),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                              label: Text('All (${roster.students.length})'),
                              selected: _batch == null,
                              onSelected: (_) => setState(() => _batch = null)),
                        ),
                        for (final b in batches)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                                label: Text('$b (${roster.inScope(b).length})'),
                                selected: _batch == b,
                                onSelected: (_) => setState(() => _batch = b)),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 96),
                    itemCount: students.length,
                    itemBuilder: (context, i) {
                      final s = students[i];
                      return FadeSlideIn(
                        index: i < 8 ? i : 0,
                        dy: 8,
                        child: Dismissible(
                          key: ValueKey(s.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: scheme.errorContainer,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
                          ),
                          onDismissed: (_) {
                            roster.delete(s.id);
                            ScaffoldMessenger.of(context)
                              ..clearSnackBars()
                              ..showSnackBar(SnackBar(
                                content: Text('Removed ${s.name.isEmpty ? s.roll : s.name}'),
                                action: SnackBarAction(label: 'UNDO', onPressed: () => roster.restore(s)),
                              ));
                          },
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                            leading: CircleAvatar(
                              backgroundColor: scheme.primaryContainer,
                              child: FittedBox(
                                  child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Text(s.roll, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer)),
                              )),
                            ),
                            title: Text(s.name.isEmpty ? '(no name)' : s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: s.batch == null ? null : Chip(label: Text(s.batch!), visualDensity: VisualDensity.compact),
                            onTap: () => showStudentDialog(context, roster, student: s),
                          ),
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

/// Add (or edit) a student. When adding, "Save & add next" keeps the dialog
/// loop going with the next roll number pre-filled.
Future<void> showStudentDialog(BuildContext context, RosterProvider roster, {Student? student, String? defaultBatch}) async {
  var batch = defaultBatch;
  while (true) {
    final r = await showDialog<_DialogResult>(
      context: context,
      builder: (_) => _StudentDialog(roster: roster, student: student, defaultBatch: batch),
    );
    if (r == null || !r.addNext || !context.mounted) return;
    batch = r.batch;
  }
}

class _DialogResult {
  final bool addNext;
  final String? batch;
  const _DialogResult(this.addNext, this.batch);
}

class _StudentDialog extends StatefulWidget {
  final RosterProvider roster;
  final Student? student;
  final String? defaultBatch;
  const _StudentDialog({required this.roster, this.student, this.defaultBatch});
  @override
  State<_StudentDialog> createState() => _StudentDialogState();
}

class _StudentDialogState extends State<_StudentDialog> {
  late final TextEditingController _roll;
  late final TextEditingController _name;
  late final TextEditingController _batch;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.student;
    var nextRoll = '';
    if (s == null) {
      final list = widget.roster.students;
      final last = list.isEmpty ? null : int.tryParse(list.last.roll);
      if (last != null) nextRoll = '${last + 1}';
    }
    _roll = TextEditingController(text: s?.roll ?? nextRoll);
    _name = TextEditingController(text: s?.name ?? '');
    _batch = TextEditingController(text: s?.batch ?? widget.defaultBatch ?? '');
  }

  @override
  void dispose() {
    _roll.dispose();
    _name.dispose();
    _batch.dispose();
    super.dispose();
  }

  void _save(bool next) {
    final roll = _roll.text.trim();
    if (roll.isEmpty) {
      setState(() => _error = 'Roll number is required');
      return;
    }
    final existing = widget.student;
    final ok = existing == null
        ? widget.roster.addStudent(roll: roll, name: _name.text, batch: _batch.text) != null
        : widget.roster.update(existing.copyWith(roll: roll, name: _name.text, batch: _batch.text));
    if (!ok) {
      setState(() => _error = 'Roll number $roll already exists');
      return;
    }
    Navigator.pop(context, _DialogResult(next, _batch.text.trim().isEmpty ? null : _batch.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final batches = widget.roster.batches;
    return AlertDialog(
      title: Text(widget.student == null ? 'Add student' : 'Edit student'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _roll, autofocus: true, decoration: const InputDecoration(labelText: 'Roll number')),
            const SizedBox(height: 10),
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 10),
            TextField(controller: _batch, decoration: const InputDecoration(labelText: 'Lab batch (optional)', hintText: 'e.g. B1')),
            if (batches.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  children: [for (final b in batches) ActionChip(label: Text(b), onPressed: () => setState(() => _batch.text = b))],
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        if (widget.student == null) TextButton(onPressed: () => _save(true), child: const Text('Save & next')),
        FilledButton(onPressed: () => _save(false), child: const Text('Save')),
      ],
    );
  }
}
