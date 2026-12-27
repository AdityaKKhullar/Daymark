import Foundation

// MARK: - App Configuration (config.json)

public enum RoutinePeriod: String, Codable, CaseIterable, Identifiable, Sendable {
    case morning
    case night

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .morning: return "Morning Routine"
        case .night: return "Night Routine"
        }
    }

    public var shortTitle: String {
        switch self {
        case .morning: return "Morning"
        case .night: return "Night"
        }
    }

    public var systemImage: String {
        switch self {
        case .morning: return "sunrise"
        case .night: return "moon.stars"
        }
    }
}

public struct RoutineTemplateItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var period: RoutinePeriod
    public var isActive: Bool

    public init(id: UUID = UUID(), title: String, period: RoutinePeriod, isActive: Bool = true) {
        self.id = id
        self.title = title
        self.period = period
        self.isActive = isActive
    }
}

public struct WeeklyMaintenanceItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var isActive: Bool

    public init(id: UUID = UUID(), title: String, isActive: Bool = true) {
        self.id = id
        self.title = title
        self.isActive = isActive
    }
}

public enum WeekdayOption: Int, CaseIterable, Identifiable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .sunday: return "Sunday"
        case .monday: return "Monday"
        case .tuesday: return "Tuesday"
        case .wednesday: return "Wednesday"
        case .thursday: return "Thursday"
        case .friday: return "Friday"
        case .saturday: return "Saturday"
        }
    }
}

public enum HabitSchedule: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily
    case weekdays

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        }
    }

    public func isScheduled(on dateKey: DateKey) -> Bool {
        switch self {
        case .daily: return true
        case .weekdays: return !dateKey.isWeekend()
        }
    }
}

public enum AccentTag: String, Codable, CaseIterable, Identifiable, Sendable {
    case sage
    case slate
    case amber
    case rose
    case plum
    case graphite

    public var id: String { rawValue }

    public var label: String {
        rawValue.capitalized
    }
}

public struct HabitDefinition: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var color: AccentTag
    public var schedule: HabitSchedule
    public var isArchived: Bool
    public var createdOn: DateKey

    public init(
        id: UUID = UUID(),
        name: String,
        color: AccentTag = .sage,
        schedule: HabitSchedule = .daily,
        isArchived: Bool = false,
        createdOn: DateKey = .today()
    ) {
        self.id = id
        self.name = name
        self.color = color
        self.schedule = schedule
        self.isArchived = isArchived
        self.createdOn = createdOn
    }
}

public struct UIPreferences: Codable, Sendable, Equatable {
    // Sidebar
    public var showSidebarCalendar: Bool
    public var hiddenSections: [String] // SidebarSection rawValues; "daily" is always kept visible

    // Today (Daily Page)
    public var showDailyTodos: Bool
    public var showDailyJournal: Bool
    public var showDailyEvents: Bool
    public var showDailyWeeklyMaintenance: Bool
    public var showDailyRoutines: Bool
    public var showDailyHabits: Bool

    // Finances
    public var showFinanceBalances: Bool
    public var showFinanceCharts: Bool
    public var showFinanceSubscriptions: Bool
    public var showFinanceSIPs: Bool
    public var showFinanceInstalments: Bool

    // Study Planner
    public var showStudySubjects: Bool
    public var showStudySemesters: Bool
    public var showStudyCalendar: Bool
    public var showStudyTimetable: Bool
    public var showStudyAssessments: Bool

    // Reading List
    public var showReadingOverview: Bool
    public var readingAnnualGoal: Int // 0 = no goal
    public var readingDefaultSort: String // "status", "quarterAscending", "quarterDescending", "monthAscending", "monthDescending"

    // Social Media
    public var showSocialSummary: Bool
    public var showSocialPipeline: Bool
    public var socialPlatforms: [String]

    // Today & Global Behavior
    public var showJournalWordCount: Bool
    public var showTodoCarryOver: Bool
    public var use24HourTime: Bool
    public var menuBarTaskLimit: Int
    public var menuBarEventLimit: Int
    public var reminderSoundEnabled: Bool

    public static let defaultSocialPlatforms: [String] = [
        "YouTube", "Instagram", "TikTok", "X", "LinkedIn", "Newsletter", "Podcast", "Blog"
    ]

