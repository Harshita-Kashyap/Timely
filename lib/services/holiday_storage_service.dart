import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/holiday.dart';

class HolidayStorageService {
  static const _key = 'timely_holidays_v1';

  static Future<void> save(List<Holiday> holidays) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(holidays.map((h) => h.toJson()).toList()));
  }

  static Future<List<Holiday>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];

    try {
      final List<dynamic> json = jsonDecode(raw);
      return json.map((h) => Holiday.fromJson(h as Map<String, dynamic>)).toList();
    } catch (e) {
      return [];
    }
  }
}
