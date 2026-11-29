import 'package:intl/intl.dart';
import '../models/roll_call.dart';
import '../models/student.dart';

enum ExportContent { fullTable, onlyPresent, onlyAbsent }

/// [list]: one row per student per class. [grid]: register style, one row per
/// student and one column per class (full table only).
enum ExportLayout { list, grid }

enum ExportFormat { csv, xlsx, txt }

enum ExportField { date, time, classNo, subject, batch, section, year }

extension ExportFieldLabel on ExportField {
  String get label {
    switch (this) {
      case ExportField.date:
        return 'Date';
      case ExportField.time:
        return 'Time';
      case ExportField.classNo:
        return 'Class no.';
      case ExportField.subject:
        return 'Subject';
      case ExportField.batch:
        return 'Batch';
      case ExportField.section:
        return 'Section';
      case ExportField.year:
        return 'Year';
    }
  }
}

const defaultExportFields = {
  ExportField.date,
  ExportField.classNo,
  ExportField.subject,
  ExportField.batch,
  ExportField.section,
  ExportField.year,
};

class ExportOptions {
  final ExportContent content;
  final ExportLayout layout;
  final ExportFormat format;
  final Set<ExportField> fields;
  const ExportOptions({
    this.content = ExportContent.fullTable,
    this.layout = ExportLayout.list,
    this.format = ExportFormat.csv,
    this.fields = defaultExportFields,
  });

  /// The grid only makes sense for the full table.
  bool get isGrid => layout == ExportLayout.grid && content == ExportContent.fullTable;
}

/// Sheets matching the filters, oldest first (then by period).
List<RollCall> filterCalls(
  Iterable<RollCall> calls, {
  String? subjectName,
  String? batch,
  DateTime? from,
  DateTime? to,
}) {
  bool inRange(String key) {
    final d = DateTime.tryParse(key);
    if (d == null) return false;
    if (from != null && d.isBefore(DateTime(from.year, from.month, from.day))) return false;
    if (to != null && d.isAfter(DateTime(to.year, to.month, to.day))) return false;
    return true;
  }

  final out = [
    for (final c in calls)
      if ((subjectName == null || c.subjectName == subjectName) &&
          (batch == null || c.batch == batch) &&
          inRange(c.dateKey))
        c,
  ];
  out.sort((a, b) {
    final d = a.dateKey.compareTo(b.dateKey);
    if (d != 0) return d;
    return (a.lectureNo ?? 99).compareTo(b.lectureNo ?? 99);
  });
  return out;
}

String _date(RollCall c) => DateFormat('dd-MM-yyyy').format(DateTime.parse(c.dateKey));

String _value(RollCall c, ExportField f) {
  switch (f) {
    case ExportField.date:
      return _date(c);
    case ExportField.time:
      return c.timeLabel ?? '';
    case ExportField.classNo:
      return c.lectureNo?.toString() ?? '';
    case ExportField.subject:
      return c.subjectName;
    case ExportField.batch:
      return c.batch ?? 'All';
    case ExportField.section:
      return c.section ?? '';
    case ExportField.year:
      return c.year ?? '';
  }
}

/// Selected detail columns in a fixed, sensible order.
List<ExportField> _ordered(Set<ExportField> f) => [for (final x in ExportField.values) if (f.contains(x)) x];

/// Builds the table (first row = header) for the chosen options.
List<List<String>> buildExportTable(List<RollCall> calls, ExportOptions o) =>
    o.isGrid ? _grid(calls, o) : _list(calls, o);

List<List<String>> _list(List<RollCall> calls, ExportOptions o) {
  final fields = _ordered(o.fields);
  final full = o.content == ExportContent.fullTable;
  final table = <List<String>>[
    [for (final f in fields) f.label, 'Roll', 'Name', if (full) 'Status'],
  ];
  for (final c in calls) {
    final meta = [for (final f in fields) _value(c, f)];
    final entries = List<RollEntry>.of(c.entries)..sort((a, b) => compareRolls(a.roll, b.roll));
    for (final e in entries) {
      if (o.content == ExportContent.onlyPresent && !e.present) continue;
      if (o.content == ExportContent.onlyAbsent && e.present) continue;
      table.add([...meta, e.roll, e.name, if (full) e.present ? 'Present' : 'Absent']);
    }
  }
  return table;
}