    public init(
        showSidebarCalendar: Bool = true,
        hiddenSections: [String] = [],
        showDailyTodos: Bool = true,
        showDailyJournal: Bool = true,
        showDailyEvents: Bool = true,
        showDailyWeeklyMaintenance: Bool = true,
        showDailyRoutines: Bool = true,
        showDailyHabits: Bool = true,
        showFinanceBalances: Bool = true,
        showFinanceCharts: Bool = true,
        showFinanceSubscriptions: Bool = true,
        showFinanceSIPs: Bool = true,
        showFinanceInstalments: Bool = true,
        showStudySubjects: Bool = true,
        showStudySemesters: Bool = true,
        showStudyCalendar: Bool = true,
        showStudyTimetable: Bool = true,
        showStudyAssessments: Bool = true,
        showReadingOverview: Bool = true,
        readingAnnualGoal: Int = 0,
        readingDefaultSort: String = "status",
        showSocialSummary: Bool = true,
        showSocialPipeline: Bool = true,
        socialPlatforms: [String] = UIPreferences.defaultSocialPlatforms,
        showJournalWordCount: Bool = true,
        showTodoCarryOver: Bool = true,
        use24HourTime: Bool = true,
        menuBarTaskLimit: Int = 3,
        menuBarEventLimit: Int = 3,
        reminderSoundEnabled: Bool = true
    ) {
        self.showSidebarCalendar = showSidebarCalendar
        self.hiddenSections = hiddenSections
        self.showDailyTodos = showDailyTodos
        self.showDailyJournal = showDailyJournal
        self.showDailyEvents = showDailyEvents
        self.showDailyWeeklyMaintenance = showDailyWeeklyMaintenance
        self.showDailyRoutines = showDailyRoutines
        self.showDailyHabits = showDailyHabits
        self.showFinanceBalances = showFinanceBalances
        self.showFinanceCharts = showFinanceCharts
        self.showFinanceSubscriptions = showFinanceSubscriptions
        self.showFinanceSIPs = showFinanceSIPs
        self.showFinanceInstalments = showFinanceInstalments
        self.showStudySubjects = showStudySubjects
        self.showStudySemesters = showStudySemesters
        self.showStudyCalendar = showStudyCalendar
        self.showStudyTimetable = showStudyTimetable
        self.showStudyAssessments = showStudyAssessments
        self.showReadingOverview = showReadingOverview
        self.readingAnnualGoal = max(0, readingAnnualGoal)
        self.readingDefaultSort = readingDefaultSort
        self.showSocialSummary = showSocialSummary
        self.showSocialPipeline = showSocialPipeline
        self.socialPlatforms = socialPlatforms.isEmpty ? Self.defaultSocialPlatforms : socialPlatforms
        self.showJournalWordCount = showJournalWordCount
        self.showTodoCarryOver = showTodoCarryOver
        self.use24HourTime = use24HourTime
        self.menuBarTaskLimit = min(max(menuBarTaskLimit, 1), 8)
        self.menuBarEventLimit = min(max(menuBarEventLimit, 1), 8)
        self.reminderSoundEnabled = reminderSoundEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.showSidebarCalendar = try c.decodeIfPresent(Bool.self, forKey: .showSidebarCalendar) ?? true
        self.hiddenSections = try c.decodeIfPresent([String].self, forKey: .hiddenSections) ?? []
        self.showDailyTodos = try c.decodeIfPresent(Bool.self, forKey: .showDailyTodos) ?? true
        self.showDailyJournal = try c.decodeIfPresent(Bool.self, forKey: .showDailyJournal) ?? true
        self.showDailyEvents = try c.decodeIfPresent(Bool.self, forKey: .showDailyEvents) ?? true
        self.showDailyWeeklyMaintenance = try c.decodeIfPresent(Bool.self, forKey: .showDailyWeeklyMaintenance) ?? true
        self.showDailyRoutines = try c.decodeIfPresent(Bool.self, forKey: .showDailyRoutines) ?? true
        self.showDailyHabits = try c.decodeIfPresent(Bool.self, forKey: .showDailyHabits) ?? true
        self.showFinanceBalances = try c.decodeIfPresent(Bool.self, forKey: .showFinanceBalances) ?? true
        self.showFinanceCharts = try c.decodeIfPresent(Bool.self, forKey: .showFinanceCharts) ?? true
        self.showFinanceSubscriptions = try c.decodeIfPresent(Bool.self, forKey: .showFinanceSubscriptions) ?? true
        self.showFinanceSIPs = try c.decodeIfPresent(Bool.self, forKey: .showFinanceSIPs) ?? true
        self.showFinanceInstalments = try c.decodeIfPresent(Bool.self, forKey: .showFinanceInstalments) ?? true
        self.showStudySubjects = try c.decodeIfPresent(Bool.self, forKey: .showStudySubjects) ?? true
        self.showStudySemesters = try c.decodeIfPresent(Bool.self, forKey: .showStudySemesters) ?? true
        self.showStudyCalendar = try c.decodeIfPresent(Bool.self, forKey: .showStudyCalendar) ?? true
        self.showStudyTimetable = try c.decodeIfPresent(Bool.self, forKey: .showStudyTimetable) ?? true
        self.showStudyAssessments = try c.decodeIfPresent(Bool.self, forKey: .showStudyAssessments) ?? true
        self.showReadingOverview = try c.decodeIfPresent(Bool.self, forKey: .showReadingOverview) ?? true
        self.readingAnnualGoal = max(0, try c.decodeIfPresent(Int.self, forKey: .readingAnnualGoal) ?? 0)
        self.readingDefaultSort = try c.decodeIfPresent(String.self, forKey: .readingDefaultSort) ?? "status"
        self.showSocialSummary = try c.decodeIfPresent(Bool.self, forKey: .showSocialSummary) ?? true
        self.showSocialPipeline = try c.decodeIfPresent(Bool.self, forKey: .showSocialPipeline) ?? true
        let decodedPlatforms = try c.decodeIfPresent([String].self, forKey: .socialPlatforms) ?? Self.defaultSocialPlatforms
        self.socialPlatforms = decodedPlatforms.isEmpty ? Self.defaultSocialPlatforms : decodedPlatforms
        self.showJournalWordCount = try c.decodeIfPresent(Bool.self, forKey: .showJournalWordCount) ?? true
        self.showTodoCarryOver = try c.decodeIfPresent(Bool.self, forKey: .showTodoCarryOver) ?? true
        self.use24HourTime = try c.decodeIfPresent(Bool.self, forKey: .use24HourTime) ?? true
        self.menuBarTaskLimit = min(max(try c.decodeIfPresent(Int.self, forKey: .menuBarTaskLimit) ?? 3, 1), 8)
        self.menuBarEventLimit = min(max(try c.decodeIfPresent(Int.self, forKey: .menuBarEventLimit) ?? 3, 1), 8)
        self.reminderSoundEnabled = try c.decodeIfPresent(Bool.self, forKey: .reminderSoundEnabled) ?? true
    }

