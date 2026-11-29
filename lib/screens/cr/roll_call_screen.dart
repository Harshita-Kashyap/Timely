import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/roll_call.dart';
import '../../models/student.dart';
import '../../models/subject.dart';
import '../../models/timeslot.dart';
import '../../providers/holiday_provider.dart';
import '../../providers/override_provider.dart';
import '../../providers/roll_call_provider.dart';
import '../../providers/roster_provider.dart';
import '../../providers/timetable_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/date_key.dart';
import '../../utils/schedule_lookup.dart';
import '../../utils/share_messages.dart';
import '../../widgets/message_sheet.dart';
import '../../widgets/premium.dart';
import 'roster_screen.dart';

/// Share sheet for a saved roll call (4 message styles).
Future<void> shareRollCall(BuildContext context, RollCall c, String className) {
  String m(RollMessageStyle s) => formatRollCallMessage(c, style: s, className: className);
  return showMessageSheet(context, title: 'Share attendance', variants: [
    ('Absentees', m(RollMessageStyle.absenteesNames)),
    ('Absent roll nos.', m(RollMessageStyle.absenteesRolls)),
    ('Presentees', m(RollMessageStyle.presentees)),
    ('Full list', m(RollMessageStyle.full)),
  ]);
}

/// Take (or edit) the attendance of the class / a lab batch for one lecture.
class RollCallScreen extends StatefulWidget {
  final RollCall? existing;
  final DateTime? date;
  const RollCallScreen({super.key, this.existing, this.date});
  @override
  State<RollCallScreen> createState() => _RollCallScreenState();
}

class _RollCallScreenState extends State<RollCallScreen> {
  static const _uuid = Uuid();
  late DateTime _date;
  String? _batch;
  String? _slotId;
  bool _isOther = false;
  String? _editingId;
  bool _inited = false;
  final _other = TextEditingController();
  final _rolls = TextEditingController();
  final Map<String, bool> _present = {};