List<List<String>> _grid(List<RollCall> calls, ExportOptions o) {
  // Column headers use the per-class details; section/year are class-wide, so
  // they go in rows above the table.
  final colFields = [
    for (final f in _ordered(o.fields))
      if (f != ExportField.section && f != ExportField.year) f,
  ];
  String head(RollCall c) => [
        for (final f in colFields)
          if (_value(c, f).isNotEmpty) (f == ExportField.classNo ? 'L${_value(c, f)}' : _value(c, f)),
      ].join(' · ');

  final table = <List<String>>[];
  final first = calls.isEmpty ? null : calls.first;
  if (first != null) {
    final meta = <List<String>>[
      if (o.fields.contains(ExportField.section) && (first.section ?? '').isNotEmpty) ['Section', first.section!],
      if (o.fields.contains(ExportField.year) && (first.year ?? '').isNotEmpty) ['Year', first.year!],
    ];
    if (meta.isNotEmpty) {
      table.addAll(meta);
      table.add([]);
    }
  }

  final students = <String, RollEntry>{};
  for (final c in calls) {
    for (final e in c.entries) {
      students[e.studentId] = e;
    }
  }
  final ordered = students.values.toList()..sort((a, b) => compareRolls(a.roll, b.roll));
  final lookups = [
    for (final c in calls) {for (final e in c.entries) e.studentId: e.present},
  ];

  table.add(['Roll', 'Name', for (final c in calls) head(c), 'Present', 'Held', '%']);
  for (final s in ordered) {
    var present = 0, held = 0;
    final cells = <String>[];
    for (final m in lookups) {
      final v = m[s.studentId];
      if (v == null) {
        cells.add('');
      } else {
        held++;
        if (v) present++;
        cells.add(v ? 'P' : 'A');
      }
    }
    table.add([
      s.roll,
      s.name,
      ...cells,
      '$present',
      '$held',
      held == 0 ? '' : (present / held * 100).toStringAsFixed(1),
    ]);
  }
  return table;
}

String _csvCell(String v) =>
    (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r')) ? '"${v.replaceAll('"', '""')}"' : v;

/// CSV with a UTF-8 BOM so Excel shows names in any language correctly.
String tableToCsv(List<List<String>> table) =>
    '\uFEFF${table.map((r) => r.map(_csvCell).join(',')).join('\r\n')}\r\n';

/// Readable text. Grid → aligned monospace table. Otherwise grouped per class
/// (details first, then the names), which also pastes well into WhatsApp.
String callsToText(List<RollCall> calls, ExportOptions o) {
  if (o.isGrid) return _aligned(buildExportTable(calls, o));
  final b = StringBuffer();
  final fields = o.fields;
  for (final c in calls) {
    final title = [
      if (fields.contains(ExportField.subject)) c.subjectName,
      if (fields.contains(ExportField.date)) _date(c),
      if (fields.contains(ExportField.time) && c.timeLabel != null) c.timeLabel!,
    ].where((s) => s.isNotEmpty).join(' — ');
    final details = [
      if (fields.contains(ExportField.classNo) && c.lectureNo != null) 'Class no. ${c.lectureNo}',
      if (fields.contains(ExportField.batch)) 'Batch ${c.batch ?? 'All'}',
      if (fields.contains(ExportField.section) && (c.section ?? '').isNotEmpty) 'Section ${c.section}',
      if (fields.contains(ExportField.year) && (c.year ?? '').isNotEmpty) 'Year ${c.year}',
    ].join(' · ');
    if (title.isNotEmpty) b.writeln(title);
    if (details.isNotEmpty) b.writeln(details);

    void names(String label, List<RollEntry> list) {
      b.writeln('$label (${list.length}):');
      if (list.isEmpty) b.writeln('-');
      for (final e in list) {
        b.writeln(e.name.isEmpty ? e.roll : '${e.roll} ${e.name}');
      }
    }

    if (o.content != ExportContent.onlyAbsent) names('Present', c.presentees);
    if (o.content != ExportContent.onlyPresent) names('Absent', c.absentees);
    b.writeln();
  }
  return b.toString().trimRight();
}

String _aligned(List<List<String>> table) {
  final cols = table.fold<int>(0, (m, r) => r.length > m ? r.length : m);
  final widths = List<int>.filled(cols, 0);
  for (final r in table) {
    for (var i = 0; i < r.length; i++) {
      if (r[i].length > widths[i]) widths[i] = r[i].length;
    }
  }
  return table
      .map((r) => [for (var i = 0; i < r.length; i++) r[i].padRight(widths[i])].join('  ').trimRight())
      .join('\n');
}

String exportFileName(ExportOptions o, {String? subject, DateTime? from, DateTime? to}) {
  String slug(String s) => s.trim().replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
  final f = DateFormat('yyyyMMdd');
  final ext = o.format == ExportFormat.xlsx ? 'xlsx' : o.format == ExportFormat.csv ? 'csv' : 'txt';
  final what = switch (o.content) {
    ExportContent.fullTable => 'attendance',
    ExportContent.onlyPresent => 'present',
    ExportContent.onlyAbsent => 'absent',
  };
  return '${[what, if (subject != null) slug(subject), if (from != null) f.format(from), if (to != null) f.format(to)].join('_')}.$ext';
}
