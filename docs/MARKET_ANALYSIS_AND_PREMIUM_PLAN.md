# Timely – Market Analysis, Differentiation & Premium Design Plan
Written 6 Nov 2026. Based on a scan of store listings, Product Hunt launches, open-source projects and comparison sites (sources at the end), plus Timely's own code.

> **Note (29 Nov 2026):** this is background research written on 6 Nov. The "planned" and "idea" statuses below can be out of date: `tracker.md` has the real status (for example, the bunk planner and ERP check are done).

---
## 1. The landscape: six kinds of products people use today

| # | Category | Examples | What they do well (steal this) | Where they fail (our opening) |
|---|---|---|---|---|
| 1 | **Pure timetable / school planner** | Timetable – School Planner, Class Timetable (TimeTo), Weeklie, ClassTable, Student Routine Planner | Beautiful weekly grid, widgets, colour-coding, homework + exam reminders in the same app | Treat attendance as an afterthought; many hide useful features behind a subscription; no idea of "75 % rule" |
| 2 | **Attendance calculators / "bunk" tools** | BunkBuddy, BunkBar, "Can I Bunk?" web calculators, SHIT (Student Helper Integrated Tool), Collado, many GitHub hobby projects | One killer answer: *"Can I skip tomorrow and stay above 75 %?"*, plus "attend next N to recover", custom target (75/80/85 %), exam countdown, CGPA | Most are calculators where you type numbers by hand – no real timetable, no reminders, data kept in browser storage |
| 3 | **Student all-in-ones** | Absentify, MyCollegeMate, myHomework, School Buddy, Smart Timetable | Schedule + attendance with warning indicators + assignments + notes + class photos in one app | Heavy paywalls ("too many features locked"), occasional data-loss complaints, cluttered |
| 4 | **Teacher planners / gradebooks** | Planboard, Additio, iDoceo, TeacherKit, Teacher Aide, Week Plan, Common Planner | Lesson planning against a timetable, seating plans, attendance + behaviour + grades in one place, sharing plans with a colleague for cover lessons | Built for school-year Western systems (grades, standards); gradebooks called clunky; mobile versions weaker than web; subscriptions |
| 5 | **Attendance register apps** | Attendance Tracker (Applorium), TrackBoard, InClass, Attendy, Alora, School Attendance Register | **Batch CSV roster import**, one-tap roll call, reports, **export to Excel**, timetable-driven reminders so the teacher never forgets to take attendance | Cold, form-like UIs; no student-side view; subscriptions per class |
| 6 | **Institution systems (ERP / LMS)** | Edusign, PowerSchool, Moodle, Infinite Campus | Official records, real-time student info | Slow, login problems, "limited compared to website", poorly optimised for mobile – which is exactly why teachers also keep their own Excel/notes (the gap your "lecture note" feature fills) |

**Pattern:** nobody serves *student + teacher + CR* in one offline app. Student apps ignore the teacher's reality; teacher apps ignore the student's 75 % anxiety; and the person who actually runs a class WhatsApp group (the **CR**) has no tool at all – they use paper, Excel and copy-paste.

---
## 2. What users actually need (jobs-to-be-done)

### Student
1. *"What class is next, where, and with whom?"* – in ≤ 2 seconds, on the lock screen / widget.
2. *"Can I skip today?"* – exact number, not a percentage to interpret. (The single most requested thing across every bunk tool.)
3. *"What's due / what's the exam date / what's in the syllabus?"* – one list, not four apps.
4. *"My teacher cancelled / swapped the class"* – the timetable must react (so attendance maths stays correct).
5. *"Don't lose my data."* Complaints about data loss and paywalls are common in this category.
6. Trust: works offline, no sign-up, no ads, privacy-friendly ("developer does not collect any data" is a selling line for competitors).

### Teacher
1. Remember to take attendance (reminders tied to the timetable).
2. Roll call in seconds, per section/batch.
3. **Proof trail**: "uploaded to ERP", "saved in Excel", "sent to HOD" – per lecture (Timely already has this; no competitor does).
4. Syllabus covered vs planned; cover/substitution.
5. Export for the office (CSV/Excel).

### CR (Class Representative)
1. Maintain the class list once (roll, name, lab batch).
2. Take attendance of the whole class or a lab batch for a given lecture – mark only the absentees.
3. **Send it to the group/teacher on WhatsApp in a clean format** (this is the whole workflow today).
4. Keep a history on the phone; find defaulters before the teacher does.
5. Broadcast: tomorrow's schedule, class changes, exam dates.

---
## 3. Where Timely stands now