  @override
  void dispose() {
    _other.dispose();
    _rolls.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inited) return;
    _inited = true;
    final e = widget.existing;
    final d = e == null ? (widget.date ?? DateTime.now()) : DateTime.parse(e.dateKey);
    _date = DateTime(d.year, d.month, d.day);
    if (e != null) {
      _batch = e.batch;
      _slotId = e.slotId;
      _isOther = e.slotId == null;
      if (_isOther) _other.text = e.subjectName;
      _editingId = e.id;
      for (final en in e.entries) {
        _present[en.studentId] = en.present;
      }
    } else {
      final entries = _entries();
      if (entries.isEmpty) {
        _isOther = true;
      } else {
        _slotId = entries.first.$1.id;
      }
      _loadExisting(reset: false);
    }
  }

  List<(TimeSlot, Subject)> _entries() => entriesForDate(
        context.read<TimetableProvider>(),
        _date,
        isHoliday: context.read<HolidayProvider>().isHoliday(dateKey(_date)),
        overrides: context.read<OverrideProvider>(),
      );

  /// Loads a saved sheet for the current date + lecture + batch, if any;
  /// otherwise (when [reset]) starts a fresh "everyone present" sheet.
  void _loadExisting({required bool reset}) {
    final calls = context.read<RollCallProvider>();
    final found = calls.find(dateKey(_date), _isOther ? null : _slotId, _batch, _other.text.trim());
    if (found != null) {
      _editingId = found.id;
      for (final en in found.entries) {
        _present[en.studentId] = en.present;
      }
    } else {
      _editingId = null;
      if (reset) _present.clear();
    }
  }

  bool _isPresent(Student s) => _present[s.id] ?? true;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final p = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (p == null) return;
    setState(() {
      _date = DateTime(p.year, p.month, p.day);
      final entries = _entries();
      _isOther = entries.isEmpty;
      _slotId = entries.isEmpty ? null : entries.first.$1.id;
      _loadExisting(reset: true);
    });
  }

  void _applyRolls(List<Student> scope, bool present) {
    final unknown = <String>[];
    final ids = matchRollInput(_rolls.text, scope, unknown: unknown);
    setState(() {
      for (final id in ids) {
        _present[id] = present;
      }
    });
    if (unknown.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('Not in this list: ${unknown.join(', ')}')));
    } else {
      _rolls.clear();
    }
  }

  RollCall? _build(List<Student> scope, List<(TimeSlot, Subject)> entries) {
    String name;
    String? subjectId, time, slotId;
    if (_isOther) {
      name = _other.text.trim();
      if (name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter the class / subject name')));
        return null;
      }
    } else {
      final match = entries.where((e) => e.$1.id == _slotId);
      if (match.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pick the lecture first')));
        return null;
      }
      name = match.first.$2.name;
      subjectId = match.first.$2.id;
      time = match.first.$1.formattedTime;
      slotId = _slotId;
    }
    final roster = context.read<RosterProvider>();
    final periods = context.read<TimetableProvider>().slots.where((s) => !s.isBreak).toList();
    final periodIndex = slotId == null ? -1 : periods.indexWhere((s) => s.id == slotId);
    String? nz(String v) => v.trim().isEmpty ? null : v.trim();
    return RollCall(
      id: _editingId ?? _uuid.v4(),
      dateKey: dateKey(_date),
      slotId: slotId,
      subjectId: subjectId,
      subjectName: name,
      timeLabel: time,
      batch: _batch,
      lectureNo: periodIndex < 0 ? null : periodIndex + 1,
      className: nz(roster.className),
      section: nz(roster.section),
      year: nz(roster.year),
      entries: [
        for (final s in scope) RollEntry(studentId: s.id, roll: s.roll, name: s.name, present: _isPresent(s)),
      ],
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _save(List<Student> scope, List<(TimeSlot, Subject)> entries, {required bool share}) async {
    final call = _build(scope, entries);
    if (call == null) return;
    final roster = context.read<RosterProvider>();
    context.read<RollCallProvider>().save(call);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (share) {
      await shareRollCall(context, call, roster.className);
      if (mounted) nav.pop();
    } else {
      nav.pop();
    }
    messenger.showSnackBar(SnackBar(content: Text('Saved · ${call.presentCount}/${call.total} present')));
  }

  @override
  Widget build(BuildContext context) {
    final roster = context.watch<RosterProvider>();
    final scheme = Theme.of(context).colorScheme;
    final entries = _entries();
    final scope = roster.inScope(_batch);
    final presentN = scope.where(_isPresent).length;
    final batches = roster.batches;
    if (_batch != null && !batches.contains(_batch)) _batch = null;
    if (!_isOther && _slotId != null && !entries.any((e) => e.$1.id == _slotId)) {
      _slotId = entries.isEmpty ? null : entries.first.$1.id;
      _isOther = entries.isEmpty;
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Take attendance' : 'Edit attendance')),
      body: roster.students.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.groups_2_outlined, size: 56, color: scheme.outlineVariant),
                  const SizedBox(height: 12),
                  const Text('Add your class roster first', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RosterScreen())),
                    child: const Text('Open roster'),
                  ),
                ]),
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          ActionChip(
                            avatar: const Icon(Icons.event, size: 16),
                            label: Text(DateFormat('EEE, d MMM').format(_date)),
                            onPressed: _pickDate,
                          ),
                        ]),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          key: ValueKey('${dateKey(_date)}|$_slotId|$_isOther'),
                          initialValue: _isOther ? '_other' : _slotId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Lecture'),
                          items: [
                            for (final e in entries)
                              DropdownMenuItem(
                                  value: e.$1.id,
                                  child: Text('${e.$2.name} · ${e.$1.formattedTime}', overflow: TextOverflow.ellipsis)),
                            const DropdownMenuItem(value: '_other', child: Text('Other (type a name)…')),
                          ],
                          onChanged: (v) => setState(() {
                            _isOther = v == '_other';
                            _slotId = _isOther ? null : v;
                            _loadExisting(reset: true);
                          }),
                        ),
                        if (_isOther) ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: _other,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(labelText: 'Class / subject name'),
                            onChanged: (_) => _loadExisting(reset: false),
                          ),
                        ],
                        if (batches.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(spacing: 8, runSpacing: 4, children: [
                            ChoiceChip(
                                label: const Text('Entire class'),
                                selected: _batch == null,
                                onSelected: (_) => setState(() {
                                      _batch = null;
                                      _loadExisting(reset: false);
                                    })),
                            for (final b in batches)
                              ChoiceChip(
                                  label: Text('Batch $b'),
                                  selected: _batch == b,
                                  onSelected: (_) => setState(() {
                                        _batch = b;
                                        _loadExisting(reset: false);
                                      })),
                          ]),
                        ],
                        const SizedBox(height: 12),
                        Row(children: [
                          _Pill('Present', presentN, Colors.green),
                          const SizedBox(width: 8),
                          _Pill('Absent', scope.length - presentN, Colors.red),
                          const SizedBox(width: 8),
                          _Pill('Total', scope.length, scheme.primary),
                        ]),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _rolls,
                          keyboardType: TextInputType.text,
                          decoration: const InputDecoration(
                            labelText: 'Type roll numbers',
                            hintText: 'e.g. 5, 12, 31-33',
                            prefixIcon: Icon(Icons.keyboard_alt_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              icon: const Icon(Icons.close, size: 18),
                              label: const FittedBox(child: Text('Mark absent')),
                              onPressed: () => _applyRolls(scope, false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              icon: const Icon(Icons.check, size: 18),
                              label: const FittedBox(child: Text('Mark present')),
                              onPressed: () => _applyRolls(scope, true),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        Row(children: [
                          TextButton(
                              onPressed: () => setState(() {
                                    for (final s in scope) {
                                      _present[s.id] = true;
                                    }
                                  }),
                              child: const Text('Everyone present')),
                          TextButton(
                              onPressed: () => setState(() {
                                    for (final s in scope) {
                                      _present[s.id] = false;
                                    }
                                  }),
                              child: const Text('Everyone absent')),
                        ]),
                        Text('Tap a student to flip present / absent',
                            style: TextStyle(fontSize: 12, color: scheme.outline)),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 100, mainAxisExtent: 62, mainAxisSpacing: 8, crossAxisSpacing: 8),
                    itemCount: scope.length,
                    itemBuilder: (context, i) {
                      final s = scope[i];
                      return _StudentTile(
                        student: s,
                        present: _isPresent(s),
                        onTap: () {
                          Haptics.tap();
                          setState(() => _present[s.id] = !_isPresent(s));
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
      bottomNavigationBar: roster.students.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, 8, AppSpace.lg, 8),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: scope.isEmpty ? null : () => _save(scope, entries, share: false),
                      child: const Text('Save'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.send, size: 18),
                      label: const FittedBox(child: Text('Save & share')),
                      onPressed: scope.isEmpty ? null : () => _save(scope, entries, share: true),
                    ),
                  ),
                ]),
              ),
            ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Pill(this.label, this.value, this.color);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 250),
            builder: (_, v, _) =>
                Text(v.round().toString(), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          ),
          Text(label, style: TextStyle(fontSize: 11.5, color: color)),
        ]),
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  final Student student;
  final bool present;
  final VoidCallback onTap;
  const _StudentTile({required this.student, required this.present, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = present ? Colors.green : Colors.red;
    final first = student.name.trim().split(RegExp(r'\s+')).first;
    return Semantics(
      button: true,
      label: '${student.roll} ${student.name}, ${present ? 'present' : 'absent'}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: color.withValues(alpha: present ? 0.10 : 0.22),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: present ? 0.35 : 0.9), width: present ? 1 : 1.6),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(student.roll,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
                  ),
                  Text(first, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
