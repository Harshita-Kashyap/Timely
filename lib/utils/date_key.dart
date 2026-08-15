import 'package:intl/intl.dart';

/// Canonical "yyyy-MM-dd" string for a date, used as the attendance lookup
/// key so records aren't affected by time-of-day drift (e.g. marking
/// attendance at 11:58pm vs 12:01am should still land on the same day).
String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
