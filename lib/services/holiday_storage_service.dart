import '../models/holiday.dart';
import 'prefs_store.dart';

class HolidayStorageService {
  static const _key = 'timely_holidays_v1';
  static Future<void> save(List<Holiday> holidays) =>
      PrefsStore.writeJson(_key, holidays.map((h) => h.toJson()).toList());
  static Future<List<Holiday>> load() async =>
      PrefsStore.parseList(await PrefsStore.readJson(_key), Holiday.fromJson);
}