| Capability | Typical competitor | Timely today |
|---|---|---|
| Weekly timetable, colours, reminders | ✅ | ✅ (reminders skip holidays/cancelled classes) |
| Per-lecture attendance, weighted % | ⚠️ (often per day, simple average) | ✅ |
| "Can skip N / attend next N" | ✅ in bunk tools only | ✅ inside the real timetable |
| Custom target % | ✅ | ✅ |
| Exams (midterm/internal/external/main) | ✅ some | ✅ with reminders + Home card |
| Cancelled / swapped / extra classes | ⚠️ rare | ✅ |
| Teacher per-lecture proof notes | ❌ | ✅ unique |
| CR roster + roll call + WhatsApp message | ❌ | ✅ unique |
| Excel/CSV export | ✅ in register apps | ✅ (defaulters CSV) |
| Backup / restore | ⚠️ | ✅ file + clipboard |
| Offline, no account, no ads | ⚠️ | ✅ |
| **Premium look & feel** | ✅ in top apps | ✅ new theme + press/haptic layer (§6); more polish next |
| Home-screen widget | ✅ | ❌ (next) |
| Calendar sync (Google/ICS) | ✅ some | ❌ |
| Study planner / pomodoro | ✅ some | ❌ (not core) |
| CGPA calculator | ✅ BunkBuddy | ❌ (cheap to add) |

---
## 4. How Timely stands out (positioning)

> **"The class companion that knows your timetable: it tells you if you can skip, reminds you before you walk in, and lets your CR or teacher mark and share attendance in ten seconds."**

Five pillars:
1. **Answers, not numbers** – "You can skip 2 more", "Attend the next 4", "Exam in 3 days".
2. **Reacts to real life** – cancelled / swapped / extra classes, holidays, exams change every number consistently.
3. **One app for three roles** – student, teacher, CR – each sees only what they need.
4. **Shareable outputs** – WhatsApp-ready attendance, schedule changes, defaulters, exam list; CSV for Excel.
5. **Private & safe** – offline, no sign-up, one-tap backup, corrupt-data protection, undo everywhere.

---
> **Positioning note (agreed):** every college already has an ERP, so Timely is a *helper beside it* — prepare, check and speed up ERP work ("Check with ERP", "To upload to ERP", copy-ready absentee lists) rather than another record system.

## 5. Features to add (ranked by impact ÷ effort)

### Adopt from competitors
| Priority | Feature | Seen in | Effort | Status |
|---|---|---|---|---|
| P0 | Bunk **what-if planner** (pick future dates → resulting %) | BunkBar, Collado | S | ✅ done |
| P0 | Home-screen **widget** (next class + today) | Timetable apps | M | planned |
| P1 | **CSV roster import** (file picker, not just paste) | Register apps | S | paste ✅ / file planned |
| P1 | Timetable-driven **"take attendance" reminder at end of class** (not just one daily nudge) | School Attendance Register | S | planned |
| P1 | Notification **actions** (Present / Absent buttons on the notification) | – | M | planned |
| P1 | **Condonation / medical leave** flag (counts as present or excluded) – real Indian-college need | blog guides | S | removed for now (your call); easy to re-add |
| P2 | CGPA / SGPA calculator | BunkBuddy | S | idea |
| P2 | Share timetable as image / ICS / QR | Timetable apps | M | idea |
| P2 | Seating plan / lab batch roster view | Additio, TeacherKit | M | idea |
| P2 | Alternate (A/B) weeks, multiple semesters | iDoceo | M | idea |
| P3 | Cloud sync (optional) | Planboard | L | idea |

### Original to Timely (nobody has these)
- **CR "one-tap absentees"**: type `5, 12, 31-33` → marked; shows live present/absent counts; message ready.
- **Teacher proof trail** per lecture + a future "ERP pending" list (classes with attendance taken but not tagged "uploaded").
- **Class-change broadcast**: cancel a class → shareable "Changes" block for the group.
- **Defaulter early-warning** for the CR (below target in any subject).

---
## 6. Making Timely feel premium

### 6.1 What "premium" means in practice
Premium isn't more decoration; it is **consistency + restraint + responsiveness**:
- one spacing scale, one radius scale, one type scale
- low-contrast surfaces with soft shadows instead of borders everywhere
- every tap answers within ~100 ms (scale + haptic) and every transition lasts 150–350 ms
- loading shows the *shape* of content (skeleton), empty states teach the next action
- nothing jumps: state changes animate

