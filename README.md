# Daymark

**Version 1.0.2027 (1)**

Daymark is a source-available, completely free-to-use native SwiftUI planning application for macOS. It keeps all of your tasks, goals, routines, finances, reading list, study schedule, social media pipeline, notes, and reminders offline in plain, human-readable local files that you can back up by simply copying a single folder.

- **Website:** https://adityakhullar.in/daymark/
- **GitHub:** https://www.github.com/daymark
- **Donate:** https://paypal.me/adityakkhullar

---

## Features (Build 1.0.2027)

### Today (Daily Page) — `⌘1`
- **To-Do List** with priority focus star, optional link to quarterly goals, inline editing, completion checkmarks, and an optional carry-over prompt for unfinished tasks from the previous day.
- **Important Events** with optional time, notes, and sorting.
- **Log & Journal** stored as plain Markdown with one-click timestamp insertion (`⌘⇧T`, honoring `24-Hour` or `12-Hour` format), optional word count, and photo attachments (with drag-and-drop and captions).
- **Morning & Night Routines** auto-populated from customizable templates.
- **Weekly Maintenance Plan** that appears alongside your daily page on a configurable day (default: Sunday).
- **Habit Tracker** with 7-day rolling dots and streak tracking.
- **Sidebar Calendar** defaulting to a full Month view with a toggle to switch to Week view (and option to hide it in Settings).

### Quarterly Goals — `⌘2`
- **2×2 yearly grid** displaying `Q1`–`Q4` side by side with year switcher arrows.
- Per-quarter theme, status tracking, color tags, manual progress slider, or milestone-driven automatic progress.
- Full goal editor allowing goals to be moved across `Q1`–`Q4`.

### Habits & Routines — `⌘3`
- Manage default **Morning Routine**, **Night Routine**, and **Weekly Maintenance Plan** checklists (add, rename, reorder, remove, and configure maintenance day).
- **Custom Habit Tracker** with daily/weekday schedules, accent colors, completion percentages, streaks, and a 30-day visual matrix.

### Finances — `⌘4`
- **First-visit Currency Setup** prompting you to choose your currency (`INR`, `USD`, `EUR`, `GBP`, `JPY`, `AUD`, `CAD`, `SGD`, `AED`, `CHF`) and number system (`Indian` lakhs/crores or `International` thousands/millions/billions) the first time you open Finances.
- **Transactions & Income** with category, payment mode, and date (defaulting to today).
- **Monthly List & Sorting**: filter by `All`, `Expenses`, or `Income`, and sort by `Date (31–1)`, `Date (1–31)`, `Category`, or `Payment Mode (31–1)`.
- **Account Balances & Carry-Forward**: live balances across payment modes (supporting `0` and negative/debit opening balances) with optional automatic monthly balance carry-forward.
- **Charts**: spending & income **line chart** (Quarter default / Year) and **donut/pie breakdown** (Category default / Payment Mode).
- **Recurring Subscriptions**: automatically added to every month on their due date until deleted.
- **Systematic Investments Plan (SIP)**: auto-categorized as `Investments` every month until modified or deleted from a later month, which stops future recurrence.
- **Instalments**: fixed-term monthly purchases with manually chosen category, payment method, payment day, start month/year, and inclusive finish month/year (automatically stops after the final month).

### Reading List — `⌘5`
- Track intended, active, and finished books with title, author, genre, status, start date, planned end date, and finished date.
- Optional **portrait cover picture** attached to each book (displayed on rows and the book notes page).
- **Yearly overview cards** (`Read`, `Added`, `Reading`, `Want to Read`) with an optional **annual reading goal** progress bar.
- Filter by status (`All`, `Reading`, `Want to Read`, `Finished`) and sort/group by **Status**, **Quarter (`Q1–Q4` / `Q4–Q1`)**, or **Month (`Jan–Dec` / `Dec–Jan`)**.
- Dedicated distraction-free **Notes & Highlights** page per book stored in Markdown.

### Study Planner — `⌘6`
- **Subjects & Extra Courses Gallery**: card-based view with customizable **cover photos**, wrapping color-coded class day pills, class time slots, period/code badges, instructor, credits, and semester tags, with tabs for `Subjects`, `Extra Courses`, and `All`.
- **Semesters**: define semester timeframes with live status (`Upcoming`, `Active`, `Completed`), progress bar, days remaining, and click-to-filter subjects.
- **Study Calendar & Tasks**: full **Month** view (default) with **Week** view toggle, subtle indicators for pending tasks, exams, and projects, and a selected-day task panel with quick inline add and subject tagging.
- **Upcoming Exams & Projects**: filterable by `All`, `Exams`, or `Projects`, with countdown labels, completion checkboxes, optional times, and syllabus/deliverable notes.

### Social Media Manager — `⌘7`
- **Content Calendar** with **Month** (default) and **Week** views showing platform dots/chips and a selected-day pane.
- **Content Pipeline** tracking all requested properties per post:
  - Platform (customizable list in Settings)
  - Planning (tick)
  - Scripting (tick)
  - Recording (tick)
  - Edited (tick)
  - Thumbnail / Description (tick)
  - Notes
  - Due Date
