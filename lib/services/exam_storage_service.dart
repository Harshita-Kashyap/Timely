import '../models/exam.dart';
import 'prefs_store.dart';

class ExamStorageService {
  static const _key = 'timely_exams_v1';
  static Future<void> save(List<Exam> exams) =>
      PrefsStore.writeJson(_key, exams.map((e) => e.toJson()).toList());
  static Future<List<Exam>> load() async =>
      PrefsStore.parseList(await PrefsStore.readJson(_key), Exam.fromJson);
}
