import '../models/lecture.dart';

/// Single canonical way to build a "day+slot" identity string, used by the
/// grid's selection mode and TimetableProvider.setSubjectCells so both
/// sides always agree on the format.
String cellKey(WeekDay day, String slotId) => '${day.name}|$slotId';