- Interactive inline stage checkboxes, readiness counters, countdown labels, and platform/status filtering.

### Notes — `⌘8`
- Independent two-pane workspace for **timestamped Markdown notes**.
- Search across titles, tags, and bodies; filter by tag; pin important notes; insert timestamps inline.
- Convert any note into a daily **To-Do task** or a recurring **Reminder** in one click.

### Reminders — `⌘9`
- Standalone manager for recurring reminders (`Every day`, `Weekdays`, `Weekends`, `Weekly`, `Monthly`) with custom times and notes.
- Dual notification delivery: native system notifications plus floating in-app alert banners (with configurable sound on/off).

### Menu Bar Integration
- Quick-view popover showing today's latest tasks (configurable `1–8`, default `3`), important events (configurable `1–8`, default `3`), **Open Daymark**, and **Quit**.
- Closing the main window keeps Daymark running quietly in the menu bar.

### First-Time Setup & Offline Profile
- Streamlined 2-step onboarding: **License (EULA)** acceptance and **Offline Profile** setup (name and optional profile photo) with an offline privacy disclaimer.

### Settings Window (`Daymark → Settings…`, `⌘,`)
- **General**: Profile management, **Appearance** (`System` default, `Light`, `Dark`), **Defaults & Behavior** (journal timestamp format `24-Hour` / `12-Hour`, menu bar task/event limits, reminder sound toggle), and keyboard shortcuts.
- **Customize**: Show/hide individual panels across Today, Reading List, Study Planner, Social Media, and Finances; configure annual reading goal, default reading sort, default calendar modes (`Month` / `Week`), custom social platforms; and **disable entire sections outright** (hiding them from the sidebar, shortcuts, menus, and pausing notifications while keeping existing data intact).
- **Routines**: Edit default Morning, Night, and Weekly Maintenance templates and day.
- **Finances**: Currency, number notation (`Indian` / `International`), monthly balance rollover toggle, spending/income categories, and payment modes with opening balances (including negative debit balances).
- **Backups**: Storage location viewer, `Show in Finder`, `Export Backup…` (`.zip` archive), `Change Folder…`, `Refresh`, and storage summary.
- **Reset**: Wipe all Daymark data (with warning and backup prompt) and restart from first-time setup.
- **About**: App description, website, GitHub repository, Donate link, copyright, and interactive EULA viewer.

---

## Local Data & Backups

By default, all data is stored under `~/Daymark/`:

```text
~/Daymark/
├── README.txt
├── config.json                 # Routines, habits, UI & feature preferences
├── profile.json                # Offline profile name, EULA status
├── profile/                    # Optional offline profile photo
├── reminders.json              # Custom recurring reminders
├── goals/YYYY-Q#.json          # Quarterly goals & milestones
├── daily/YYYY-MM-DD.json       # Daily tasks, events, routines, habits
├── journal/YYYY-MM-DD.md       # Daily logging journal entries
├── photos/YYYY-MM-DD/          # Journal photo attachments
├── finances/
│   ├── settings.json           # Currency, notation, categories, payment modes
│   ├── subscriptions.json      # Recurring monthly subscriptions
│   ├── sips.json               # Systematic Investments Plan items
│   ├── instalments.json        # Fixed-term monthly instalments
│   └── YYYY-MM.json            # Monthly transactions & income
├── reading/
│   ├── books.json              # Reading list metadata
│   ├── notes/<id>.md           # Per-book Markdown notes
│   └── covers/                 # Optional book cover pictures
├── study/
│   ├── planner.json            # Semesters, subjects, tasks, exams & projects
│   └── covers/                 # Custom subject/course cover photos
├── social/
│   └── plans.json              # Social media publishing calendar & checklists
└── notes/
    ├── index.json              # Standalone notes metadata & timestamps
    └── body/<id>.md            # Per-note Markdown files
```

To back up manually, copy the `~/Daymark/` folder anywhere safe (or use **Settings → Backups → Export Backup…** to create a `.zip` archive).

---

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘1`–`⌘9` | Switch between enabled sections (`Today` through `Reminders`) |
| `⌘[` / `⌘]` | Previous / Next day |
| `⌘T` | Jump back to Today |
| `⌘⇧T` | Insert current timestamp in daily journal |
| `⌘,` | Open Settings |
| `⌘⇧R` | Refresh data from disk |

---

## Building, Testing & Packaging

Requires macOS with Swift Command Line Tools (`MacOSX26.5.sdk` is used automatically by the build script).

```bash
# Run unit tests (Swift Testing — 17 tests)
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift test

# Build & ad-hoc sign dist/Daymark.app (bundles 16 Gotham font files & registers with LaunchServices)
./scripts/build_app.sh

# Export installer package dist/Daymark-1.0.2027.pkg (installs to /Applications/Daymark.app)
./scripts/build_pkg.sh
```

---

## License & Copyright

© Aditya Khullar 2027.  
Use of this software is subject to the End User License Agreement ([EULA.txt](EULA.txt)).