    public func isSectionVisible(_ section: SidebarSection) -> Bool {
        if section == .daily { return true }
        return !hiddenSections.contains(section.rawValue)
    }

    public mutating func setSectionVisible(_ section: SidebarSection, _ visible: Bool) {
        guard section != .daily else { return }
        if visible {
            hiddenSections.removeAll { $0 == section.rawValue }
        } else if !hiddenSections.contains(section.rawValue) {
            hiddenSections.append(section.rawValue)
        }
    }

    public static let allVisible = UIPreferences()
}

public struct PlannerConfig: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var routineItems: [RoutineTemplateItem]
    public var habits: [HabitDefinition]
    public var weeklyMaintenanceDay: Int // Calendar weekday (1 = Sunday ... 7 = Saturday)
    public var weeklyMaintenanceItems: [WeeklyMaintenanceItem]
    public var uiPreferences: UIPreferences

    public init(
        schemaVersion: Int = 1,
        routineItems: [RoutineTemplateItem],
        habits: [HabitDefinition],
        weeklyMaintenanceDay: Int = WeekdayOption.sunday.rawValue,
        weeklyMaintenanceItems: [WeeklyMaintenanceItem] = PlannerConfig.defaultWeeklyMaintenanceItems(),
        uiPreferences: UIPreferences = .allVisible
    ) {
        self.schemaVersion = schemaVersion
        self.routineItems = routineItems
        self.habits = habits
        self.weeklyMaintenanceDay = weeklyMaintenanceDay
        self.weeklyMaintenanceItems = weeklyMaintenanceItems
        self.uiPreferences = uiPreferences
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.routineItems = try container.decode([RoutineTemplateItem].self, forKey: .routineItems)
        self.habits = try container.decode([HabitDefinition].self, forKey: .habits)
        self.weeklyMaintenanceDay = try container.decodeIfPresent(Int.self, forKey: .weeklyMaintenanceDay) ?? WeekdayOption.sunday.rawValue
        self.weeklyMaintenanceItems = try container.decodeIfPresent([WeeklyMaintenanceItem].self, forKey: .weeklyMaintenanceItems) ?? PlannerConfig.defaultWeeklyMaintenanceItems()
        self.uiPreferences = try container.decodeIfPresent(UIPreferences.self, forKey: .uiPreferences) ?? .allVisible
    }

    public static func defaultWeeklyMaintenanceItems() -> [WeeklyMaintenanceItem] {
        [
            WeeklyMaintenanceItem(title: "Review last week's wins & open tasks"),
            WeeklyMaintenanceItem(title: "Check progress on quarterly goals"),
            WeeklyMaintenanceItem(title: "Plan priorities for the week ahead"),
            WeeklyMaintenanceItem(title: "Tidy workspace & clear inbox")
        ]
    }

    public static func defaultConfig(today: DateKey = .today()) -> PlannerConfig {
        PlannerConfig(
            schemaVersion: 1,
            routineItems: [
                RoutineTemplateItem(title: "Hydrate & stretch", period: .morning),
                RoutineTemplateItem(title: "Natural light for 10 min", period: .morning),
                RoutineTemplateItem(title: "Review top priorities", period: .morning),
                RoutineTemplateItem(title: "Clear desk & close loops", period: .night),
                RoutineTemplateItem(title: "Write a short daily log", period: .night),
                RoutineTemplateItem(title: "Read before sleep", period: .night)
            ],
            habits: [
                HabitDefinition(name: "Deep Work (90m)", color: .sage, schedule: .weekdays, createdOn: today),
                HabitDefinition(name: "Exercise / Walk", color: .amber, schedule: .daily, createdOn: today),
                HabitDefinition(name: "Read 20 pages", color: .slate, schedule: .daily, createdOn: today)
            ],
            weeklyMaintenanceDay: WeekdayOption.sunday.rawValue,
            weeklyMaintenanceItems: defaultWeeklyMaintenanceItems()
        )
    }
}

