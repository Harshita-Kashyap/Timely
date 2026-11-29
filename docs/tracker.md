# Timely – Work Tracker
Legend: ✅ done (code + tests written) · 🟡 done, needs on-device check · ⏭ deferred · 💡 idea
**Nothing here has been compiled or run (no Flutter in the authoring sandbox).** First step after copying files in: `flutter pub get && flutter analyze && flutter test`, then paste any errors back.

## A. Logic errors fixed
| # | Problem | Fix | Where | Status |
|---|---|---|---|---|
| L1 | Overall % averaged subject %s (1/1 + 1/4 showed 62.5 %, truth 40 %) | Weighted total attended / total held | `AttendanceProvider.overallPercent` | ✅ |
| L2 | Attendance per subject per day → 2-slot labs counted once | Records are per (date, slot); legacy data auto-migrated on launch; history keeps the subject | `attendance_record.dart`, `attendance_provider.dart`, `main.dart` | ✅ |
| L3 | One unreadable row (or corrupt JSON) wiped ALL data on next save | `PrefsStore`: raw copy kept in `<key>_corrupt_backup`; bad rows skipped; unknown attendance status no longer becomes "present" | `prefs_store.dart` + 7 storage services | ✅ |
| L4 | Start-up `purgeOrphaned` deleted all attendance/notes if timetable failed to load | Only purge when timetable has subjects | `main.dart` | ✅ |
| L5 | Deadline notification id used unstable `String.hashCode` → ghost reminders after restart | FNV-1a stable hash, disjoint id ranges | `notification_service.dart` | ✅ |
| L6 | Holidays didn't silence lecture reminders (infinite weekly repeats) | Rolling 14-day one-shot plan that skips holidays; re-plans on change/app resume; cancels old weekly alarms (ids < 100000) on upgrade | `reminder_planner.dart`, `notification_controller.dart` | 🟡 |
| L7 | Re-run setup left orphan lectures on re-used slot ids | Wizard clears grid (with confirm dialog); load also sanitizes ghosts/duplicates | `timetable_provider.dart`, `root_shell.dart` | ✅ |
| L8 | Unknown timezone crashed start-up; notification init failure blocked app | Fallback tz + try/catch everywhere | `notification_service.dart`, `main.dart` | 🟡 |
| L9 | Exact-alarm permission revoked → scheduling threw | Falls back to inexact alarm | `notification_service.dart` | 🟡 |
| L10 | Date picker asserted when semester start was after the viewed date | firstDate clamped | `attendance_screen.dart` | ✅ |
| L11 | Marking a holiday left attendance on that day | Confirm + clear | `root_shell.dart` | ✅ |
| L12 | Deadline due in <12 h got no reminder | Added 1-hour reminder; both cancelled on done/delete | `notes_provider.dart` | ✅ |
| L13 | Editing a note with blank description stored "" | Treated as clear | `notes_provider.dart` | ✅ |
| L14 | Manifest lacked `ScheduledNotificationReceiver` (scheduled alarms may never fire); no MY_PACKAGE_REPLACED | Fixed manifest (provided) | `AndroidManifest.xml` | 🟡 |
| L15 | iOS init missing | `DarwinInitializationSettings` added | `notification_service.dart` | 🟡 |
| L17 | **Next-lecture card could show a lecture that already ended today** (when between classes) and ignored cancelled/replaced/extra classes | Rebuilt on `entriesForDate` (future lectures only, next 7 days, overrides applied) | `next_lecture_card.dart` | ✅ |
| L18 | Cancelled class would still get a reminder, still count in attendance | Overrides feed reminders, attendance screen, pending-days detector, Home, Calendar; cancelling clears the mark (Undo restores) | `override_provider.dart`, `schedule_lookup.dart`, `reminder_planner.dart` | ✅ |
| L16 | Non-uniform border + radius pattern risks a debug assertion | Used clip + plain border in new/rewritten cards | `home_tab.dart`, `exams_screen.dart` | ✅ |

