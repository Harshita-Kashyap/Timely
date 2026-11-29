import 'package:flutter/material.dart';

class TimeSlot implements Comparable<TimeSlot> {
  final String id;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final bool isBreak;

  TimeSlot({
    required this.id,
    required this.startTime,
    required this.endTime,
    this.isBreak = false,
  }) : assert(
          (endTime.hour > startTime.hour) ||
              (endTime.hour == startTime.hour &&
                  endTime.minute > startTime.minute),
          'End time must be after start time',
        );

  Duration get duration {
    final start = startTime.hour * 60 + startTime.minute;
    final end = endTime.hour * 60 + endTime.minute;
    return Duration(minutes: end - start);
  }

  String get formattedTime {
    return "${_format(startTime)} - ${_format(endTime)}";
  }

  /// Just the start time (e.g. "9:00 AM"), used in the grid's time column
  /// where showing the full "9:00 AM - 10:00 AM" range wrapped onto five
  /// lines was unreadable in the narrow column.
  String get formattedStartTime => _format(startTime);

  String _format(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? "AM" : "PM";
    return "$hour:$minute $period";
  }

  @override
  int compareTo(TimeSlot other) {
    final thisMinutes = startTime.hour * 60 + startTime.minute;
    final otherMinutes = other.startTime.hour * 60 + other.startTime.minute;
    return thisMinutes.compareTo(otherMinutes);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'startHour': startTime.hour,
      'startMinute': startTime.minute,
      'endHour': endTime.hour,
      'endMinute': endTime.minute,
      'isBreak': isBreak,
    };
  }

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    return TimeSlot(
      id: json['id'],
      startTime: TimeOfDay(
        hour: json['startHour'],
        minute: json['startMinute'],
      ),
      endTime: TimeOfDay(
        hour: json['endHour'],
        minute: json['endMinute'],
      ),
      isBreak: json['isBreak'] ?? false,
    );
  }
}