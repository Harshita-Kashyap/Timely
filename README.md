# Timely

An offline college companion for **students, teachers, and CRs (class representatives)**, built with Flutter.

Know your timetable, check whether you can skip a class, get reminders before lectures, and manage or share attendance in seconds.

Timely is a **helper alongside your college ERP, not a replacement**. It helps you prepare, check, and speed up everyday academic tasks. No account, no ads, no tracking. All data stays on your phone.

## Features

### Everyone
- Weekly timetable with setup wizard, custom colours, holidays, and a next-lecture card
- Lecture reminders that account for holidays and cancelled classes, including room and section details
- One-off timetable changes: cancellations, swaps, substitutions, and extra classes
- Calendar for holidays and exams
- Backup and restore using `.json` files or copied text
- Light and dark themes (Ink & Indigo), animations, and haptics
- Responsive layouts for small phones and tablets

### Students
- Lecture-wise attendance with weighted overall percentage and customizable attendance target (75% by default)
- **Bunk calculator:** see how many classes you can skip or need to attend next for each subject
- **Plan bunks:** select future classes to skip and preview projected attendance
- **Check with ERP:** compare locally calculated attendance with your college portal
- Exam tracking for midterms, internals, externals, and main exams, with countdowns and reminders
- Notes, deadlines, and syllabus progress tracking

### CR Tools
*Available through Menu → CR Tools.*

- Class roster management with lab batches and bulk student addition
- Whole-class or batch-wise roll calls using taps or roll-number input (e.g. `5, 12, 31-33`)
- Share attendance through WhatsApp: absentees, roll numbers, presentees, or complete lists
- Generate defaulter reports
- Export attendance as CSV, Excel, or text
- Share upcoming schedules with timetable changes and exam schedules

### Teachers
- Class register with roster management, roll calls, history, and reports
- Per-lecture notes covering ERP uploads, Excel records, sharing, events, topics covered, and substitutions
- Dedicated **To Upload to ERP** list for pending records

## Getting Started

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Android Setup Notes

- Use the provided `AndroidManifest.xml`, which includes the scheduled-notification receiver and the `https` query required for WhatsApp sharing.
- Android desugaring must be enabled.
- If `FadeForwardsPageTransitionsBuilder` is unavailable in your Flutter version, replace it with `ZoomPageTransitionsBuilder()` in `app_theme.dart`.
- `USE_EXACT_ALARM` may be restricted by Google Play. If rejected, remove it and retain `SCHEDULE_EXACT_ALARM`.

## Main Packages

`provider`, `flutter_local_notifications`, `timezone`, `share_plus`, `file_picker`, `url_launcher`, `excel`.

## Project Structure

- `models/`, `providers/`, `services/` — data models, state management, and storage.
- Storage maintains a `<key>_corrupt_backup` copy if data cannot be read.
- `screens/`, `screens/cr/`, `widgets/` — application UI and components.
- `widgets/premium.dart` — reusable `Pressable`, `SkeletonBox`, and `EmptyState` widgets.
- `test/` — unit tests (142 tests; execution status should be verified).

## Documentation

| Document | Description |
|---|---|
| [Project Status](docs/PROJECT_STATUS.md) | Current development status and next steps. Start here. |
| [Development Tracker](docs/tracker.md) | Detailed work log covering fixes, features, UX, tests, and backlog. |
| [Market Analysis & Premium Plan](docs/MARKET_ANALYSIS_AND_PREMIUM_PLAN.md) | Competitor research, product positioning, and design system. |
