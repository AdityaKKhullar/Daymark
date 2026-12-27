import AppKit
import SwiftUI
import UniformTypeIdentifiers

private enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case customize
    case routines
    case finances
    case backups
    case reset
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .customize: return "Customize"
        case .routines: return "Routines"
        case .finances: return "Finances"
        case .backups: return "Backups"
        case .reset: return "Reset"
        case .about: return "About"
        }
    }

    var systemImage: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .customize: return "square.grid.2x2"
        case .routines: return "checklist"
        case .finances: return "indianrupeesign.circle"
        case .backups: return "folder"
        case .reset: return "arrow.counterclockwise"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @Bindable var store: PlannerStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("Daymark.appearance") private var appearanceMode: String = "system"
    @AppStorage("Daymark.sidebarCalendarMode") private var sidebarCalendarMode: String = "month"
    @AppStorage("Daymark.studyCalendarMode") private var studyCalendarMode: String = "month"
    @AppStorage("Daymark.socialCalendarMode") private var socialCalendarMode: String = "month"
    @State private var selectedTab: SettingsTab = .general
    @State private var newSocialPlatform: String = ""
    @State private var backupError: String? = nil
    @State private var showingResetConfirmation = false

    private var visibleSettingsTabs: [SettingsTab] {
        SettingsTab.allCases.filter { tab in
            if tab == .finances {
                return store.config.uiPreferences.isSectionVisible(.finances)
            }
            return true
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                // Page header + clean section tabs
                VStack(alignment: .leading, spacing: 18) {
                    Text("Settings")
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)

                    HStack(spacing: 4) {
                        ForEach(visibleSettingsTabs) { tab in
                            let selected = selectedTab == tab
                            let tabIcon = tab == .finances ? store.financeSettings.currency.sidebarSystemImage : tab.systemImage
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    selectedTab = tab
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: tabIcon)
                                        .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
                                    Text(tab.title)
                                        .font(Theme.font(size: 12.5, weight: selected ? .medium : .regular))
                                }
                                .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(selected ? Theme.surface : Color.clear)
                                        .shadow(color: selected ? .black.opacity(0.06) : .clear, radius: 2, y: 1)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(selected ? Theme.hairline : Color.clear, lineWidth: 0.75)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                }

                // Tab content
                switch selectedTab {
                case .general:
                    generalTab
                case .customize:
                    customizeTab
                case .routines:
                    routinesTab
                case .finances:
                    FinanceSettingsSection(store: store)
                case .backups:
                    backupsTab
                case .reset:
                    resetTab
                case .about:
                    aboutTab
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 34)
            .frame(maxWidth: 880, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(isPresented: $showingResetConfirmation) {
            ResetConfirmationSheet(
                onExportBackup: { exportZipBackup() },
                onConfirmReset: {
                    store.resetAllDataAndRestartSetup()
                    dismiss()
                }
            )
        }
    }

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 36) {
            ProfileSettingsCard(store: store)

            VStack(alignment: .leading, spacing: 14) {
                sectionHeading(
                    title: "Appearance",
                    subtitle: "Follows your Mac's setting by default. Choose Light or Dark to override."
                )

                PlannerCard(padding: 22) {
                    HStack(alignment: .center, spacing: 16) {
                        Text("Theme")
                            .font(Theme.font(size: 14, weight: .medium))
                            .foregroundStyle(Theme.ink)

                        Spacer()

                        HStack(spacing: 4) {
                            appearanceButton(title: "System", mode: "system", icon: "circle.lefthalf.filled")
                            appearanceButton(title: "Light", mode: "light", icon: "sun.max")
                            appearanceButton(title: "Dark", mode: "dark", icon: "moon")
                        }
                        .padding(3)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                sectionHeading(
                    title: "Defaults & Behavior",
                    subtitle: "Fine-tune time formatting, menu bar density, and reminder alerts."
                )

                let prefs = store.config.uiPreferences
                PlannerCard(padding: 22) {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            Image(systemName: "clock")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Journal Timestamp Format")
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text(prefs.use24HourTime ? "24-hour (e.g. 14:30)" : "12-hour (e.g. 2:30 PM)")
                                    .font(Theme.font(size: 11.5))
                                    .foregroundStyle(Theme.secondaryInk)
                            }
                            Spacer()
                            HStack(spacing: 2) {
                                segmentedChoiceButton(label: "24-Hour", selected: prefs.use24HourTime) {
                                    store.updateUIPreferences { $0.use24HourTime = true }
                                }
                                segmentedChoiceButton(label: "12-Hour", selected: !prefs.use24HourTime) {
                                    store.updateUIPreferences { $0.use24HourTime = false }
                                }
                            }
                            .padding(2)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))
                        }
                        .padding(.vertical, 10)

                        Divider().opacity(0.4)

                        HStack(spacing: 14) {
                            Image(systemName: "menubar.rectangle")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Menu Bar Tasks Shown")
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text("Number of latest tasks visible from the menu bar")
                                    .font(Theme.font(size: 11.5))
                                    .foregroundStyle(Theme.secondaryInk)
                            }
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { prefs.menuBarTaskLimit },
                                    set: { val in store.updateUIPreferences { $0.menuBarTaskLimit = val } }
                                ),
                                in: 1...8
                            ) {
                                Text("\(prefs.menuBarTaskLimit)")
                                    .font(Theme.font(size: 13, weight: .medium))
                                    .monospacedDigit()
                            }
                            .fixedSize()
                        }
                        .padding(.vertical, 10)

                        Divider().opacity(0.4)

                        HStack(spacing: 14) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Menu Bar Events Shown")
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text("Number of important events visible from the menu bar")
                                    .font(Theme.font(size: 11.5))
                                    .foregroundStyle(Theme.secondaryInk)
                            }
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { prefs.menuBarEventLimit },
                                    set: { val in store.updateUIPreferences { $0.menuBarEventLimit = val } }
                                ),
                                in: 1...8
                            ) {
                                Text("\(prefs.menuBarEventLimit)")
                                    .font(Theme.font(size: 13, weight: .medium))
                                    .monospacedDigit()
                            }
                            .fixedSize()
                        }
                        .padding(.vertical, 10)

                        Divider().opacity(0.4)

                        toggleRow(
                            title: "Reminder Sound",
                            subtitle: "Play a chime when recurring reminders fire",
                            icon: "speaker.wave.2",
                            isOn: Binding(
                                get: { prefs.reminderSoundEnabled },
                                set: { val in store.updateUIPreferences { $0.reminderSoundEnabled = val } }
                            )
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                sectionHeading(
                    title: "Keyboard Shortcuts",
                    subtitle: "Move around Daymark without leaving the keyboard."
                )

                PlannerCard(padding: 22) {
                    VStack(spacing: 0) {
                        shortcutRow(keys: ["⌘1–⌘9"], desc: "Switch between enabled pages (Today through Reminders)")
                        Divider().opacity(0.4)
                        shortcutRow(keys: ["⌘[", "⌘]"], desc: "Move to previous or next day")
                        Divider().opacity(0.4)
                        shortcutRow(keys: ["⌘T"], desc: "Jump back to Today")
                        Divider().opacity(0.4)
                        shortcutRow(keys: ["⌘,"], desc: "Open Settings")
                        Divider().opacity(0.4)
                        shortcutRow(keys: ["⌘⇧T"], desc: "Insert current time in daily journal")
                    }
                }
            }
        }
    }

    private var customizeTab: some View {
        let prefs = store.config.uiPreferences
        return VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .center) {
                sectionHeading(
                    title: "Customize Workspace",
                    subtitle: "Choose which sidebar pages and sections you want to see. Hidden data stays safely saved."
                )
                Spacer()
                Button("Show All") {
                    store.resetUIPreferences()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12, weight: .medium))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accentSoft))
            }

            // App Features & Pages
            VStack(alignment: .leading, spacing: 12) {
                Text("App Features & Pages")
                    .font(Theme.font(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)

                PlannerCard(padding: 20) {
                    VStack(spacing: 0) {
                        toggleRow(
                            title: "Sidebar Calendar",
                            subtitle: "Month or week mini calendar below navigation links",
                            icon: "calendar",
                            isOn: Binding(
                                get: { prefs.showSidebarCalendar },
                                set: { val in store.updateUIPreferences { $0.showSidebarCalendar = val } }
                            )
                        )
                        ForEach(SidebarSection.allCases.filter { $0 != .daily }) { section in
                            Divider().opacity(0.4)
                            toggleRow(
                                title: section.title,
                                subtitle: prefs.isSectionVisible(section)
                                    ? "Enabled across sidebar, menus, and shortcuts"
                                    : "Disabled (existing data is kept safely)",
                                icon: section.systemImage,
                                isOn: Binding(
                                    get: { prefs.isSectionVisible(section) },
                                    set: { val in
                                        store.updateUIPreferences { $0.setSectionVisible(section, val) }
                                        if section == .finances && !val && selectedTab == .finances {
                                            selectedTab = .customize
                                        }
                                    }
                                )
                            )
                        }
                    }
                }
            }

            // Today page panels
            VStack(alignment: .leading, spacing: 12) {
                Text("Today Page")
                    .font(Theme.font(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)

                PlannerCard(padding: 20) {
                    VStack(spacing: 0) {
                        toggleRow(
                            title: "To-Do List",
                            subtitle: "Daily task list and priorities",
                            icon: "checklist",
                            isOn: Binding(
                                get: { prefs.showDailyTodos },
                                set: { val in store.updateUIPreferences { $0.showDailyTodos = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Log & Journal",
                            subtitle: "Daily notes and photo attachments",
                            icon: "book.pages",
                            isOn: Binding(
                                get: { prefs.showDailyJournal },
                                set: { val in store.updateUIPreferences { $0.showDailyJournal = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Important Events",
                            subtitle: "Key events and appointments for the day",
                            icon: "calendar.badge.exclamationmark",
                            isOn: Binding(
                                get: { prefs.showDailyEvents },
                                set: { val in store.updateUIPreferences { $0.showDailyEvents = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Weekly Maintenance Plan",
                            subtitle: "Weekly checklist shown on your configured day",
                            icon: "arrow.triangle.2.circlepath",
                            isOn: Binding(
                                get: { prefs.showDailyWeeklyMaintenance },
                                set: { val in store.updateUIPreferences { $0.showDailyWeeklyMaintenance = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Morning & Night Routines",
                            subtitle: "Auto-populated daily routine checklists",
                            icon: "sunrise",
                            isOn: Binding(
                                get: { prefs.showDailyRoutines },
                                set: { val in store.updateUIPreferences { $0.showDailyRoutines = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Habit Tracker",
                            subtitle: "7-day habit dots and streak counter",
                            icon: "sparkles",
                            isOn: Binding(
                                get: { prefs.showDailyHabits },
                                set: { val in store.updateUIPreferences { $0.showDailyHabits = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Carry-Over Task Prompt",
                            subtitle: "Offer to bring unfinished tasks forward from the previous day",
                            icon: "arrow.uturn.right",
                            isOn: Binding(
                                get: { prefs.showTodoCarryOver },
                                set: { val in store.updateUIPreferences { $0.showTodoCarryOver = val } }
                            )
                        )
                        Divider().opacity(0.4)
                        toggleRow(
                            title: "Journal Word Count",
                            subtitle: "Display live word count below the daily log",
                            icon: "textformat.123",
                            isOn: Binding(
                                get: { prefs.showJournalWordCount },
                                set: { val in store.updateUIPreferences { $0.showJournalWordCount = val } }
                            )
                        )
                        if prefs.showSidebarCalendar {
                            Divider().opacity(0.4)
                            calendarModeRow(
                                title: "Sidebar Calendar Default",
                                subtitle: "Initial layout shown in the sidebar",
                                mode: $sidebarCalendarMode
                            )
                        }
                    }
                }
            }

            // Reading List settings
            if prefs.isSectionVisible(.reading) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Reading List")
                        .font(Theme.font(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    PlannerCard(padding: 20) {
                        VStack(spacing: 0) {
                            toggleRow(
                                title: "Yearly Overview Cards",
                                subtitle: "Show Read, Added, Reading, and Want to Read cards",
                                icon: "rectangle.grid.2x2",
                                isOn: Binding(
                                    get: { prefs.showReadingOverview },
                                    set: { val in store.updateUIPreferences { $0.showReadingOverview = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            HStack(spacing: 14) {
                                Image(systemName: "target")
                                    .font(.system(size: 13))
                                    .foregroundStyle(prefs.readingAnnualGoal > 0 ? Theme.accent : Theme.tertiaryInk)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Annual Reading Goal")
                                        .font(Theme.font(size: 13.5, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(prefs.readingAnnualGoal > 0 ? "Tracks progress bar toward \(prefs.readingAnnualGoal) books per year" : "Set to 0 to hide the goal target")
                                        .font(Theme.font(size: 11.5))
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                                Spacer()
                                Stepper(
                                    value: Binding(
                                        get: { prefs.readingAnnualGoal },
                                        set: { val in store.updateUIPreferences { $0.readingAnnualGoal = val } }
                                    ),
                                    in: 0...200
                                ) {
                                    Text(prefs.readingAnnualGoal == 0 ? "Off" : "\(prefs.readingAnnualGoal) books")
                                        .font(Theme.font(size: 12.5, weight: .medium))
                                        .monospacedDigit()
                                }
                                .fixedSize()
                            }
                            .padding(.vertical, 11)
                            Divider().opacity(0.4)
                            HStack(spacing: 14) {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Default Sort Order")
                                        .font(Theme.font(size: 13.5, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text("How your reading list opens by default")
                                        .font(Theme.font(size: 11.5))
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                                Spacer()
                                Menu {
                                    ForEach([
                                        ("status", "Status"),
                                        ("quarterAscending", "Quarter (Q1–Q4)"),
                                        ("quarterDescending", "Quarter (Q4–Q1)"),
                                        ("monthAscending", "Month (Jan–Dec)"),
                                        ("monthDescending", "Month (Dec–Jan)")
                                    ], id: \.0) { pair in
                                        Button {
                                            store.updateUIPreferences { $0.readingDefaultSort = pair.0 }
                                        } label: {
                                            if prefs.readingDefaultSort == pair.0 {
                                                Label(pair.1, systemImage: "checkmark")
                                            } else {
                                                Text(pair.1)
                                            }
                                        }
                                    }
                                } label: {
                                    let currentLabel: String = {
                                        switch prefs.readingDefaultSort {
                                        case "quarterAscending": return "Quarter (Q1–Q4)"
                                        case "quarterDescending": return "Quarter (Q4–Q1)"
                                        case "monthAscending": return "Month (Jan–Dec)"
                                        case "monthDescending": return "Month (Dec–Jan)"
                                        default: return "Status"
                                        }
                                    }()
                                    HStack(spacing: 6) {
                                        Text(currentLabel)
                                            .font(Theme.font(size: 12, weight: .medium))
                                            .foregroundStyle(Theme.ink)
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 9, weight: .semibold))
                                            .foregroundStyle(Theme.tertiaryInk)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize()
                            }
                            .padding(.vertical, 11)
                        }
                    }
                }
            }

            // Study Planner panels
            if prefs.isSectionVisible(.study) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Study Planner")
                        .font(Theme.font(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    PlannerCard(padding: 20) {
                        VStack(spacing: 0) {
                            toggleRow(
                                title: "Subjects & Extra Courses",
                                subtitle: "Cover-photo gallery cards for your classes",
                                icon: "books.vertical",
                                isOn: Binding(
                                    get: { prefs.showStudySubjects },
                                    set: { val in store.updateUIPreferences { $0.showStudySubjects = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Timetable Details",
                                subtitle: "Class days, time slots, and period badges on subject cards",
                                icon: "clock",
                                isOn: Binding(
                                    get: { prefs.showStudyTimetable },
                                    set: { val in store.updateUIPreferences { $0.showStudyTimetable = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Semesters",
                                subtitle: "Semester timeframes and progress bars",
                                icon: "graduationcap",
                                isOn: Binding(
                                    get: { prefs.showStudySemesters },
                                    set: { val in store.updateUIPreferences { $0.showStudySemesters = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Study Calendar & Tasks",
                                subtitle: "Month/week calendar and daily study tasks",
                                icon: "calendar",
                                isOn: Binding(
                                    get: { prefs.showStudyCalendar },
                                    set: { val in store.updateUIPreferences { $0.showStudyCalendar = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Upcoming Exams & Projects",
                                subtitle: "Deadlines and countdown list",
                                icon: "doc.text.magnifyingglass",
                                isOn: Binding(
                                    get: { prefs.showStudyAssessments },
                                    set: { val in store.updateUIPreferences { $0.showStudyAssessments = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            calendarModeRow(
                                title: "Default Calendar View",
                                subtitle: "Initial layout for Study Planner calendar",
                                mode: $studyCalendarMode
                            )
                        }
                    }
                }
            }

            // Social Media settings
            if prefs.isSectionVisible(.social) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Social Media")
                        .font(Theme.font(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    PlannerCard(padding: 20) {
                        VStack(spacing: 0) {
                            calendarModeRow(
                                title: "Default Calendar View",
                                subtitle: "Initial layout for Content Calendar",
                                mode: $socialCalendarMode
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Summary Strip",
                                subtitle: "Show In Progress, Ready, and Due Next 7 Days counts",
                                icon: "rectangle.grid.2x2",
                                isOn: Binding(
                                    get: { prefs.showSocialSummary },
                                    set: { val in store.updateUIPreferences { $0.showSocialSummary = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Content Pipeline List",
                                subtitle: "Show the full checklist list below the calendar",
                                icon: "list.bullet.rectangle",
                                isOn: Binding(
                                    get: { prefs.showSocialPipeline },
                                    set: { val in store.updateUIPreferences { $0.showSocialPipeline = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Platforms")
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text("Customize the platforms available when planning content.")
                                    .font(Theme.font(size: 11.5))
                                    .foregroundStyle(Theme.secondaryInk)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        ForEach(prefs.socialPlatforms, id: \.self) { name in
                                            HStack(spacing: 6) {
                                                Image(systemName: SocialPlatformOption.systemImage(for: name))
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(Theme.accent)
                                                Text(name)
                                                    .font(Theme.font(size: 11.5, weight: .medium))
                                                    .foregroundStyle(Theme.ink)
                                                if prefs.socialPlatforms.count > 1 {
                                                    Button {
                                                        store.updateUIPreferences { $0.socialPlatforms.removeAll { $0 == name } }
                                                    } label: {
                                                        Image(systemName: "xmark")
                                                            .font(.system(size: 8.5, weight: .bold))
                                                            .foregroundStyle(Theme.tertiaryInk)
                                                    }
                                                    .buttonStyle(.plain)
                                                }
                                            }
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Capsule().fill(Theme.subtleFill))
                                        }
                                    }
                                }

                                HStack(spacing: 8) {
                                    TextField("Add platform (e.g. Threads, Twitch)", text: $newSocialPlatform)
                                        .textFieldStyle(.plain)
                                        .font(Theme.font(size: 12.5))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.subtleFill))
                                        .onSubmit(addSocialPlatform)
                                    Button("Add", action: addSocialPlatform)
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 12, weight: .medium))
                                        .foregroundStyle(Theme.accent)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft))
                                        .disabled(newSocialPlatform.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                }
                            }
                            .padding(.vertical, 12)
                        }
                    }
                }
            }

            // Finances panels
            if prefs.isSectionVisible(.finances) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Finances")
                        .font(Theme.font(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    PlannerCard(padding: 20) {
                        VStack(spacing: 0) {
                            toggleRow(
                                title: "Account Balances",
                                subtitle: "Live balances strip by payment method",
                                icon: "wallet.bifold",
                                isOn: Binding(
                                    get: { prefs.showFinanceBalances },
                                    set: { val in store.updateUIPreferences { $0.showFinanceBalances = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Spending & Income Charts",
                                subtitle: "Monthly trend line chart and breakdown pie chart",
                                icon: "chart.xyaxis.line",
                                isOn: Binding(
                                    get: { prefs.showFinanceCharts },
                                    set: { val in store.updateUIPreferences { $0.showFinanceCharts = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Subscriptions",
                                subtitle: "Recurring monthly bills and memberships",
                                icon: "arrow.triangle.2.circlepath",
                                isOn: Binding(
                                    get: { prefs.showFinanceSubscriptions },
                                    set: { val in store.updateUIPreferences { $0.showFinanceSubscriptions = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Systematic Investments Plan",
                                subtitle: "Recurring monthly investments",
                                icon: "chart.line.uptrend.xyaxis",
                                isOn: Binding(
                                    get: { prefs.showFinanceSIPs },
                                    set: { val in store.updateUIPreferences { $0.showFinanceSIPs = val } }
                                )
                            )
                            Divider().opacity(0.4)
                            toggleRow(
                                title: "Instalments",
                                subtitle: "Fixed-term monthly payment schedules",
                                icon: "calendar.badge.clock",
                                isOn: Binding(
                                    get: { prefs.showFinanceInstalments },
                                    set: { val in store.updateUIPreferences { $0.showFinanceInstalments = val } }
                                )
                            )
                        }
                    }
                }
            }
        }
    }

    private func segmentedChoiceButton(label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.surface : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func calendarModeRow(title: String, subtitle: String, mode: Binding<String>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar")
                .font(.system(size: 13))
                .foregroundStyle(Theme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.font(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.secondaryInk)
            }
            Spacer()
            HStack(spacing: 2) {
                segmentedChoiceButton(label: "Month", selected: mode.wrappedValue != "week") {
                    mode.wrappedValue = "month"
                }
                segmentedChoiceButton(label: "Week", selected: mode.wrappedValue == "week") {
                    mode.wrappedValue = "week"
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))
        }
        .padding(.vertical, 11)
    }

    private func addSocialPlatform() {
        let trimmed = newSocialPlatform.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.updateUIPreferences { prefs in
            if !prefs.socialPlatforms.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                prefs.socialPlatforms.append(trimmed)
            }
        }
        newSocialPlatform = ""
    }

    private func toggleRow(title: String, subtitle: String, icon: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(isOn.wrappedValue ? Theme.accent : Theme.tertiaryInk)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.font(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Text(subtitle)
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .tint(Theme.accent)
        }
        .padding(.vertical, 11)
    }

    private var routinesTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading(
                title: "Default Routines",
                subtitle: "Hover any step to rename, reorder, or remove it. Changes apply to new and current checklists."
            )

            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    RoutineTemplateCard(store: store, period: .morning)
                    RoutineTemplateCard(store: store, period: .night)
                }
                .fixedSize(horizontal: false, vertical: true)

                WeeklyMaintenanceTemplateCard(store: store)
            }
        }
    }

    private var backupsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading(
                title: "Storage & Backups",
                subtitle: "Copy your folder anytime to keep a safe backup, or move it to iCloud Drive or an external drive."
            )

            PlannerCard(padding: 24) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        Image(systemName: "folder")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.secondaryInk)
                        Text(store.storage.rootURL.path)
                            .font(Theme.font(size: 12.5))
                            .foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([store.storage.rootURL])
                        } label: {
                            Text("Show in Finder")
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))

                    HStack(spacing: 10) {
                        Button {
                            exportZipBackup()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "archivebox")
                                    .font(.system(size: 12, weight: .medium))
                                Text("Export Backup…")
                                    .font(Theme.font(size: 12.5, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                        }
                        .buttonStyle(.plain)

                        secondaryActionButton(title: "Change Folder…", icon: "folder.badge.gearshape") {
                            chooseFolder()
                        }

                        secondaryActionButton(title: "Refresh", icon: "arrow.clockwise") {
                            store.reloadFromDisk()
                        }

                        Spacer()

                        if store.storage.rootURL != LocalStorage.defaultRootURL {
                            Button("Reset Default") {
                                store.resetToDefaultFolder()
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                        }
                    }

                    if let backupError {
                        Text(backupError)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(.red)
                    }

                    Divider().opacity(0.45)

                    HStack(spacing: 0) {
                        statBlock(label: "Daily pages", value: "\(store.storageStats.dailyFileCount)")
                        statBlock(label: "Journal entries", value: "\(store.storageStats.journalFileCount)")
                        statBlock(label: "Photos", value: "\(store.storageStats.photoFileCount)")
                        statBlock(label: "Quarters", value: "\(store.storageStats.goalFileCount)")
                        statBlock(label: "Total size", value: store.storageStats.formattedSize)
                    }
                }
            }
        }
    }

    private var resetTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            sectionHeading(
                title: "Reset Daymark",
                subtitle: "Start fresh from the first-time setup screen."
            )

            PlannerCard(padding: 26) {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(Theme.color(for: .rose))
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("This will wipe out all Daymark data")
                                .font(Theme.font(size: 16, weight: .bold))
                                .foregroundStyle(Theme.ink)

                            Text("Resetting permanently deletes all daily pages, journals, photos, goals, habits, routines, finances, reading list, study planner, social media plans, notes, reminders, and your offline profile.")
                                .font(Theme.font(size: 13))
                                .foregroundStyle(Theme.secondaryInk)
                                .lineSpacing(4)

                            Text("Take a backup before proceeding — this action cannot be undone.")
                                .font(Theme.font(size: 12.5, weight: .medium))
                                .foregroundStyle(Theme.color(for: .rose))
                        }
                    }

                    if let backupError {
                        Text(backupError)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(.red)
                    }

                    Divider().opacity(0.45)

                    HStack(spacing: 12) {
                        Button {
                            exportZipBackup()
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "archivebox")
                                    .font(.system(size: 12, weight: .medium))
                                Text("Export Backup First…")
                                    .font(Theme.font(size: 12.5, weight: .medium))
                            }
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            showingResetConfirmation = true
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: "arrow.counterclockwise")
                                    .font(.system(size: 12, weight: .semibold))
                                Text("Reset & Restart Setup…")
                                    .font(Theme.font(size: 12.5, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.red.opacity(0.86)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.color(for: .rose).opacity(0.35), lineWidth: 1)
                    .allowsHitTesting(false)
            )
        }
    }

    private var aboutTab: some View {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.2027"
        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"

        return VStack(alignment: .leading, spacing: 18) {
            Text("About Daymark")
                .font(Theme.font(size: 22, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(Theme.ink)

            PlannerCard(padding: 28) {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 16) {
                        Image(nsImage: NSApp.applicationIconImage)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 56, height: 56)

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Daymark")
                                .font(Theme.font(size: 19, weight: .bold))
                                .tracking(-0.3)
                                .foregroundStyle(Theme.ink)
                            Text("Version \(shortVersion) (\(buildNumber))")
                                .font(Theme.font(size: 12))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }

                    Text("Daymark is a source-available, completely free to use self-improvement software to plan your life goals and tasks around. It helps to keep a tangible record of your progress alongside providing a one-stop solution for tracking your tasks, goals, finances, setting reminders, logs and more.")
                        .font(Theme.font(size: 13.5))
                        .foregroundStyle(Theme.secondaryInk)
                        .lineSpacing(6)

                    Divider().opacity(0.45)

                    VStack(alignment: .leading, spacing: 12) {
                        aboutLinkRow(
                            title: "Visit the website",
                            icon: "globe",
                            urlString: "https://adityakhullar.in/daymark/"
                        )
                        aboutLinkRow(
                            title: "Visit the GitHub Repository",
                            icon: "chevron.left.forwardslash.chevron.right",
                            urlString: "https://www.github.com/daymark"
                        )
                        aboutLinkRow(
                            title: "Donate",
                            icon: "heart",
                            urlString: "https://paypal.me/adityakkhullar"
                        )
                    }
                }
            }
        }
    }

    private func aboutLinkRow(title: String, icon: String, urlString: String?) -> some View {
        Button {
            if let urlString, let url = URL(string: urlString) {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 18)
                Text(title)
                    .font(Theme.font(size: 13.5, weight: .medium))
                    .underline()
                    .foregroundStyle(Theme.accent)
                Spacer()
                if urlString != nil {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Theme.tertiaryInk)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
    }

    private func sectionHeading(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(Theme.font(size: 19, weight: .bold))
                .tracking(-0.3)
                .foregroundStyle(Theme.ink)
            Text(subtitle)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.secondaryInk)
        }
    }

    private func appearanceButton(title: String, mode: String, icon: String) -> some View {
        let isSelected = appearanceMode == mode
        return Button {
            appearanceMode = mode
            Theme.applyAppearance(mode: mode)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(Theme.font(size: 12, weight: isSelected ? .medium : .regular))
            }
            .foregroundStyle(isSelected ? Theme.ink : Theme.secondaryInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .fill(isSelected ? Theme.surface : Color.clear)
                    .shadow(color: isSelected ? .black.opacity(0.08) : .clear, radius: 2, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .strokeBorder(isSelected ? Theme.hairline : Color.clear, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }

    private func secondaryActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11.5))
                Text(title)
                    .font(Theme.font(size: 12.5, weight: .regular))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func statBlock(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(Theme.font(size: 20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
            Text(label)
                .font(Theme.font(size: 11.5))
                .foregroundStyle(Theme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func shortcutRow(keys: [String], desc: String) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 5) {
                ForEach(keys, id: \.self) { key in
                    Text(key)
                        .font(Theme.font(size: 11, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                }
            }
            .frame(width: 170, alignment: .leading)

            Text(desc)
                .font(Theme.font(size: 13))
                .foregroundStyle(Theme.secondaryInk)

            Spacer()
        }
        .padding(.vertical, 10)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Select Folder"
        panel.message = "Choose where Daymark should store your planner data."
        if panel.runModal() == .OK, let url = panel.url {
            store.changeStorageFolder(to: url)
        }
    }

    private func exportZipBackup() {
        backupError = nil
        let panel = NSSavePanel()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        panel.nameFieldStringValue = "Daymark-Backup-\(formatter.string(from: Date())).zip"
        panel.allowedContentTypes = [.zip]
        panel.canCreateDirectories = true
        panel.prompt = "Export Backup"

        guard panel.runModal() == .OK, let destination = panel.url else { return }
        do {
            store.flushPendingJournalSave()
            try store.storage.exportZipBackup(to: destination)
            store.showToast("Backup saved")
        } catch {
            backupError = error.localizedDescription
        }
    }
}

private struct ResetConfirmationSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onExportBackup: () -> Void
    let onConfirmReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.color(for: .rose))
                Text("Wipe all Daymark data?")
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }

            Text("This will permanently erase every task, event, journal entry, photo, goal, habit, finance record, book, study plan, social media plan, note, reminder, and your offline profile, then restart Daymark from the first-time setup.")
                .font(Theme.font(size: 13))
                .foregroundStyle(Theme.secondaryInk)
                .lineSpacing(4)

            Text("Make sure you have saved a backup first. This cannot be undone.")
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.color(for: .rose))

            Divider().opacity(0.45)

            HStack(spacing: 10) {
                Button("Export Backup…") {
                    onExportBackup()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(Theme.accent)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.secondaryInk)

                Button("Wipe Data & Reset") {
                    dismiss()
                    onConfirmReset()
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12.5, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.red.opacity(0.88)))
            }
        }
        .padding(24)
        .frame(width: 450)
        .background(Theme.surface)
    }
}

private struct ProfileSettingsCard: View {
    @Bindable var store: PlannerStore
    @State private var nameDraft = ""
    @State private var isEditing = false

    private let allCountries = UserProfile.allCountries()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Profile")
                    .font(Theme.font(size: 19, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(Theme.ink)
                Text("This profile is completely offline. To prevent loss of data, create a backup from the settings later.")
                    .font(Theme.font(size: 12.5))
                    .foregroundStyle(Theme.secondaryInk)
            }

            PlannerCard(padding: 22) {
                HStack(spacing: 18) {
                    Button(action: pickAvatar) {
                        ZStack {
                            if let url = store.profileAvatarURL, let img = NSImage(contentsOf: url) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 56, height: 56)
                                    .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(Theme.accentSoft)
                                    .frame(width: 56, height: 56)
                                    .overlay(
                                        Text(store.profile.initials)
                                            .font(Theme.font(size: 18, weight: .bold))
                                            .foregroundStyle(Theme.accent)
                                    )
                            }
                            Circle()
                                .strokeBorder(Theme.hairline, lineWidth: 1)
                                .frame(width: 56, height: 56)
                        }
                    }
                    .buttonStyle(.plain)
                    .help("Change profile photo")

                    VStack(alignment: .leading, spacing: 5) {
                        if isEditing {
                            HStack(spacing: 8) {
                                TextField("Your name", text: $nameDraft)
                                    .textFieldStyle(.plain)
                                    .font(Theme.font(size: 14, weight: .medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(Theme.subtleFill))
                                    .frame(width: 220)
                                    .onSubmit(saveName)

                                Button("Save", action: saveName)
                                    .buttonStyle(.plain)
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.accent)

                                Button("Cancel") { isEditing = false }
                                    .buttonStyle(.plain)
                                    .font(Theme.font(size: 12))
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                        } else {
                            HStack(spacing: 8) {
                                Text(store.profile.name.isEmpty ? "Offline Profile" : store.profile.name)
                                    .font(Theme.font(size: 16, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Button {
                                    nameDraft = store.profile.name
                                    isEditing = true
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                                .buttonStyle(.plain)
                                .help("Edit name")
                            }
                        }

                        HStack(spacing: 12) {
                            Menu {
                                ForEach(allCountries, id: \.code) { country in
                                    Button {
                                        store.updateProfile(
                                            name: store.profile.name.isEmpty ? "Offline Profile" : store.profile.name,
                                            countryCode: country.code,
                                            countryName: country.name
                                        )
                                    } label: {
                                        if country.code == store.profile.countryCode {
                                            Label(country.name, systemImage: "checkmark")
                                        } else {
                                            Text(country.name)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(store.profile.countryName)
                                        .font(Theme.font(size: 12))
                                        .foregroundStyle(Theme.secondaryInk)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 9))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()

                            Button(store.profileAvatarURL == nil ? "Add Photo" : "Change Photo", action: pickAvatar)
                                .buttonStyle(.plain)
                                .font(Theme.font(size: 11.5, weight: .medium))
                                .foregroundStyle(Theme.accent)

                            if store.profileAvatarURL != nil {
                                Button("Remove Photo") { store.removeProfileAvatar() }
                                    .buttonStyle(.plain)
                                    .font(Theme.font(size: 11.5))
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                        }
                    }

                    Spacer()
                }
            }
        }
    }

    private func saveName() {
        let trimmed = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            store.updateProfile(
                name: trimmed,
                countryCode: store.profile.countryCode,
                countryName: store.profile.countryName
            )
        }
        isEditing = false
    }

    private func pickAvatar() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        panel.prompt = "Select Photo"
        if panel.runModal() == .OK, let url = panel.url {
            store.updateProfileAvatar(from: url)
        }
    }
}