## B. New features
| Feature | Status | Notes |
|---|---|---|
| **Exams (students)** – midterm / internal / external / main / other; subject link, date, start–end, venue, syllabus notes; Upcoming/Past tabs; swipe-delete + Undo; edit; countdown; Home "Next exam" card; 4th "Exams" tab; reminders 8 PM before + 1 h before (7 AM if no time); notification tap opens Exams | ✅ code+tests / 🟡 UI on device | `exam.dart`, `exam_provider.dart`, `exams_screen.dart`, `add_exam_screen.dart`, `next_exam_card.dart` |
| **Per-lecture notes (teachers)** – tags: uploaded to ERP · saved in Excel · sent to someone · event · topic covered · substitution · other + free text; per (date, slot); from Attendance tile and Home lecture tile | ✅ code+tests / 🟡 UI | `lecture_log.dart`, `lecture_log_provider.dart`, `lecture_log_sheet.dart` |
| Attendance target (default 75 %, adjustable) | ✅ | Attendance tab → tune icon |
| "Can skip N / attend next N" advice per subject | ✅ | Attendance tab |
| Unmarked-days detector (banner + chips, jumps to date) | ✅ | `pending_attendance.dart` |
| Undo for "All present/absent"; clear single mark; swipe between days | ✅ | `attendance_screen.dart` |
| Lecture reminder body includes section/room | ✅ | planner |

### B2. Added in this round
| Feature | Status | Notes |
|---|---|---|
| **Backup & restore** (share `.json`, copy text, restore from file / clipboard; validates first; safety copy `timely_pre_restore_snapshot`; reloads all providers) | ✅ code+tests / 🟡 device (file picker, share) | `backup_service.dart`, `backup_screen.dart` — menu ⋮ → Backup & restore |
| **Exams on Calendar** (red day number + exam strip under the month) | ✅ / 🟡 UI | `calendar_tab.dart` |
| **One-off changes**: cancel · swap/substitute · extra class (even on a day off) | ✅ / 🟡 UI | Attendance tile ⋮ menu, ➕ in Attendance app bar; undo chips; shown on Home + Calendar |
| **CR tools** (students: ⋮ → CR tools): class roster (add, edit, paste list, batches), take attendance for whole class or lab batch (tap, or type `5, 12, 31-33`), saved sheets on phone, edit later, share to WhatsApp (absentees / roll nos. / presentees / full), defaulters report + CSV for Excel, share tomorrow's/today's schedule with changes, share exam schedule | ✅ code+tests / 🟡 UI | `screens/cr/*`, `share_messages.dart`, `roll_call_stats.dart` |
| New dependencies | 🟡 | `share_plus ^10.1.4`, `file_picker ^8.1.6`, `url_launcher ^6.3.1` (run `flutter pub get`; if a version conflicts, bump to the latest) |

### B3. "Helping tool beside the ERP" round
Positioning (confirmed by you): Timely does **not** replace the college ERP — it prepares, checks and speeds up what you do in it.
| Feature | Status | Notes |
|---|---|---|
| **Check with ERP** — type the portal's held/attended per subject; Timely says "ERP shows 2 fewer present than you recorded" etc. | ✅ code+tests / 🟡 UI | Attendance tab → ⇄ icon; `erp_check_provider.dart`, `erp_check_screen.dart` |
| **Export attendance** (CR + teacher) — CSV, Excel (.xlsx) or text; entire table / only present / only absent; layout: one row per student per class, or register grid (P/A per class with totals and %); details you pick: date, time, class no., subject, batch, section, year; filter by subject, batch, date range; live preview; share/save via system sheet | ✅ code+tests / 🟡 UI+Excel on device | `attendance_export.dart`, `export_service.dart`, `export_attendance_screen.dart`; new dependency `excel ^4.0.6` |
| **To upload to ERP** — teachers only (a CR cannot enter attendance in the ERP, so the CR no longer sees it) | ✅ | Class register (teacher) |
| Class details (name, section, year) and per-sheet snapshots (class no., section, year) | ✅ | Roster ⋮ → Class details |
| **Class register for teachers** — same roster, roll call, history, reports (menu "Class register") | ✅ / 🟡 UI | ⋮ menu on Home |
| **Plan bunks (what-if)** — tick classes to skip over 7/14/30 days; live projected % per subject + overall | ✅ code+tests / 🟡 UI | Attendance tab button; `bunk_planner.dart` |
| ~~Excused (medical/duty leave)~~ | ⛔ removed at your request | can be re-added later |
| Press-scale + haptics on CR hub cards and bunk tiles | ✅ | `Pressable` |

