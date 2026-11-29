import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import '../models/roll_call.dart';
import '../utils/attendance_export.dart';
import 'share_service.dart';

/// Builds an .xlsx from a table. All cells are text so roll numbers keep
/// their leading zeros.
Uint8List buildXlsx(List<List<String>> table) {
  final excel = Excel.createExcel();
  final name = excel.getDefaultSheet() ?? 'Sheet1';
  try {
    excel.rename(name, 'Attendance');
  } catch (_) {}
  final sheet = excel['Attendance'];
  for (final row in table) {
    sheet.appendRow([for (final v in row) TextCellValue(v)]);
  }
  // Bold header (the first non-empty row that looks like the table header).
  try {
    for (var c = 0; c < (table.isEmpty ? 0 : table.first.length); c++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle = CellStyle(bold: true);
    }
  } catch (_) {}
  final bytes = excel.encode();
  return Uint8List.fromList(bytes ?? const <int>[]);
}

/// Creates the file for [o.format] and opens the system share sheet
/// (Save to phone / Drive, WhatsApp, e-mail...).
Future<void> exportAndShare(
  List<RollCall> calls,
  ExportOptions o, {
  String? subject,
  DateTime? from,
  DateTime? to,
}) async {
  final name = exportFileName(o, subject: subject, from: from, to: to);
  switch (o.format) {
    case ExportFormat.csv:
      await ShareService.shareFile(
          fileName: name, content: tableToCsv(buildExportTable(calls, o)), mimeType: 'text/csv');
    case ExportFormat.txt:
      await ShareService.shareFile(fileName: name, content: callsToText(calls, o));
    case ExportFormat.xlsx:
      await ShareService.shareBytes(
        fileName: name,
        bytes: buildXlsx(buildExportTable(calls, o)),
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
  }
}

String previewText(List<RollCall> calls, ExportOptions o, {int maxLines = 14}) {
  final full = o.format == ExportFormat.txt
      ? callsToText(calls, o)
      : tableToCsv(buildExportTable(calls, o)).replaceFirst('\uFEFF', '');
  final lines = const LineSplitter().convert(full);
  return lines.length <= maxLines ? lines.join('\n') : '${lines.take(maxLines).join('\n')}\n… (${lines.length - maxLines} more lines)';
}
