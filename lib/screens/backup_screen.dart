import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../providers/attendance_provider.dart';
import '../providers/erp_check_provider.dart';
import '../providers/exam_provider.dart';
import '../providers/holiday_provider.dart';
import '../providers/lecture_log_provider.dart';
import '../providers/notes_provider.dart';
import '../providers/override_provider.dart';
import '../providers/roll_call_provider.dart';
import '../providers/roster_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/syllabus_provider.dart';
import '../providers/timetable_provider.dart';
import '../services/backup_service.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';

/// Backup & restore of ALL app data (timetable, attendance, notes, exams,
/// roster, saved attendance sheets...).
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
    } on BackupException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareFile() => _run(() async {
        final data = await BackupService.exportAll();
        await ShareService.shareFile(
          fileName: 'timely_backup_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json',
          content: data,
          mimeType: 'application/json',
          text: 'Timely backup',
        );
      });

  Future<void> _copy() => _run(() async {
        await ShareService.copy(await BackupService.exportAll());
        _snack('Backup copied. Paste it into Notes / WhatsApp "message yourself" to keep it safe.');
      });

  Future<void> _restoreFile() => _run(() async {
        final res = await FilePicker.platform.pickFiles(withData: true);
        final bytes = res?.files.single.bytes;
        if (bytes == null) return;
        await _confirmAndRestore(utf8.decode(bytes, allowMalformed: true));
      });

  Future<void> _restoreClipboard() => _run(() async {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        final text = data?.text;
        if (text == null || text.trim().isEmpty) throw BackupException('Clipboard is empty.');
        await _confirmAndRestore(text);
      });

  Future<void> _confirmAndRestore(String raw) async {
    BackupService.decode(raw); // validate first (throws BackupException)
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Replace all data?'),
        content: const Text('Everything currently in the app is replaced by the backup. '
            'A safety copy of your current data is kept internally.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // Grab providers before awaiting.
    final timetable = context.read<TimetableProvider>();
    final attendance = context.read<AttendanceProvider>();
    final holidays = context.read<HolidayProvider>();
    final notes = context.read<NotesProvider>();
    final syllabus = context.read<SyllabusProvider>();
    final exams = context.read<ExamProvider>();
    final logs = context.read<LectureLogProvider>();
    final overrides = context.read<OverrideProvider>();
    final roster = context.read<RosterProvider>();
    final calls = context.read<RollCallProvider>();
    final erp = context.read<ErpCheckProvider>();
    final settings = context.read<SettingsProvider>();

    final n = await BackupService.importAll(raw);
    await Future.wait([
      timetable.loadFromStorage(),
      attendance.loadFromStorage(),
      holidays.loadFromStorage(),
      notes.loadFromStorage(),
      syllabus.loadFromStorage(),
      exams.loadFromStorage(),
      logs.loadFromStorage(),
      overrides.loadFromStorage(),
      roster.loadFromStorage(),
      calls.loadFromStorage(),
      erp.loadFromStorage(),
      settings.loadFromStorage(),
    ]);
    exams.rescheduleAll();
    _snack('Restored $n data sets.');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget card(IconData icon, String title, String sub, VoidCallback? onTap) => Material(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            leading: Icon(icon, color: scheme.primary),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sub),
            onTap: _busy ? null : onTap,
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.lg),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Text('Your data lives only on this phone. Back it up before changing phones or reinstalling.',
              style: TextStyle(color: scheme.outline)),
          const SizedBox(height: AppSpace.lg),
          card(Icons.ios_share, 'Share backup file', 'Save to Drive, send on WhatsApp / email', _shareFile),
          const SizedBox(height: AppSpace.sm),
          card(Icons.copy, 'Copy backup text', 'Paste it anywhere to keep it', _copy),
          const SizedBox(height: AppSpace.xl),
          const Text('Restore', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.sm),
          card(Icons.folder_open, 'Restore from file', 'Pick a Timely backup (.json)', _restoreFile),
          const SizedBox(height: AppSpace.sm),
          card(Icons.content_paste, 'Restore from copied text', 'Uses what is on your clipboard', _restoreClipboard),
        ],
      ),
    );
  }
}
