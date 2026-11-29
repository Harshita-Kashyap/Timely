import '../models/lecture_log.dart';
import 'prefs_store.dart';

class LectureLogStorageService {
  static const _key = 'timely_lecture_logs_v1';
  static Future<void> save(List<LectureLog> logs) =>
      PrefsStore.writeJson(_key, logs.map((l) => l.toJson()).toList());
  static Future<List<LectureLog>> load() async =>
      PrefsStore.parseList(await PrefsStore.readJson(_key), LectureLog.fromJson);
}