// MARK: - Quarterly Goals (goals/YYYY-Q#.json)

public enum GoalStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case active
    case completed
    case deferred

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .active: return "Active"
        case .completed: return "Completed"
        case .deferred: return "Deferred"
        }
    }
}

public struct GoalMilestone: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

public struct QuarterlyGoal: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var category: String
    public var notes: String
    public var status: GoalStatus
    public var color: AccentTag
    public var manualProgress: Double // 0...1 used when there are no milestones
    public var milestones: [GoalMilestone]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        category: String = "",
        notes: String = "",
        status: GoalStatus = .active,
        color: AccentTag = .sage,
        manualProgress: Double = 0,
        milestones: [GoalMilestone] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.notes = notes
        self.status = status
        self.color = color
        self.manualProgress = manualProgress
        self.milestones = milestones
        self.createdAt = createdAt
    }

    public var progress: Double {
        if status == .completed { return 1.0 }
        if !milestones.isEmpty {
            let done = milestones.filter(\.isCompleted).count
            return Double(done) / Double(milestones.count)
        }
        return min(max(manualProgress, 0), 1)
    }

    public var progressPercent: Int {
        Int((progress * 100).rounded())
    }
}

public struct QuarterDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var quarter: QuarterKey
    public var focusTheme: String
    public var goals: [QuarterlyGoal]

    public init(
        schemaVersion: Int = 1,
        quarter: QuarterKey,
        focusTheme: String = "",
        goals: [QuarterlyGoal] = []
    ) {
        self.schemaVersion = schemaVersion
        self.quarter = quarter
        self.focusTheme = focusTheme
        self.goals = goals
    }
}

// MARK: - Daily Record (daily/YYYY-MM-DD.json)

