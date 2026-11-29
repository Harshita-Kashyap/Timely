# Deferred tests

`settings_planner_test.dart.txt` was written for a Settings feature that is not in `lib/` yet
(`SettingsProvider`, `planLectureReminders(endReminders:)`, `PlannedReminder.payload`,
`NotesProvider(leadHours:)`). It could not compile, so it was moved out of `test/`.
When the settings screen (tracker §E.5) and the end-of-class reminder (§E.1) are built,
rename it back to `test/settings_planner_test.dart`.