### 6.2 New colour palette ("Ink & Indigo")
| Role | Light | Dark | Notes |
|---|---|---|---|
| Primary | `#4F46E5` indigo | `#818CF8` | calm, academic, not generic blue |
| Primary container | `#E0E7FF` | `#2A2D5E` | selection chips, nav indicator |
| Secondary / accent | `#0EA5A4` teal | `#2DD4BF` | secondary actions, "next" accents |
| Success | `#10B981` | `#34D399` | present, done |
| Danger | `#F43F5E` | `#FB7185` | absent, overdue, low attendance |
| Warning | `#F59E0B` | `#FBBF24` | not held, pending |
| Background | `#F6F7FB` | `#0C0D12` | slightly cool off-white / near-black (never pure #000) |
| Surface | `#FFFFFF` | `#14151C` | cards |
| Surface-raised | `#FFFFFF` + shadow | `#1B1D26` | sheets, dialogs |
| Outline (soft) | `#E5E7EF` | `#2A2C38` | hairlines |
| Text strong / muted | `#0F1020` / `#6B6F85` | `#F2F3F8` / `#9A9DB2` | |

Subject colours: 10 harmonious mid-saturation hues (indigo, teal, rose, amber, emerald, sky, violet, orange, lime, pink) tuned to read on both modes.

### 6.3 Tokens (single source of truth)
- **Spacing:** 4 · 8 · 12 · 16 · 24 · 32
- **Radius:** 10 (chips, inputs) · 16 (cards) · 24 (sheets, hero cards)
- **Elevation:** shadows at 4–8 % opacity, blur 16–24, y-offset 4–8 (light mode); in dark mode use lighter surface instead of shadow
- **Type scale (Inter / system):** Display 32/800 · Title 20/700 · Subtitle 16/600 · Body 14/400 · Caption 12/500 · tabular figures for percentages and times
- **Motion:** fast 150 ms (press, toggle), base 250 ms (cards, fades), slow 350 ms (page, sheet); curves `easeOutCubic` in, `easeInCubic` out, springs for drag/reorder

### 6.4 Interaction layer (what makes it *feel* expensive)
| Pattern | Flutter tool | Where in Timely |
|---|---|---|
| Press scale 0.97 + light haptic | `AnimatedScale` / custom `Pressable` + `HapticFeedback.selectionClick()` | status buttons, roll-call tiles, cards |
| Staggered entrance | `TweenAnimationBuilder` (`FadeSlideIn`, done) | lists on every tab |
| Animated numbers / bars | `TweenAnimationBuilder` (done) | attendance %, progress |
| Skeleton shimmer | custom shimmer (`SkeletonBox`) | first load, import/restore |
| Hero transitions | `Hero` | subject colour dot → detail, exam card → edit |
| Shared-axis page transitions | `PageTransitionsTheme` | all routes |
| Success moments | small check-draw / confetti only on milestones | "everyone present", backup saved |
| Haptics | `HapticFeedback.lightImpact/selectionClick/mediumImpact` | toggles light, destructive medium |
| Empty states | illustration-free icon + 1-line teaching + CTA | every list |
| Large-title app bars, blur sheets | `SliverAppBar.large`, `BackdropFilter` | Home, CR tools |

### 6.5 Performance rules (keep 60/120 fps)
- `const` constructors; split large `build` methods; `context.select` instead of `watch` for single fields
- `ListView.builder` / `SliverGrid` for long lists (roll call already uses it)
- never run animations inside `IndexedStack` pages that are off-screen; cap stagger at 8 items (done)
- avoid `Opacity` on big subtrees → use `FadeTransition` / `AnimatedOpacity`
- precompute counts (done: attendance cache)

### 6.6 Accessibility = premium too
44–48 dp targets, text scale clamped 0.85–1.3, colour never the only signal (icons + words on status buttons), semantic labels on custom tiles, respect "reduce motion" (`MediaQuery.disableAnimations`).

---
## 7. Implementation plan (this round)
1. ✅ Finish wiring: overrides (cancel/swap/extra), CR tools, backup, exams on calendar.
2. ✅ New theme: palette, typography, component themes (cards, nav bar, chips, inputs, buttons, sheets, snackbars, page transitions) – one file, propagates everywhere.
3. ✅ Shared premium widgets: `Pressable`, `SkeletonBox`, `Haptics`, `EmptyState`, `SectionHeader`.
4. ✅ Haptics on the high-frequency controls (attendance buttons, roll-call tiles). Press-scale `Pressable` is available for cards (not yet applied everywhere).
5. Next round: widget, what-if planner, notification actions, condonation, Hero transitions.

---
## Sources (paraphrased, not quoted)
- Timetable app roundups and alternative lists: appshunter.io (Timetable, ClassTable, student productivity topics), itechguides "10 best timetable apps for Android 2026", IzzyOnDroid "School Organizers"
- Attendance register & student all-in-ones: appshunter.io "school attendance tracker", mwm.ai (School Attendance Register, Absentify), Edusign
- Bunk / attendance calculators: Product Hunt (BunkBuddy, Collado, Attendance Calculator), App Store (BunkBar, SHIT), fossunited hackathon project, several free web calculators
- Teacher tools: weekplan.net "7 best teacher planner apps", educationalappstore.com classroom management list, Capterra/Slashdot/TrustRadius comparisons (TeacherKit, Additio, iDoceo, Planboard)
- Flutter polish: pub.dev packages `flutter_micro_interactions`, `happenings_ui`, `m3e_*` (patterns only – Timely implements these natively without new dependencies)