public struct TodoItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var isFocus: Bool
    public var linkedGoalId: UUID?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        isFocus: Bool = false,
        linkedGoalId: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.isFocus = isFocus
        self.linkedGoalId = linkedGoalId
        self.createdAt = createdAt
    }
}

public struct ImportantEvent: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    /// Optional 24-hour time string like `"09:30"`, or empty for all-day.
    public var time: String
    public var notes: String

    public init(id: UUID = UUID(), title: String, time: String = "", notes: String = "") {
        self.id = id
        self.title = title
        self.time = time
        self.notes = notes
    }

    public var sortKey: String {
        time.trimmingCharacters(in: .whitespaces).isEmpty ? "00:00-allday" : "1-\(time)"
    }
}

public struct RoutineCheckItem: Identifiable, Codable, Hashable, Sendable {
    /// Matches `RoutineTemplateItem.id` when auto-populated from templates.
    public var id: UUID
    public var title: String
    public var period: RoutinePeriod
    public var isCompleted: Bool

    public init(id: UUID, title: String, period: RoutinePeriod, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.period = period
        self.isCompleted = isCompleted
    }
}

public struct WeeklyCheckItem: Identifiable, Codable, Hashable, Sendable {
    /// Matches `WeeklyMaintenanceItem.id` when auto-populated from templates.
    public var id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID, title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

public struct JournalPhoto: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var filename: String
    public var caption: String
    public var addedAt: Date

    public init(id: UUID = UUID(), filename: String, caption: String = "", addedAt: Date = Date()) {
        self.id = id
        self.filename = filename
        self.caption = caption
        self.addedAt = addedAt
    }
}

public struct DailyRecord: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var date: DateKey
    public var todos: [TodoItem]
    public var events: [ImportantEvent]
    public var routineChecks: [RoutineCheckItem]
    public var weeklyMaintenanceChecks: [WeeklyCheckItem]
    public var completedHabitIds: [UUID]
    public var journalPhotos: [JournalPhoto]

    public init(
        schemaVersion: Int = 1,
        date: DateKey,
        todos: [TodoItem] = [],
        events: [ImportantEvent] = [],
        routineChecks: [RoutineCheckItem] = [],
        weeklyMaintenanceChecks: [WeeklyCheckItem] = [],
        completedHabitIds: [UUID] = [],
        journalPhotos: [JournalPhoto] = []
    ) {
        self.schemaVersion = schemaVersion
        self.date = date
        self.todos = todos
        self.events = events
        self.routineChecks = routineChecks
        self.weeklyMaintenanceChecks = weeklyMaintenanceChecks
        self.completedHabitIds = completedHabitIds
        self.journalPhotos = journalPhotos
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.date = try container.decode(DateKey.self, forKey: .date)
        self.todos = try container.decodeIfPresent([TodoItem].self, forKey: .todos) ?? []
        self.events = try container.decodeIfPresent([ImportantEvent].self, forKey: .events) ?? []
        self.routineChecks = try container.decodeIfPresent([RoutineCheckItem].self, forKey: .routineChecks) ?? []
        self.weeklyMaintenanceChecks = try container.decodeIfPresent([WeeklyCheckItem].self, forKey: .weeklyMaintenanceChecks) ?? []
        self.completedHabitIds = try container.decodeIfPresent([UUID].self, forKey: .completedHabitIds) ?? []
        self.journalPhotos = try container.decodeIfPresent([JournalPhoto].self, forKey: .journalPhotos) ?? []
    }

    /// Ensures the day contains every active routine template item for its period,
    /// preserving existing completion states and previously completed historical items.
    public mutating func syncRoutineTemplates(with templates: [RoutineTemplateItem]) -> Bool {
        var changed = false
        let existingById = Dictionary(uniqueKeysWithValues: routineChecks.map { ($0.id, $0) })
        let activeTemplateIds = Set(templates.filter(\.isActive).map(\.id))

        var updated: [RoutineCheckItem] = []

        for template in templates where template.isActive {
            if let existing = existingById[template.id] {
                var item = existing
                if item.title != template.title || item.period != template.period {
                    item.title = template.title
                    item.period = template.period
                    changed = true
                }
                updated.append(item)
            } else {
                updated.append(RoutineCheckItem(id: template.id, title: template.title, period: template.period, isCompleted: false))
                changed = true
            }
        }

        // Preserve completed items from archived/deleted templates for accurate history.
        for existing in routineChecks where !activeTemplateIds.contains(existing.id) {
            if existing.isCompleted {
                updated.append(existing)
            } else {
                changed = true
            }
        }

        if updated != routineChecks {
            routineChecks = updated
            changed = true
        }
        return changed
    }

    /// Syncs weekly maintenance checklist items on the designated weekly day
    /// (preserving completed history if templates are later changed or removed).
    public mutating func syncWeeklyMaintenanceTemplates(with templates: [WeeklyMaintenanceItem], isScheduledDay: Bool) -> Bool {
        let existingById = Dictionary(uniqueKeysWithValues: weeklyMaintenanceChecks.map { ($0.id, $0) })
        let activeTemplateIds = Set(templates.filter(\.isActive).map(\.id))

        var updated: [WeeklyCheckItem] = []

        if isScheduledDay {
            for template in templates where template.isActive {
                if var existing = existingById[template.id] {
                    if existing.title != template.title {
                        existing.title = template.title
                    }
                    updated.append(existing)
                } else {
                    updated.append(WeeklyCheckItem(id: template.id, title: template.title, isCompleted: false))
                }
            }
        }

        // Keep completed historical items regardless of template or day changes.
        for existing in weeklyMaintenanceChecks {
            if isScheduledDay && activeTemplateIds.contains(existing.id) {
                continue
            }
            if existing.isCompleted {
                updated.append(existing)
            }
        }

        if updated != weeklyMaintenanceChecks {
            weeklyMaintenanceChecks = updated
            return true
        }
        return false
    }
}

