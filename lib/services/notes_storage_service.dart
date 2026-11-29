import '../models/daily_note.dart';
import 'prefs_store.dart';

class NotesStorageService {
  static const _key = 'timely_notes_v1';
  static Future<void> save(List<DailyNote> notes) =>
      PrefsStore.writeJson(_key, notes.map((n) => n.toJson()).toList());
  static Future<List<DailyNote>> load() async =>
      PrefsStore.parseList(await PrefsStore.readJson(_key), DailyNote.fromJson);
}