## C. UX / responsive / animation
- ✅ Status buttons rewritten (no overflow at 320 dp / big fonts, icon + text + colour, 44 dp targets)
- ✅ Content max-width 840 dp on tablets/foldables; text scale clamped 0.85–1.3 (`MaterialApp.builder`)
- ✅ Animations: staggered `FadeSlideIn` on lists, animated progress bars + count-up %, animated status tint, FAB/app-bar title transitions, `AnimatedSize` banners, `AnimatedSwitcher` day change
- ✅ FABs `heroTag: null` (no hero clashes), list bottom padding so FAB never hides content
- ✅ **Premium theme "Ink & Indigo"**: new palette (light/dark), soft shadows, 16/24 radii, nav-bar pill indicator, tabular numbers, sparkle ink, new page transition, restyled inputs/chips/sheets/snackbars (`app_theme.dart`)
- ✅ `Pressable` (97 % press scale + haptic), `Haptics`, `SkeletonBox/List`, `EmptyState` (`widgets/premium.dart`); haptics on attendance buttons + roll-call tiles
- 🟡 Verify on a small phone, a tablet, landscape, font scale 130 %

## D. Tests (`test/`)
`cr_overrides_backup_test` (roster, roll calls, stats/CSV, WhatsApp messages, overrides, planner, backup), `models_test`, `attendance_provider_test` (slot-level, weighted, migration, undo), `timetable_provider_test`, `exam_lecture_log_test`, `planner_pending_test`, `notes_syllabus_storage_test`, `fakes.dart` (FakeScheduler). No skipped tests remain.

## E. Deferred / next (priority order)
1. ⏭ Home-screen widget (needs native Android code) · notification actions (Present/Absent, needs a background handler) · (✅ end-of-class reminder done — Settings)
2. ⏭ Per-subject lecture-log history for teachers; ERP upload tracked per batch (today one tick covers both batches of the same slot)
3. ⏭ Apply `Pressable` + `SkeletonBox` + `EmptyState` across older screens (Home/Manage/Syllabus/Notes); Hero transitions; large-title app bars; reduce-motion switch
4. ⏭ Past days are shown against the CURRENT timetable (counts are always right)
5. ⏭ Use `slotOverlaps` in Manage-timetable UI; private/unmodifiable lists in `TimetableProvider`; (✅ settings screen + system theme done); Hindi/i18n; DB migration
6. ⏭ Roster: (✅ CSV file import done); student photos; per-student notes
7. 💡 CGPA calculator, share timetable as image/QR, A/B weeks, cloud sync (optional)
8. 💡 More ideas from the first analysis: one "Upcoming" feed (deadlines + exams + classes), semester projection ("max reachable %"), PDF export, quiet hours, multiple sections per slot with room-clash detection, per-section lesson plan, subject code/credits/faculty fields, CI with `flutter analyze` and `flutter test`, named routes, `context.select` to cut rebuilds

See `MARKET_ANALYSIS_AND_PREMIUM_PLAN.md` for the competitor analysis behind this order.

## F. Please verify on your side
- ✅ `build.gradle.kts` checked: desugaring is already enabled and the dependency present.
- Replace `android/app/src/main/AndroidManifest.xml` with the provided one (adds the scheduled-notification receiver and the `https` query WhatsApp sharing needs).
- `flutter pub get` (3 new packages). If `FadeForwardsPageTransitionsBuilder` is unknown on your Flutter version, swap it for `ZoomPageTransitionsBuilder()` in `app_theme.dart`.
- `USE_EXACT_ALARM` is policy-restricted on Play Store (fine for calendar/timetable apps; if rejected, drop it and keep `SCHEDULE_EXACT_ALARM`).
- Reboot test: schedule exam for tomorrow, reboot phone, confirm reminder still fires.
- Upgrade test: install over an older build → attendance history appears, per-day records become per-slot.
