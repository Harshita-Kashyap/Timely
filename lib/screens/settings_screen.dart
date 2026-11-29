import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';

/// One place for the few preferences that matter: look, reminder timing
/// and feedback. Every change applies immediately.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    final scheme = Theme.of(context).colorScheme;

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.sm),
          child: Text(title.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: scheme.outline)),
        );

    Widget chips<T>(List<T> options, T selected, String Function(T) label, void Function(T) onPick) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Wrap(
            spacing: AppSpace.sm,
            children: [
              for (final o in options)
                ChoiceChip(label: Text(label(o)), selected: o == selected, onSelected: (_) => onPick(o)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.xl),
        children: [
          section('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.phone_android), label: Text('System')),
                ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => s.setThemeMode(v.first),
            ),
          ),
          SwitchListTile(
            title: const Text('Week starts on Sunday'),
            subtitle: const Text('Calendar layout'),
            value: s.weekStartsOnSunday,
            onChanged: s.setWeekStartsOnSunday,
          ),
          SwitchListTile(
            title: const Text('Haptic feedback'),
            subtitle: const Text('Small vibration when you tap buttons'),
            value: s.haptics,
            onChanged: s.setHaptics,
          ),
          section('Class reminders'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Text('Remind me before a class starts'),
          ),
          const SizedBox(height: AppSpace.sm),
          chips<int>(SettingsProvider.leadMinuteOptions, s.lectureLeadMinutes, (m) => '$m min', s.setLectureLead),
          SwitchListTile(
            title: const Text('"Class over" reminder'),
            subtitle: const Text('When a class ends, tap the notification to mark attendance'),
            value: s.endOfClassReminder,
            onChanged: s.setEndOfClassReminder,
          ),
          section('Deadlines'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Text('First reminder before the due time'),
          ),
          const SizedBox(height: AppSpace.sm),
          chips<int>(SettingsProvider.deadlineLeadOptions, s.deadlineLeadHours, (h) => '$h h', s.setDeadlineLead),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
            child: Text(
              'A 1-hour reminder is always kept. A new lead time applies to deadlines you add or edit from now on.',
              style: TextStyle(fontSize: 12.5, color: scheme.outline),
            ),
          ),
        ],
      ),
    );
  }
}
