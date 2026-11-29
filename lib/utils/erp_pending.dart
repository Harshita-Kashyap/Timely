import '../models/lecture_log.dart';
import '../models/roll_call.dart';

/// Saved attendance sheets (for a real lecture slot) from the last [days] days
/// that are not yet tagged "Uploaded to ERP". Newest first.
List<RollCall> erpPending({
  required Iterable<RollCall> calls,
  required bool Function(String dateKey, String slotId, LogTag tag) hasTag,
  required DateTime now,
  int days = 30,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final from = DateTime(today.year, today.month, today.day - days);
  final out = <RollCall>[];
  for (final c in calls) {
    final slot = c.slotId;
    if (slot == null) continue;
    final d = DateTime.tryParse(c.dateKey);
    if (d == null || d.isBefore(from)) continue;
    if (hasTag(c.dateKey, slot, LogTag.erpUploaded)) continue;
    out.add(c);
  }
  out.sort((a, b) => b.dateKey.compareTo(a.dateKey));
  return out;
}
