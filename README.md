# Timely

An offline class companion for **students, teachers and CRs (class representatives)**, built with Flutter.
It knows your timetable, tells you if you can skip a class, reminds you before you walk in, and lets a CR
or teacher mark and share attendance in seconds.

Timely is a **helper beside your college ERP**, not a replacement: it prepares, checks and speeds up what you do there.
No account, no ads, no tracking. All data stays on the phone.

## What it does

**Everyone**
- Weekly timetable with a setup wizard, colours, holidays and a "next lecture" card
- Lecture reminders (skip holidays and cancelled classes), including room and section
- One-off changes: cancel, swap or substitute, extra class
- Calendar with holidays and exams
- Backup and restore (share a `.json` file or copy as text)
- Light and dark theme ("Ink & Indigo"), animations and haptics, scales to small phones and tablets

**Students**
- Attendance per lecture, with a weighted overall percentage and a target you can change (default 75%)
- "Can skip N / attend next N" advice per subject
- **Plan bunks:** pick future classes to skip and see the projected percentage
- **Check with ERP:** compare your numbers with the portal's
- Exams (midterm, internal, external, main) with countdown and reminders
- Notes, deadlines and syllabus progress

**CR tools** (students: menu, then CR tools)
- Class roster with lab batches, paste a list to add students
- Whole-class or batch roll call: tap, or type `5, 12, 31-33`
- Share to WhatsApp (absentees, roll numbers, presentees or full list), defaulters report
- Export attendance as CSV, Excel or text; share tomorrow's schedule with changes, or the exam schedule

**Teachers**
- Class register (same roster and roll call, with history and reports)
- Per-lecture notes: uploaded to ERP, saved in Excel, sent to someone, event, topic covered, substitution
- "To upload to ERP" list

## Run

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Notes:
- Android: use the provided `AndroidManifest.xml` (it has the scheduled-notification receiver and the `https` query WhatsApp sharing needs). Desugaring must be enabled.
- If `FadeForwardsPageTransitionsBuilder` is unknown on your Flutter version, replace it with `ZoomPageTransitionsBuilder()` in `app_theme.dart`.
- `USE_EXACT_ALARM` can be restricted on the Play Store. If rejected, drop it and keep `SCHEDULE_EXACT_ALARM`.
- Main packages: `provider`, `flutter_local_notifications`, `timezone`, `share_plus`, `file_picker`, `url_launcher`, `excel`.

## Where things are

- `models/`, `providers/`, `services/`: data, state and storage. Storage keeps a `<key>_corrupt_backup` copy if data cannot be read.
- `screens/`, `screens/cr/`, `widgets/`: UI. `widgets/premium.dart` holds `Pressable`, `SkeletonBox`, `EmptyState`.
- `test/`: 142 unit tests (not yet run, see status).

## Docs

| File | What it is |
|---|---|
| `PROJECT_STATUS.md` | Current state and what to do next. Start here |
| `tracker.md` | Full work log: fixes, features, UX, tests, backlog |
| `MARKET_ANALYSIS_AND_PREMIUM_PLAN.md` | Competitor research, positioning and the design system |