public struct UserProfile: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var name: String
    public var countryCode: String
    public var countryName: String
    public var avatarFilename: String?
    public var hasAcceptedEULA: Bool
    public var eulaAcceptedAt: Date?
    public var hasCompletedSetup: Bool

    public init(
        schemaVersion: Int = 1,
        name: String = "",
        countryCode: String = "IN",
        countryName: String = "India",
        avatarFilename: String? = nil,
        hasAcceptedEULA: Bool = false,
        eulaAcceptedAt: Date? = nil,
        hasCompletedSetup: Bool = false
    ) {
        self.schemaVersion = schemaVersion
        self.name = name
        self.countryCode = countryCode
        self.countryName = countryName
        self.avatarFilename = avatarFilename
        self.hasAcceptedEULA = hasAcceptedEULA
        self.eulaAcceptedAt = eulaAcceptedAt
        self.hasCompletedSetup = hasCompletedSetup
    }

    public var initials: String {
        let parts = name.split { $0.isWhitespace }.prefix(2)
        let letters = parts.compactMap { $0.first.map { String($0).uppercased() } }.joined()
        return letters.isEmpty ? "D" : letters
    }

    public static func allCountries() -> [(code: String, name: String)] {
        let locale = Locale(identifier: "en_US")
        let codes = Locale.Region.isoRegions
            .map(\.identifier)
            .filter { $0.count == 2 }
        var seen = Set<String>()
        var list: [(code: String, name: String)] = []
        for code in codes {
            guard !seen.contains(code),
                  let name = locale.localizedString(forRegionCode: code),
                  !name.isEmpty else { continue }
            seen.insert(code)
            list.append((code: code, name: name))
        }
        return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

public enum SidebarSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case daily
    case goals
    case habits
    case finances
    case reading
    case study
    case social
    case notes
    case reminders

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .daily: return "Today"
        case .goals: return "Quarterly Goals"
        case .habits: return "Habits & Routines"
        case .finances: return "Finances"
        case .reading: return "Reading List"
        case .study: return "Study Planner"
        case .social: return "Social Media"
        case .notes: return "Notes"
        case .reminders: return "Reminders"
        }
    }

    public var systemImage: String {
        switch self {
        case .daily: return "doc.text"
        case .goals: return "target"
        case .habits: return "checklist"
        case .finances: return "indianrupeesign.circle"
        case .reading: return "book"
        case .study: return "graduationcap"
        case .social: return "megaphone"
        case .notes: return "note.text"
        case .reminders: return "bell"
        }
    }
}
