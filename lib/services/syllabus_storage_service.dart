import '../models/syllabus_topic.dart';
import 'prefs_store.dart';

class SyllabusStorageService {
  static const _key = 'timely_syllabus_v1';
  static Future<void> save(List<SyllabusTopic> topics) =>
      PrefsStore.writeJson(_key, topics.map((t) => t.toJson()).toList());
  static Future<List<SyllabusTopic>> load() async => PrefsStore.parseList(
      await PrefsStore.readJson(_key), SyllabusTopic.fromJson);
}
