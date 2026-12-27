import Foundation
import Observation

@MainActor
@Observable
public final class PlannerStore {
    private static let storagePathDefaultsKey = "Daymark.storageFolderPath"

    public var selectedSection: SidebarSection = .daily
    public var selectedDate: DateKey = .today()
    public var selectedQuarter: QuarterKey = QuarterKey()
    public var selectedMonth: MonthKey = .current()

    public private(set) var storage: LocalStorage
    public var config: PlannerConfig
    public var dailyRecords: [DateKey: DailyRecord] = [:]
    public var quarters: [QuarterKey: QuarterDocument] = [:]
    public var financeMonths: [MonthKey: MonthFinanceDocument] = [:]
    public var financeSettings: FinanceSettings = .defaultSettings()
    public var subscriptions: [SubscriptionItem] = []
    public var sips: [SIPItem] = []
    public var instalments: [InstalmentItem] = []
    public var books: [BookItem] = []
    public var bookNotesCache: [UUID: String] = [:]
    public var studyPlanner: StudyPlannerDocument = StudyPlannerDocument()
    public var socialPlanner: SocialPlannerDocument = SocialPlannerDocument()
    public var notes: [StandaloneNote] = []
    public var noteBodyCache: [UUID: String] = [:]
    public var reminders: [CustomReminder] = []
    public var profile: UserProfile = UserProfile()
    public var journalCache: [DateKey: String] = [:]

    public var needsOnboarding: Bool {
        !profile.hasCompletedSetup
    }
    public var journalDates: Set<DateKey> = []

    public var lastSavedAt: Date?
    public var lastErrorMessage: String?
    public var statusToast: String?
    public var storageStats: StorageStats = StorageStats()

    private var journalSaveTask: Task<Void, Never>?
    private var bookNotesSaveTask: Task<Void, Never>?
    private var noteSaveTask: Task<Void, Never>?
    private var toastClearTask: Task<Void, Never>?

    public init(customRootURL: URL? = nil) {
        let resolvedURL: URL
        if let customRootURL {
            resolvedURL = customRootURL
        } else if let savedPath = UserDefaults.standard.string(forKey: Self.storagePathDefaultsKey),
                  !savedPath.isEmpty {
            resolvedURL = URL(fileURLWithPath: savedPath, isDirectory: true)
        } else {
            resolvedURL = LocalStorage.defaultRootURL
        }

        self.storage = LocalStorage(rootURL: resolvedURL)
        self.config = PlannerConfig.defaultConfig()
        loadEverything(seedIfEmpty: true)
    }

    // MARK: - Loading & Folder Switching

    public func loadEverything(seedIfEmpty: Bool = false) {
        do {
            try storage.ensureDirectories()
            storage.writeReadmeIfMissing()

            if let loadedConfig = try storage.loadConfig() {
                config = loadedConfig
            } else {
                config = PlannerConfig.defaultConfig(today: .today())
                try storage.saveConfig(config)
            }

            dailyRecords = storage.loadAllDailies()
            journalDates = storage.listJournalDates()
            journalCache = [:]
            quarters = [:]

            for qKey in storage.listStoredQuarters() {
                if let doc = try storage.loadQuarter(qKey) {
                    quarters[qKey] = doc
                }
            }

            let currentQ = QuarterKey()
            if quarters[currentQ] == nil {
                if seedIfEmpty && quarters.isEmpty && dailyRecords.isEmpty {
                    let starterQuarter = QuarterDocument(
                        quarter: currentQ,
                        focusTheme: "Clarity & steady progress",
                        goals: [
                            QuarterlyGoal(
                                title: "Define this quarter's 2–3 core priorities",
                                category: "Focus",
                                notes: "Edit or replace this starter goal with your own outcomes.",
                                status: .active,
                                color: .sage,
                                milestones: [
                                    GoalMilestone(title: "Write down desired outcome"),
                                    GoalMilestone(title: "Break into concrete milestones")
                                ]
                            )
                        ]
                    )
                    quarters[currentQ] = starterQuarter
                    try storage.saveQuarter(starterQuarter)
                } else {
                    quarters[currentQ] = QuarterDocument(quarter: currentQ)
                }
            }

            // Ensure selected date record is loaded & routines synced.
            financeSettings = (try? storage.loadFinanceSettings()) ?? .defaultSettings()
            subscriptions = (try? storage.loadSubscriptions()) ?? []
            sips = (try? storage.loadSIPs()) ?? []
            instalments = (try? storage.loadInstalments()) ?? []
            books = (try? storage.loadReadingList()) ?? []
            bookNotesCache = [:]
            studyPlanner = (try? storage.loadStudyPlanner()) ?? StudyPlannerDocument()
            socialPlanner = (try? storage.loadSocialPlanner()) ?? SocialPlannerDocument()
            notes = (try? storage.loadNotesIndex()) ?? []
            noteBodyCache = [:]
            reminders = (try? storage.loadReminders()) ?? []
            profile = (try? storage.loadProfile()) ?? UserProfile()
            NotificationManager.shared.syncAll(
                reminders: config.uiPreferences.isSectionVisible(.reminders) ? reminders : [],
                soundEnabled: config.uiPreferences.reminderSoundEnabled
            )
            financeMonths = [:]
            for mKey in storage.listStoredFinanceMonths() {
                if let doc = try? storage.loadFinanceMonth(mKey) {
                    financeMonths[mKey] = doc
                }
            }
            _ = ensureFinanceMonth(selectedMonth, persistIfChanged: !subscriptions.isEmpty || !sips.isEmpty || !instalments.isEmpty)

            _ = ensureDailyRecord(for: selectedDate, persistIfChanged: true)
            _ = journalText(for: selectedDate)
            refreshStats()
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Couldn't load data from \(storage.rootURL.path): \(error.localizedDescription)"
        }
    }

    public func changeStorageFolder(to newURL: URL) {
        flushPendingJournalSave()
        storage = LocalStorage(rootURL: newURL)
        UserDefaults.standard.set(newURL.path, forKey: Self.storagePathDefaultsKey)
        loadEverything(seedIfEmpty: false)
        showToast("Backup folder updated")
    }

    public func resetToDefaultFolder() {
        UserDefaults.standard.removeObject(forKey: Self.storagePathDefaultsKey)
        changeStorageFolder(to: LocalStorage.defaultRootURL)
    }

    public func reloadFromDisk() {
        flushPendingJournalSave()
        loadEverything(seedIfEmpty: false)
        showToast("Refreshed")
    }

    public func refreshStats() {
        storageStats = storage.computeStats()
    }

    public func showToast(_ message: String) {
        statusToast = message
        toastClearTask?.cancel()
        toastClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            self?.statusToast = nil
        }
    }

    // MARK: - Date Navigation

    public func selectDate(_ date: DateKey) {
        flushPendingJournalSave()
        selectedDate = date
        _ = ensureDailyRecord(for: date, persistIfChanged: false)
        _ = journalText(for: date)
    }

    public func goToToday() {
        selectDate(.today())
    }

    public func shiftDay(by delta: Int) {
        selectDate(selectedDate.adding(days: delta))
    }

    public func shiftQuarter(by delta: Int) {
        selectedQuarter = selectedQuarter.adding(quarters: delta)
        _ = ensureQuarterDocument(for: selectedQuarter)
    }

    // MARK: - Daily Record Access & Persistence

    @discardableResult
    public func ensureDailyRecord(for dateKey: DateKey, persistIfChanged: Bool = false) -> DailyRecord {
        let isWeeklyDay = isWeeklyMaintenanceDay(dateKey)
        if var existing = dailyRecords[dateKey] {
            let changedRoutines = existing.syncRoutineTemplates(with: config.routineItems)
            let changedWeekly = existing.syncWeeklyMaintenanceTemplates(
                with: config.weeklyMaintenanceItems,
                isScheduledDay: isWeeklyDay
            )
            if changedRoutines || changedWeekly {
                dailyRecords[dateKey] = existing
                if persistIfChanged {
                    persistDaily(existing)
                }
            }
            return existing
        }

        var fresh = DailyRecord(date: dateKey)
        _ = fresh.syncRoutineTemplates(with: config.routineItems)
        _ = fresh.syncWeeklyMaintenanceTemplates(
            with: config.weeklyMaintenanceItems,
            isScheduledDay: isWeeklyDay
        )
        dailyRecords[dateKey] = fresh
        if persistIfChanged {
            persistDaily(fresh)
        }
        return fresh
    }

    private func updateDaily(for dateKey: DateKey, _ mutate: (inout DailyRecord) -> Void) {
        var record = ensureDailyRecord(for: dateKey, persistIfChanged: false)
        mutate(&record)
        dailyRecords[dateKey] = record
        persistDaily(record)
    }

    private func persistDaily(_ record: DailyRecord) {
        do {
            try storage.saveDaily(record)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save \(record.date.rawValue): \(error.localizedDescription)"
        }
    }

    private func persistConfig() {
        do {
            try storage.saveConfig(config)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save config: \(error.localizedDescription)"
        }
    }

    private func persistQuarter(_ document: QuarterDocument) {
        do {
            try storage.saveQuarter(document)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save \(document.quarter.rawValue): \(error.localizedDescription)"
        }
    }

    // MARK: - To-Dos

    public func addTodo(title: String, isFocus: Bool = false, linkedGoalId: UUID? = nil, on dateKey: DateKey? = nil) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            record.todos.append(TodoItem(title: trimmed, isFocus: isFocus, linkedGoalId: linkedGoalId))
        }
    }

    public func toggleTodo(_ id: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.todos.firstIndex(where: { $0.id == id }) else { return }
            record.todos[index].isCompleted.toggle()
        }
    }

    public func toggleTodoFocus(_ id: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.todos.firstIndex(where: { $0.id == id }) else { return }
            record.todos[index].isFocus.toggle()
        }
    }

    public func updateTodoTitle(_ id: UUID, title: String, on dateKey: DateKey? = nil) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.todos.firstIndex(where: { $0.id == id }) else { return }
            record.todos[index].title = trimmed
        }
    }

    public func setTodoGoalLink(_ id: UUID, goalId: UUID?, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.todos.firstIndex(where: { $0.id == id }) else { return }
            record.todos[index].linkedGoalId = goalId
        }
    }

    public func deleteTodo(_ id: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            record.todos.removeAll { $0.id == id }
        }
    }

    public func unfinishedTodosFromPreviousDay(before dateKey: DateKey) -> (date: DateKey, items: [TodoItem])? {
        // Look back up to 7 days for the most recent day with unfinished tasks.
        for offset in 1...7 {
            let candidate = dateKey.adding(days: -offset)
            guard let record = dailyRecords[candidate] else { continue }
            let unfinished = record.todos.filter { !$0.isCompleted }
            if !unfinished.isEmpty {
                return (candidate, unfinished)
            }
        }
        return nil
    }

    public func carryOverUnfinishedTodos(from sourceDate: DateKey, to targetDate: DateKey) {
        guard sourceDate != targetDate, let source = dailyRecords[sourceDate] else { return }
        let unfinished = source.todos.filter { !$0.isCompleted }
        guard !unfinished.isEmpty else { return }

        updateDaily(for: targetDate) { target in
            let existingTitles = Set(target.todos.map { $0.title.lowercased() })
            for item in unfinished where !existingTitles.contains(item.title.lowercased()) {
                target.todos.append(
                    TodoItem(
                        title: item.title,
                        isCompleted: false,
                        isFocus: item.isFocus,
                        linkedGoalId: item.linkedGoalId
                    )
                )
            }
        }
        showToast("Carried over \(unfinished.count) \(unfinished.count == 1 ? "task" : "tasks")")
    }

    // MARK: - Important Events

    public func addEvent(title: String, time: String = "", notes: String = "", on dateKey: DateKey? = nil) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            record.events.append(
                ImportantEvent(
                    title: trimmed,
                    time: time.trimmingCharacters(in: .whitespacesAndNewlines),
                    notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
            record.events.sort { $0.sortKey < $1.sortKey }
        }
    }

    public func updateEvent(_ event: ImportantEvent, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.events.firstIndex(where: { $0.id == event.id }) else { return }
            record.events[index] = event
            record.events.sort { $0.sortKey < $1.sortKey }
        }
    }

    public func deleteEvent(_ id: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            record.events.removeAll { $0.id == id }
        }
    }

    // MARK: - Journal (Plain Markdown)

    public func journalText(for dateKey: DateKey) -> String {
        if let cached = journalCache[dateKey] {
            return cached
        }
        let loaded = (try? storage.loadJournal(for: dateKey)) ?? ""
        journalCache[dateKey] = loaded
        return loaded
    }

    public func setJournalText(_ text: String, for dateKey: DateKey) {
        journalCache[dateKey] = text
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            journalDates.remove(dateKey)
        } else {
            journalDates.insert(dateKey)
        }

        journalSaveTask?.cancel()
        journalSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.persistJournal(text, for: dateKey)
        }
    }

    public func insertTimestampInJournal(for dateKey: DateKey) {
        var current = journalText(for: dateKey)
        let stamp = "[\(currentTimestampString(use24Hour: config.uiPreferences.use24HourTime))] "
        if current.isEmpty {
            current = stamp
        } else if current.hasSuffix("\n") {
            current += stamp
        } else {
            current += "\n" + stamp
        }
        setJournalText(current, for: dateKey)
    }

    public func flushPendingJournalSave() {
        journalSaveTask?.cancel()
        journalSaveTask = nil
        if let text = journalCache[selectedDate] {
            persistJournal(text, for: selectedDate)
        }
    }

    private func persistJournal(_ text: String, for dateKey: DateKey) {
        do {
            try storage.saveJournal(text, for: dateKey)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save journal \(dateKey.rawValue): \(error.localizedDescription)"
        }
    }

    // MARK: - Journal Photos

    public func journalPhotos(on dateKey: DateKey) -> [JournalPhoto] {
        dailyRecords[dateKey]?.journalPhotos ?? []
    }

    public func photoURL(for photo: JournalPhoto, on dateKey: DateKey) -> URL {
        storage.photoURL(for: photo, on: dateKey)
    }

    public func addJournalPhotos(from sourceURLs: [URL], on dateKey: DateKey? = nil) {
        guard !sourceURLs.isEmpty else { return }
        let targetDate = dateKey ?? selectedDate
        var addedCount = 0

        for url in sourceURLs {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let photo = try storage.addPhoto(from: url, for: targetDate)
                updateDaily(for: targetDate) { record in
                    record.journalPhotos.append(photo)
                }
                addedCount += 1
            } catch {
                lastErrorMessage = "Couldn't add photo: \(error.localizedDescription)"
            }
        }

        if addedCount > 0 {
            showToast(addedCount == 1 ? "Photo added" : "\(addedCount) photos added")
        }
    }

    public func updateJournalPhotoCaption(_ photoId: UUID, caption: String, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.journalPhotos.firstIndex(where: { $0.id == photoId }) else { return }
            record.journalPhotos[index].caption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    public func deleteJournalPhoto(_ photoId: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        guard let photo = dailyRecords[targetDate]?.journalPhotos.first(where: { $0.id == photoId }) else { return }
        do {
            try storage.deletePhoto(photo, for: targetDate)
        } catch {
            lastErrorMessage = "Couldn't delete photo: \(error.localizedDescription)"
        }
        updateDaily(for: targetDate) { record in
            record.journalPhotos.removeAll { $0.id == photoId }
        }
    }

    // MARK: - Morning & Night Routines

    public func toggleRoutineCheck(_ itemId: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.routineChecks.firstIndex(where: { $0.id == itemId }) else { return }
            record.routineChecks[index].isCompleted.toggle()
        }
    }

    public func routineItems(for period: RoutinePeriod, on dateKey: DateKey) -> [RoutineCheckItem] {
        let record = dailyRecords[dateKey] ?? {
            var temp = DailyRecord(date: dateKey)
            _ = temp.syncRoutineTemplates(with: config.routineItems)
            return temp
        }()
        return record.routineChecks.filter { $0.period == period }
    }

    public func addRoutineTemplate(title: String, period: RoutinePeriod) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        config.routineItems.append(RoutineTemplateItem(title: trimmed, period: period))
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func updateRoutineTemplate(_ item: RoutineTemplateItem) {
        guard let index = config.routineItems.firstIndex(where: { $0.id == item.id }) else { return }
        config.routineItems[index] = item
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func deleteRoutineTemplate(_ id: UUID) {
        config.routineItems.removeAll { $0.id == id }
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func moveRoutineTemplate(period: RoutinePeriod, from source: IndexSet, to destination: Int) {
        var subset = config.routineItems.filter { $0.period == period }
        let others = config.routineItems.filter { $0.period != period }
        let moving = source.sorted().map { subset[$0] }
        for index in source.sorted(by: >) {
            subset.remove(at: index)
        }
        let adjusted = destination - source.filter { $0 < destination }.count
        subset.insert(contentsOf: moving, at: max(0, min(adjusted, subset.count)))
        config.routineItems = period == .morning ? (subset + others) : (others + subset)
        persistConfig()
        resyncSelectedDayRoutines()
    }

    private func resyncSelectedDayRoutines() {
        _ = ensureDailyRecord(for: selectedDate, persistIfChanged: true)
    }

    // MARK: - Weekly Maintenance Plan

    public var weeklyMaintenanceWeekday: WeekdayOption {
        WeekdayOption(rawValue: config.weeklyMaintenanceDay) ?? .sunday
    }

    public func isWeeklyMaintenanceDay(_ dateKey: DateKey) -> Bool {
        dateKey.weekday() == config.weeklyMaintenanceDay
    }

    public func shouldShowWeeklyMaintenance(on dateKey: DateKey) -> Bool {
        if isWeeklyMaintenanceDay(dateKey) { return true }
        return !(dailyRecords[dateKey]?.weeklyMaintenanceChecks.isEmpty ?? true)
    }

    public func weeklyMaintenanceItems(on dateKey: DateKey) -> [WeeklyCheckItem] {
        if let existing = dailyRecords[dateKey] {
            return existing.weeklyMaintenanceChecks
        }
        var temp = DailyRecord(date: dateKey)
        _ = temp.syncWeeklyMaintenanceTemplates(
            with: config.weeklyMaintenanceItems,
            isScheduledDay: isWeeklyMaintenanceDay(dateKey)
        )
        return temp.weeklyMaintenanceChecks
    }

    public func toggleWeeklyMaintenanceCheck(_ itemId: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            guard let index = record.weeklyMaintenanceChecks.firstIndex(where: { $0.id == itemId }) else { return }
            record.weeklyMaintenanceChecks[index].isCompleted.toggle()
        }
    }

    public func setWeeklyMaintenanceDay(_ weekday: WeekdayOption) {
        config.weeklyMaintenanceDay = weekday.rawValue
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func addWeeklyMaintenanceTemplate(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        config.weeklyMaintenanceItems.append(WeeklyMaintenanceItem(title: trimmed))
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func updateWeeklyMaintenanceTemplate(_ item: WeeklyMaintenanceItem) {
        let trimmed = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = config.weeklyMaintenanceItems.firstIndex(where: { $0.id == item.id }) else { return }
        var updated = item
        updated.title = trimmed
        config.weeklyMaintenanceItems[index] = updated
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func deleteWeeklyMaintenanceTemplate(_ id: UUID) {
        config.weeklyMaintenanceItems.removeAll { $0.id == id }
        persistConfig()
        resyncSelectedDayRoutines()
    }

    public func moveWeeklyMaintenanceTemplate(from source: IndexSet, to destination: Int) {
        var items = config.weeklyMaintenanceItems
        let moving = source.sorted().map { items[$0] }
        for index in source.sorted(by: >) {
            items.remove(at: index)
        }
        let adjusted = destination - source.filter { $0 < destination }.count
        items.insert(contentsOf: moving, at: max(0, min(adjusted, items.count)))
        config.weeklyMaintenanceItems = items
        persistConfig()
        resyncSelectedDayRoutines()
    }

    // MARK: - Habits

    public var activeHabits: [HabitDefinition] {
        config.habits.filter { !$0.isArchived }
    }

    public func isHabitCompleted(_ habitId: UUID, on dateKey: DateKey) -> Bool {
        dailyRecords[dateKey]?.completedHabitIds.contains(habitId) ?? false
    }

    public func toggleHabit(_ habitId: UUID, on dateKey: DateKey? = nil) {
        let targetDate = dateKey ?? selectedDate
        updateDaily(for: targetDate) { record in
            if let idx = record.completedHabitIds.firstIndex(of: habitId) {
                record.completedHabitIds.remove(at: idx)
            } else {
                record.completedHabitIds.append(habitId)
            }
        }
    }

    public func addHabit(name: String, color: AccentTag, schedule: HabitSchedule) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        config.habits.append(
            HabitDefinition(name: trimmed, color: color, schedule: schedule, createdOn: selectedDate)
        )
        persistConfig()
    }

    public func updateHabit(_ habit: HabitDefinition) {
        guard let index = config.habits.firstIndex(where: { $0.id == habit.id }) else { return }
        config.habits[index] = habit
        persistConfig()
    }

    public func toggleArchiveHabit(_ id: UUID) {
        guard let index = config.habits.firstIndex(where: { $0.id == id }) else { return }
        config.habits[index].isArchived.toggle()
        persistConfig()
    }

    public func deleteHabit(_ id: UUID) {
        config.habits.removeAll { $0.id == id }
        persistConfig()
    }

    public func habitStreak(for habit: HabitDefinition, endingOn referenceDate: DateKey) -> Int {
        var streak = 0
        var cursor = referenceDate

        // If today isn't completed yet (and is scheduled), count back from yesterday
        // so an active streak doesn't look broken in the morning.
        if !isHabitCompleted(habit.id, on: cursor) {
            cursor = cursor.adding(days: -1)
        }

        for _ in 0..<365 {
            if !habit.schedule.isScheduled(on: cursor) {
                cursor = cursor.adding(days: -1)
                continue
            }
            if isHabitCompleted(habit.id, on: cursor) {
                streak += 1
                cursor = cursor.adding(days: -1)
            } else {
                break
            }
        }
        return streak
    }

    public func habitCompletionRate(for habit: HabitDefinition, endingOn referenceDate: DateKey, days: Int = 30) -> Double {
        let range = referenceDate.trailingDays(count: days)
        let scheduled = range.filter { habit.schedule.isScheduled(on: $0) }
        guard !scheduled.isEmpty else { return 0 }
        let completed = scheduled.filter { isHabitCompleted(habit.id, on: $0) }.count
        return Double(completed) / Double(scheduled.count)
    }

    // MARK: - Quarterly Goals

    public func ensureQuarterDocument(for quarter: QuarterKey) -> QuarterDocument {
        if let doc = quarters[quarter] {
            return doc
        }
        let doc = QuarterDocument(quarter: quarter)
        quarters[quarter] = doc
        return doc
    }

    public func goals(for quarter: QuarterKey) -> [QuarterlyGoal] {
        quarters[quarter]?.goals ?? []
    }

    public func goal(withId id: UUID?) -> QuarterlyGoal? {
        guard let id else { return nil }
        for doc in quarters.values {
            if let found = doc.goals.first(where: { $0.id == id }) {
                return found
            }
        }
        return nil
    }

    public func activeGoals(for quarter: QuarterKey) -> [QuarterlyGoal] {
        goals(for: quarter).filter { $0.status == .active }
    }

    public func updateQuarterTheme(_ theme: String, for quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        doc.focusTheme = theme
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    public func addGoal(_ goal: QuarterlyGoal, to quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        doc.goals.append(goal)
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    public func updateGoal(_ goal: QuarterlyGoal, in quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        guard let index = doc.goals.firstIndex(where: { $0.id == goal.id }) else { return }
        doc.goals[index] = goal
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    public func deleteGoal(_ id: UUID, from quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        doc.goals.removeAll { $0.id == id }
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    public func toggleGoalMilestone(goalId: UUID, milestoneId: UUID, in quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        guard let gIndex = doc.goals.firstIndex(where: { $0.id == goalId }),
              let mIndex = doc.goals[gIndex].milestones.firstIndex(where: { $0.id == milestoneId }) else { return }
        doc.goals[gIndex].milestones[mIndex].isCompleted.toggle()
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    public func toggleGoalCompleted(_ goalId: UUID, in quarter: QuarterKey) {
        var doc = ensureQuarterDocument(for: quarter)
        guard let gIndex = doc.goals.firstIndex(where: { $0.id == goalId }) else { return }
        let next: GoalStatus = doc.goals[gIndex].status == .completed ? .active : .completed
        doc.goals[gIndex].status = next
        if next == .completed {
            doc.goals[gIndex].manualProgress = 1.0
        }
        quarters[quarter] = doc
        persistQuarter(doc)
    }

    // MARK: - Activity Indicator Helpers

    public func hasEntries(on dateKey: DateKey) -> Bool {
        if journalDates.contains(dateKey) { return true }
        guard let rec = dailyRecords[dateKey] else { return false }
        return !rec.todos.isEmpty
            || !rec.events.isEmpty
            || !rec.completedHabitIds.isEmpty
            || rec.routineChecks.contains(where: \.isCompleted)
            || rec.weeklyMaintenanceChecks.contains(where: \.isCompleted)
            || !rec.journalPhotos.isEmpty
    }

    // MARK: - Finances & Subscriptions

    public func shiftFinanceMonth(by delta: Int) {
        selectedMonth = selectedMonth.adding(months: delta)
        _ = ensureFinanceMonth(selectedMonth, persistIfChanged: !subscriptions.isEmpty || !sips.isEmpty || !instalments.isEmpty)
    }

    public func goToCurrentFinanceMonth() {
        selectedMonth = .current()
        _ = ensureFinanceMonth(selectedMonth, persistIfChanged: !subscriptions.isEmpty || !sips.isEmpty || !instalments.isEmpty)
    }

    @discardableResult
    public func ensureFinanceMonth(_ month: MonthKey, persistIfChanged: Bool = false) -> MonthFinanceDocument {
        if var existing = financeMonths[month] {
            let changedSubs = existing.syncSubscriptions(subscriptions)
            let changedSIPs = existing.syncSIPs(sips)
            let changedInstalments = existing.syncInstalments(instalments)
            if changedSubs || changedSIPs || changedInstalments {
                financeMonths[month] = existing
                if persistIfChanged {
                    persistFinanceMonth(existing)
                }
            }
            return existing
        }

        var fresh = MonthFinanceDocument(month: month)
        let changedSubs = fresh.syncSubscriptions(subscriptions)
        let changedSIPs = fresh.syncSIPs(sips)
        let changedInstalments = fresh.syncInstalments(instalments)
        financeMonths[month] = fresh
        if persistIfChanged && (changedSubs || changedSIPs || changedInstalments) {
            persistFinanceMonth(fresh)
        }
        return fresh
    }

    private func persistFinanceMonth(_ document: MonthFinanceDocument) {
        do {
            try storage.saveFinanceMonth(document)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save finances for \(document.month.rawValue): \(error.localizedDescription)"
        }
    }

    private func persistSubscriptions() {
        do {
            try storage.saveSubscriptions(subscriptions)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save subscriptions: \(error.localizedDescription)"
        }
    }

    public func addFinanceEntry(_ entry: FinanceEntry) {
        let targetMonth = MonthKey(dateKey: entry.date) ?? selectedMonth
        var doc = ensureFinanceMonth(targetMonth, persistIfChanged: false)
        doc.entries.append(entry)
        financeMonths[targetMonth] = doc
        persistFinanceMonth(doc)
        showToast(entry.kind == .income ? "Income added" : "Transaction added")
    }

    public func updateFinanceEntry(_ updated: FinanceEntry, from originalMonth: MonthKey) {
        // If a recurring SIP entry is modified from a later month, stop future recurrence cleanly
        var entryToSave = updated
        if let sipId = updated.sipId,
           let sipIndex = sips.firstIndex(where: { $0.id == sipId }),
           originalMonth > sips[sipIndex].startMonth {
            stopSIP(sipId, startingFrom: originalMonth, removeCurrentMonthEntry: false)
            entryToSave.sipId = nil
        }

        let targetMonth = MonthKey(dateKey: entryToSave.date) ?? originalMonth
        if targetMonth == originalMonth {
            var doc = ensureFinanceMonth(originalMonth, persistIfChanged: false)
            guard let index = doc.entries.firstIndex(where: { $0.id == entryToSave.id }) else { return }
            doc.entries[index] = entryToSave
            financeMonths[originalMonth] = doc
            persistFinanceMonth(doc)
        } else {
            var source = ensureFinanceMonth(originalMonth, persistIfChanged: false)
            source.entries.removeAll { $0.id == entryToSave.id }
            financeMonths[originalMonth] = source
            persistFinanceMonth(source)

            var dest = ensureFinanceMonth(targetMonth, persistIfChanged: false)
            dest.entries.append(entryToSave)
            financeMonths[targetMonth] = dest
            persistFinanceMonth(dest)
        }
    }

    public func deleteFinanceEntry(_ id: UUID, from month: MonthKey) {
        var doc = ensureFinanceMonth(month, persistIfChanged: false)
        // If deleting an auto-generated SIP entry from a later month, stop future recurrence
        if let entry = doc.entries.first(where: { $0.id == id }),
           let sipId = entry.sipId,
           let sip = sips.first(where: { $0.id == sipId }),
           month > sip.startMonth {
            stopSIP(sipId, startingFrom: month, removeCurrentMonthEntry: true)
            return
        }
        doc.entries.removeAll { $0.id == id }
        financeMonths[month] = doc
        persistFinanceMonth(doc)
    }

    // MARK: - Systematic Investments Plan (SIP)

    private func persistSIPs() {
        do {
            try storage.saveSIPs(sips)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save SIPs: \(error.localizedDescription)"
        }
    }

    public func activeSIPs(in month: MonthKey) -> [SIPItem] {
        sips.filter { $0.isActive(in: month) }.sorted { $0.dueDay < $1.dueDay }
    }

    public func addSIP(_ sip: SIPItem) {
        sips.append(sip)
        persistSIPs()
        let targetMonths = Set(financeMonths.keys).union([sip.startMonth, selectedMonth])
        for month in targetMonths where sip.isActive(in: month) {
            _ = ensureFinanceMonth(month, persistIfChanged: true)
        }
        showToast("SIP added")
    }

    public func updateSIP(_ updated: SIPItem, from viewingMonth: MonthKey) {
        guard let index = sips.firstIndex(where: { $0.id == updated.id }) else { return }
        let existing = sips[index]

        if viewingMonth > existing.startMonth {
            // Modifying from a later month stops the recurring SIP from that month onward
            stopSIP(existing.id, startingFrom: viewingMonth, removeCurrentMonthEntry: true)
            let standalone = FinanceEntry(
                kind: .expense,
                title: updated.name,
                amount: updated.amount,
                category: "Investments",
                paymentMethodId: updated.paymentMethodId,
                date: viewingMonth.dateKey(clampingDay: updated.dueDay)
            )
            addFinanceEntry(standalone)
            showToast("SIP stopped from \(viewingMonth.displayTitle)")
        } else {
            sips[index] = updated
            persistSIPs()
            let targetMonths = Set(financeMonths.keys).union([updated.startMonth, selectedMonth])
            for month in targetMonths where updated.isActive(in: month) {
                _ = ensureFinanceMonth(month, persistIfChanged: true)
            }
        }
    }

    public func deleteSIP(_ id: UUID, from viewingMonth: MonthKey) {
        guard let sip = sips.first(where: { $0.id == id }) else { return }
        if viewingMonth > sip.startMonth {
            stopSIP(id, startingFrom: viewingMonth, removeCurrentMonthEntry: true)
            showToast("SIP stopped from \(viewingMonth.displayTitle)")
        } else {
            sips.removeAll { $0.id == id }
            persistSIPs()
            for month in financeMonths.keys where month >= sip.startMonth {
                guard var doc = financeMonths[month] else { continue }
                let before = doc.entries.count
                doc.entries.removeAll { $0.sipId == id }
                if doc.entries.count != before {
                    financeMonths[month] = doc
                    persistFinanceMonth(doc)
                }
            }
            showToast("SIP removed")
        }
    }

    private func stopSIP(_ id: UUID, startingFrom month: MonthKey, removeCurrentMonthEntry: Bool) {
        guard let index = sips.firstIndex(where: { $0.id == id }) else { return }
        sips[index].endMonth = month.adding(months: -1)
        persistSIPs()

        let removeCutoff = removeCurrentMonthEntry ? month : month.adding(months: 1)
        for m in financeMonths.keys where m >= removeCutoff {
            guard var doc = financeMonths[m] else { continue }
            let before = doc.entries.count
            doc.entries.removeAll { $0.sipId == id }
            if doc.entries.count != before {
                financeMonths[m] = doc
                persistFinanceMonth(doc)
            }
        }
    }

    // MARK: - Instalments

    private func persistInstalments() {
        do {
            try storage.saveInstalments(instalments)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save instalments: \(error.localizedDescription)"
        }
    }

    public func activeInstalments(in month: MonthKey) -> [InstalmentItem] {
        instalments.filter { $0.isActive(in: month) }.sorted { $0.dueDay < $1.dueDay }
    }

    public func addInstalment(_ item: InstalmentItem) {
        instalments.append(item)
        persistInstalments()
        var cursor = item.startMonth
        while cursor <= item.endMonth {
            _ = ensureFinanceMonth(cursor, persistIfChanged: true)
            cursor = cursor.adding(months: 1)
        }
        showToast("Instalment added")
    }

    public func updateInstalment(_ updated: InstalmentItem) {
        guard let index = instalments.firstIndex(where: { $0.id == updated.id }) else { return }
        instalments[index] = updated
        persistInstalments()
        // Sync all loaded months (removes out-of-range entries automatically) and ensure entire range exists
        var allMonths = Set(financeMonths.keys)
        var cursor = updated.startMonth
        while cursor <= updated.endMonth {
            allMonths.insert(cursor)
            cursor = cursor.adding(months: 1)
        }
        for month in allMonths {
            _ = ensureFinanceMonth(month, persistIfChanged: true)
        }
    }

    public func deleteInstalment(_ id: UUID) {
        instalments.removeAll { $0.id == id }
        persistInstalments()
        for month in financeMonths.keys {
            guard var doc = financeMonths[month] else { continue }
            let before = doc.entries.count
            doc.entries.removeAll { $0.instalmentId == id }
            if doc.entries.count != before {
                financeMonths[month] = doc
                persistFinanceMonth(doc)
            }
        }
        showToast("Instalment removed")
    }

    public func addSubscription(_ sub: SubscriptionItem) {
        subscriptions.append(sub)
        persistSubscriptions()
        // Auto-add immediately to every loaded month >= sub.startMonth (and selectedMonth if eligible)
        let targetMonths = Set(financeMonths.keys).union([sub.startMonth, selectedMonth])
        for month in targetMonths where month >= sub.startMonth {
            _ = ensureFinanceMonth(month, persistIfChanged: true)
        }
        showToast("Subscription added")
    }

    public func updateSubscription(_ updated: SubscriptionItem) {
        guard let index = subscriptions.firstIndex(where: { $0.id == updated.id }) else { return }
        subscriptions[index] = updated
        persistSubscriptions()
        let targetMonths = Set(financeMonths.keys).union([updated.startMonth, selectedMonth])
        for month in targetMonths where month >= updated.startMonth {
            _ = ensureFinanceMonth(month, persistIfChanged: true)
        }
    }

    public func deleteSubscription(_ id: UUID) {
        subscriptions.removeAll { $0.id == id }
        persistSubscriptions()
        // Remove auto-added entries from current & future months while preserving past history
        let cutoff = min(selectedMonth, MonthKey.current())
        for month in financeMonths.keys where month >= cutoff {
            guard var doc = financeMonths[month] else { continue }
            let beforeCount = doc.entries.count
            doc.entries.removeAll { $0.subscriptionId == id }
            if doc.entries.count != beforeCount {
                financeMonths[month] = doc
                persistFinanceMonth(doc)
            }
        }
        showToast("Subscription removed")
    }

    public func financeSummary(for month: MonthKey) -> (income: Double, expenses: Double) {
        let doc = ensureFinanceMonth(month, persistIfChanged: false)
        return (doc.totalIncome, doc.totalExpenses)
    }

    // MARK: - Finance Settings & Running Account Balances

    private func persistFinanceSettings() {
        do {
            try storage.saveFinanceSettings(financeSettings)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save finance settings: \(error.localizedDescription)"
        }
    }

    public func currentBalance(for mode: PaymentModeItem) -> Double {
        var balance = mode.initialBalance
        for doc in financeMonths.values {
            for entry in doc.entries where entry.paymentMethodId == mode.id {
                if entry.kind == .income {
                    balance += entry.amount
                } else {
                    balance -= entry.amount
                }
            }
        }
        return balance
    }

    /// Returns a payment mode's balance carried forward through the end of `month`
    /// (positive, zero, or negative).
    public func balance(for mode: PaymentModeItem, through month: MonthKey) -> Double {
        var balance = mode.initialBalance
        let targetMonths = financeMonths.keys.filter { $0 <= month }
        for m in targetMonths {
            guard let doc = financeMonths[m] else { continue }
            for entry in doc.entries where entry.paymentMethodId == mode.id {
                if entry.kind == .income {
                    balance += entry.amount
                } else {
                    balance -= entry.amount
                }
            }
        }
        // Account for any active recurring subscriptions in intermediate months not yet opened
        if !subscriptions.isEmpty {
            let earliestSubMonth = subscriptions.map(\.startMonth).min() ?? month
            if earliestSubMonth <= month {
                var cursor = earliestSubMonth
                while cursor <= month {
                    if financeMonths[cursor] == nil {
                        for sub in subscriptions where sub.startMonth <= cursor && sub.paymentMethodId == mode.id {
                            balance -= sub.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        // Account for any active SIPs in intermediate months not yet opened
        if !sips.isEmpty {
            let earliestSIPMonth = sips.map(\.startMonth).min() ?? month
            if earliestSIPMonth <= month {
                var cursor = earliestSIPMonth
                while cursor <= month {
                    if financeMonths[cursor] == nil {
                        for sip in sips where sip.isActive(in: cursor) && sip.paymentMethodId == mode.id {
                            balance -= sip.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        // Account for any active instalments in intermediate months not yet opened
        if !instalments.isEmpty {
            let earliestInstMonth = instalments.map(\.startMonth).min() ?? month
            if earliestInstMonth <= month {
                var cursor = earliestInstMonth
                while cursor <= month {
                    if financeMonths[cursor] == nil {
                        for item in instalments where item.isActive(in: cursor) && item.paymentMethodId == mode.id {
                            balance -= item.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        return balance
    }

    public var totalInitialBalance: Double {
        financeSettings.paymentModes.reduce(0) { $0 + $1.initialBalance }
    }

    /// Opening balance carried forward from previous months (and initial balances) into `month`.
    public func carriedForwardBalance(into month: MonthKey) -> Double {
        guard financeSettings.carryForwardMonthlyBalance else { return 0 }
        var total = totalInitialBalance
        for (m, doc) in financeMonths where m < month {
            total += doc.totalIncome - doc.totalExpenses
        }
        // Include recurring subscriptions for any prior months not explicitly saved yet
        if !subscriptions.isEmpty {
            let earliestSubMonth = subscriptions.map(\.startMonth).min() ?? month
            if earliestSubMonth < month {
                var cursor = earliestSubMonth
                while cursor < month {
                    if financeMonths[cursor] == nil {
                        for sub in subscriptions where sub.startMonth <= cursor {
                            total -= sub.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        // Include active SIPs for any prior months not explicitly saved yet
        if !sips.isEmpty {
            let earliestSIPMonth = sips.map(\.startMonth).min() ?? month
            if earliestSIPMonth < month {
                var cursor = earliestSIPMonth
                while cursor < month {
                    if financeMonths[cursor] == nil {
                        for sip in sips where sip.isActive(in: cursor) {
                            total -= sip.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        // Include active instalments for any prior months not explicitly saved yet
        if !instalments.isEmpty {
            let earliestInstMonth = instalments.map(\.startMonth).min() ?? month
            if earliestInstMonth < month {
                var cursor = earliestInstMonth
                while cursor < month {
                    if financeMonths[cursor] == nil {
                        for item in instalments where item.isActive(in: cursor) {
                            total -= item.amount
                        }
                    }
                    cursor = cursor.adding(months: 1)
                }
            }
        }
        return total
    }

    /// Closing balance at the end of `month` (including carried-forward balance when enabled).
    public func closingBalance(for month: MonthKey) -> Double {
        let doc = ensureFinanceMonth(month, persistIfChanged: false)
        return carriedForwardBalance(into: month) + doc.netBalance
    }

    public func setCarryForwardMonthlyBalance(_ enabled: Bool) {
        financeSettings.carryForwardMonthlyBalance = enabled
        persistFinanceSettings()
    }

    public func setFinanceCurrency(_ currency: FinanceCurrency) {
        financeSettings.currencyCode = currency.rawValue
        financeSettings.hasSelectedCurrency = true
        persistFinanceSettings()
        showToast("Currency set to \(currency.code)")
    }

    public func completeFinanceCurrencySetup(_ currency: FinanceCurrency, numberSystem: FinanceNumberSystem) {
        financeSettings.currencyCode = currency.rawValue
        financeSettings.numberSystem = numberSystem
        financeSettings.hasSelectedCurrency = true
        persistFinanceSettings()
        showToast("Currency set to \(currency.code)")
    }

    public func setFinanceNumberSystem(_ system: FinanceNumberSystem) {
        financeSettings.numberSystem = system
        persistFinanceSettings()
        showToast("Number format set to \(system.label)")
    }

    public var totalCurrentBalance: Double {
        financeSettings.paymentModes.reduce(0) { $0 + currentBalance(for: $1) }
    }

    public func addExpenseCategory(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !financeSettings.expenseCategories.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        financeSettings.expenseCategories.append(trimmed)
        persistFinanceSettings()
    }

    public func renameExpenseCategory(at index: Int, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard financeSettings.expenseCategories.indices.contains(index), !trimmed.isEmpty else { return }
        financeSettings.expenseCategories[index] = trimmed
        persistFinanceSettings()
    }

    public func moveExpenseCategory(from index: Int, to destination: Int) {
        var list = financeSettings.expenseCategories
        guard list.indices.contains(index), destination >= 0, destination < list.count else { return }
        let item = list.remove(at: index)
        list.insert(item, at: destination)
        financeSettings.expenseCategories = list
        persistFinanceSettings()
    }

    public func deleteExpenseCategory(at index: Int) {
        guard financeSettings.expenseCategories.indices.contains(index), financeSettings.expenseCategories.count > 1 else { return }
        financeSettings.expenseCategories.remove(at: index)
        persistFinanceSettings()
    }

    public func addIncomeCategory(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !financeSettings.incomeCategories.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        financeSettings.incomeCategories.append(trimmed)
        persistFinanceSettings()
    }

    public func renameIncomeCategory(at index: Int, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard financeSettings.incomeCategories.indices.contains(index), !trimmed.isEmpty else { return }
        financeSettings.incomeCategories[index] = trimmed
        persistFinanceSettings()
    }

    public func moveIncomeCategory(from index: Int, to destination: Int) {
        var list = financeSettings.incomeCategories
        guard list.indices.contains(index), destination >= 0, destination < list.count else { return }
        let item = list.remove(at: index)
        list.insert(item, at: destination)
        financeSettings.incomeCategories = list
        persistFinanceSettings()
    }

    public func deleteIncomeCategory(at index: Int) {
        guard financeSettings.incomeCategories.indices.contains(index), financeSettings.incomeCategories.count > 1 else { return }
        financeSettings.incomeCategories.remove(at: index)
        persistFinanceSettings()
    }

    public func addPaymentMode(_ mode: PaymentModeItem) {
        let trimmed = mode.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var item = mode
        item.name = trimmed
        financeSettings.paymentModes.append(item)
        persistFinanceSettings()
        showToast("Payment mode added")
    }

    public func updatePaymentMode(_ mode: PaymentModeItem) {
        let trimmed = mode.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = financeSettings.paymentModes.firstIndex(where: { $0.id == mode.id }) else { return }
        var item = mode
        item.name = trimmed
        financeSettings.paymentModes[index] = item
        persistFinanceSettings()
    }

    public func deletePaymentMode(_ id: String) {
        guard financeSettings.paymentModes.count > 1 else { return }
        financeSettings.paymentModes.removeAll { $0.id == id }
        persistFinanceSettings()
    }

    // MARK: - Custom Recurring Reminders

    private func persistReminders() {
        do {
            try storage.saveReminders(reminders)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
            NotificationManager.shared.syncAll(
                reminders: config.uiPreferences.isSectionVisible(.reminders) ? reminders : [],
                soundEnabled: config.uiPreferences.reminderSoundEnabled
            )
        } catch {
            lastErrorMessage = "Failed to save reminders: \(error.localizedDescription)"
        }
    }

    public func addReminder(_ reminder: CustomReminder) {
        let trimmed = reminder.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var item = reminder
        item.title = trimmed
        reminders.append(item)
        persistReminders()
        if item.isEnabled && NotificationManager.shared.authorizationStatus == .notDetermined {
            NotificationManager.shared.requestPermission { [weak self] _ in
                guard let self else { return }
                NotificationManager.shared.syncAll(reminders: self.reminders)
            }
        }
        showToast("Reminder added")
    }

    public func updateReminder(_ reminder: CustomReminder) {
        let trimmed = reminder.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = reminders.firstIndex(where: { $0.id == reminder.id }) else { return }
        var item = reminder
        item.title = trimmed
        reminders[index] = item
        persistReminders()
    }

    public func toggleReminderEnabled(_ id: UUID) {
        guard let index = reminders.firstIndex(where: { $0.id == id }) else { return }
        reminders[index].isEnabled.toggle()
        persistReminders()
        if reminders[index].isEnabled && NotificationManager.shared.authorizationStatus == .notDetermined {
            NotificationManager.shared.requestPermission { [weak self] _ in
                guard let self else { return }
                NotificationManager.shared.syncAll(reminders: self.reminders)
            }
        }
    }

    public func deleteReminder(_ id: UUID) {
        reminders.removeAll { $0.id == id }
        persistReminders()
    }

    // MARK: - Reading List & Book Notes

    private func persistBooks() {
        do {
            try storage.saveReadingList(books)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save reading list: \(error.localizedDescription)"
        }
    }

    public func addBook(_ book: BookItem) {
        var item = book
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty else { return }
        if item.status == .finished && item.finishedDate == nil {
            item.finishedDate = .today()
        }
        books.append(item)
        persistBooks()
        showToast("Book added")
    }

    public func updateBook(_ book: BookItem) {
        guard let index = books.firstIndex(where: { $0.id == book.id }) else { return }
        var item = book
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty else { return }
        if item.status == .finished && item.finishedDate == nil {
            item.finishedDate = .today()
        } else if item.status != .finished {
            item.finishedDate = nil
        }
        books[index] = item
        persistBooks()
    }

    public func toggleBookFinished(_ id: UUID) {
        guard let index = books.firstIndex(where: { $0.id == id }) else { return }
        if books[index].status == .finished {
            books[index].status = .reading
            books[index].finishedDate = nil
        } else {
            books[index].status = .finished
            books[index].finishedDate = .today()
        }
        persistBooks()
    }

    public func bookCoverURL(for book: BookItem) -> URL? {
        guard let filename = book.coverFilename, !filename.isEmpty else { return nil }
        let url = storage.bookCoverURL(filename: filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func setBookCover(_ bookId: UUID, from sourceURL: URL) {
        guard let index = books.firstIndex(where: { $0.id == bookId }) else { return }
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }
        do {
            let filename = try storage.saveBookCover(for: bookId, from: sourceURL)
            books[index].coverFilename = filename
            persistBooks()
            showToast("Cover updated")
        } catch {
            lastErrorMessage = "Couldn't save book cover: \(error.localizedDescription)"
        }
    }

    public func removeBookCover(_ bookId: UUID) {
        guard let index = books.firstIndex(where: { $0.id == bookId }) else { return }
        storage.removeBookCover(filename: books[index].coverFilename)
        books[index].coverFilename = nil
        persistBooks()
    }

    public func deleteBook(_ id: UUID) {
        if let existing = books.first(where: { $0.id == id }) {
            storage.removeBookCover(filename: existing.coverFilename)
        }
        books.removeAll { $0.id == id }
        bookNotesCache.removeValue(forKey: id)
        storage.deleteBookNotes(for: id)
        persistBooks()
    }

    public func bookNotes(for bookId: UUID) -> String {
        if let cached = bookNotesCache[bookId] {
            return cached
        }
        let loaded = storage.loadBookNotes(for: bookId)
        bookNotesCache[bookId] = loaded
        return loaded
    }

    public func setBookNotes(_ text: String, for bookId: UUID) {
        bookNotesCache[bookId] = text
        let nonEmpty = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if let index = books.firstIndex(where: { $0.id == bookId }), books[index].hasNotes != nonEmpty {
            books[index].hasNotes = nonEmpty
            persistBooks()
        }
        bookNotesSaveTask?.cancel()
        bookNotesSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.persistBookNotes(text, for: bookId)
        }
    }

    public func flushBookNotes(for bookId: UUID) {
        bookNotesSaveTask?.cancel()
        bookNotesSaveTask = nil
        if let text = bookNotesCache[bookId] {
            persistBookNotes(text, for: bookId)
        }
    }

    private func persistBookNotes(_ text: String, for bookId: UUID) {
        do {
            try storage.saveBookNotes(text, for: bookId)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save book notes: \(error.localizedDescription)"
        }
    }

    public func booksAddedCount(in year: Int) -> Int {
        books.filter { $0.addedYear == year }.count
    }

    public func booksReadCount(in year: Int) -> Int {
        books.filter { $0.finishedYear == year }.count
    }

    // MARK: - Offline User Profile & Onboarding

    public var profileAvatarURL: URL? {
        guard let filename = profile.avatarFilename else { return nil }
        let url = storage.profileAvatarURL(filename: filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func persistProfile() {
        do {
            try storage.saveProfile(profile)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save profile: \(error.localizedDescription)"
        }
    }

    public func completeOnboarding(name: String, countryCode: String, countryName: String, avatarSourceURL: URL?) {
        var updated = profile
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.countryCode = countryCode
        updated.countryName = countryName
        updated.hasAcceptedEULA = true
        updated.eulaAcceptedAt = Date()
        updated.hasCompletedSetup = true

        if let avatarSourceURL {
            let scoped = avatarSourceURL.startAccessingSecurityScopedResource()
            defer { if scoped { avatarSourceURL.stopAccessingSecurityScopedResource() } }
            if let savedName = try? storage.saveProfileAvatar(from: avatarSourceURL) {
                updated.avatarFilename = savedName
            }
        }

        profile = updated
        persistProfile()
    }

    public func updateProfile(name: String, countryCode: String, countryName: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        profile.name = trimmed
        profile.countryCode = countryCode
        profile.countryName = countryName
        persistProfile()
        showToast("Profile updated")
    }

    public func updateProfileAvatar(from sourceURL: URL) {
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }
        do {
            let filename = try storage.saveProfileAvatar(from: sourceURL)
            profile.avatarFilename = filename
            persistProfile()
            showToast("Profile photo updated")
        } catch {
            lastErrorMessage = "Couldn't save profile photo: \(error.localizedDescription)"
        }
    }

    public func removeProfileAvatar() {
        storage.removeProfileAvatar(filename: profile.avatarFilename)
        profile.avatarFilename = nil
        persistProfile()
    }

    public func resetAllDataAndRestartSetup() {
        journalSaveTask?.cancel()
        journalSaveTask = nil
        journalCache = [:]
        journalDates = []

        do {
            try storage.wipeAllData()
        } catch {
            lastErrorMessage = "Failed to wipe data: \(error.localizedDescription)"
            return
        }

        // Clear scheduled macOS notifications
        NotificationManager.shared.syncAll(reminders: [])

        // Reset app state to fresh defaults
        selectedSection = .daily
        selectedDate = .today()
        selectedQuarter = QuarterKey()
        selectedMonth = .current()
        dailyRecords = [:]
        quarters = [:]
        financeMonths = [:]
        subscriptions = []
        sips = []
        instalments = []
        books = []
        bookNotesCache = [:]
        bookNotesSaveTask?.cancel()
        bookNotesSaveTask = nil
        studyPlanner = StudyPlannerDocument()
        socialPlanner = SocialPlannerDocument()
        notes = []
        noteBodyCache = [:]
        noteSaveTask?.cancel()
        noteSaveTask = nil
        reminders = []
        config = PlannerConfig.defaultConfig(today: .today())
        financeSettings = .defaultSettings()
        profile = UserProfile() // hasCompletedSetup = false -> triggers OnboardingView
        lastSavedAt = nil
        lastErrorMessage = nil

        // Persist clean starter config and refresh stats
        try? storage.saveConfig(config)
        let currentQ = QuarterKey()
        quarters[currentQ] = QuarterDocument(quarter: currentQ)
        _ = ensureDailyRecord(for: selectedDate, persistIfChanged: true)
        refreshStats()
    }

    // MARK: - Study Planner

    private func persistStudyPlanner() {
        do {
            try storage.saveStudyPlanner(studyPlanner)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save study planner: \(error.localizedDescription)"
        }
    }

    public func activeSemester(on date: DateKey = .today()) -> StudySemester? {
        studyPlanner.semesters
            .filter { $0.status(on: date) == .active }
            .sorted { $0.startDate < $1.startDate }
            .first
    }

    public func sortedSemesters() -> [StudySemester] {
        studyPlanner.semesters.sorted { a, b in
            if a.startDate != b.startDate { return a.startDate > b.startDate }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    public func coreSubjects(semesterId: UUID? = nil) -> [StudySubject] {
        studyPlanner.subjects
            .filter { $0.kind == .core && (semesterId == nil || $0.semesterId == semesterId) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public var extraCourses: [StudySubject] {
        studyPlanner.subjects
            .filter { $0.kind == .extra }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func studySubject(for id: UUID?) -> StudySubject? {
        guard let id else { return nil }
        return studyPlanner.subjects.first { $0.id == id }
    }

    public func studySemester(for id: UUID?) -> StudySemester? {
        guard let id else { return nil }
        return studyPlanner.semesters.first { $0.id == id }
    }

    public func addSemester(_ semester: StudySemester) {
        studyPlanner.semesters.append(semester)
        persistStudyPlanner()
        showToast("Semester added")
    }

    public func updateSemester(_ updated: StudySemester) {
        guard let idx = studyPlanner.semesters.firstIndex(where: { $0.id == updated.id }) else { return }
        studyPlanner.semesters[idx] = updated
        persistStudyPlanner()
    }

    public func deleteSemester(_ id: UUID) {
        studyPlanner.semesters.removeAll { $0.id == id }
        for idx in studyPlanner.subjects.indices where studyPlanner.subjects[idx].semesterId == id {
            studyPlanner.subjects[idx].semesterId = nil
        }
        persistStudyPlanner()
        showToast("Semester removed")
    }

    public func addStudySubject(_ subject: StudySubject) {
        studyPlanner.subjects.append(subject)
        persistStudyPlanner()
        showToast(subject.kind == .extra ? "Extra course added" : "Subject added")
    }

    public func updateStudySubject(_ updated: StudySubject) {
        guard let idx = studyPlanner.subjects.firstIndex(where: { $0.id == updated.id }) else { return }
        studyPlanner.subjects[idx] = updated
        persistStudyPlanner()
    }

    public func studyCoverURL(for subject: StudySubject) -> URL? {
        guard let filename = subject.coverFilename, !filename.isEmpty else { return nil }
        let url = storage.studyCoverURL(filename: filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    public func setStudySubjectCover(_ id: UUID, from sourceURL: URL) {
        guard let idx = studyPlanner.subjects.firstIndex(where: { $0.id == id }) else { return }
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }
        do {
            let filename = try storage.saveStudyCover(for: id, from: sourceURL)
            studyPlanner.subjects[idx].coverFilename = filename
            persistStudyPlanner()
            showToast("Cover photo updated")
        } catch {
            lastErrorMessage = "Couldn't save cover photo: \(error.localizedDescription)"
        }
    }

    public func removeStudySubjectCover(_ id: UUID) {
        guard let idx = studyPlanner.subjects.firstIndex(where: { $0.id == id }) else { return }
        storage.removeStudyCover(filename: studyPlanner.subjects[idx].coverFilename)
        studyPlanner.subjects[idx].coverFilename = nil
        persistStudyPlanner()
    }

    public func deleteStudySubject(_ id: UUID) {
        if let existing = studyPlanner.subjects.first(where: { $0.id == id }) {
            storage.removeStudyCover(filename: existing.coverFilename)
        }
        studyPlanner.subjects.removeAll { $0.id == id }
        for idx in studyPlanner.tasks.indices where studyPlanner.tasks[idx].subjectId == id {
            studyPlanner.tasks[idx].subjectId = nil
        }
        for idx in studyPlanner.assessments.indices where studyPlanner.assessments[idx].subjectId == id {
            studyPlanner.assessments[idx].subjectId = nil
        }
        persistStudyPlanner()
        showToast("Removed")
    }

    public func studyTasks(on date: DateKey) -> [StudyTask] {
        studyPlanner.tasks
            .filter { $0.date == date }
            .sorted { a, b in
                if a.isCompleted != b.isCompleted { return !a.isCompleted }
                return a.createdAt < b.createdAt
            }
    }

    public func addStudyTask(_ task: StudyTask) {
        studyPlanner.tasks.append(task)
        persistStudyPlanner()
    }

    public func updateStudyTask(_ updated: StudyTask) {
        guard let idx = studyPlanner.tasks.firstIndex(where: { $0.id == updated.id }) else { return }
        studyPlanner.tasks[idx] = updated
        persistStudyPlanner()
    }

    public func toggleStudyTask(_ id: UUID) {
        guard let idx = studyPlanner.tasks.firstIndex(where: { $0.id == id }) else { return }
        studyPlanner.tasks[idx].isCompleted.toggle()
        persistStudyPlanner()
    }

    public func deleteStudyTask(_ id: UUID) {
        studyPlanner.tasks.removeAll { $0.id == id }
        persistStudyPlanner()
    }

    public func studyAssessments(on date: DateKey) -> [StudyAssessment] {
        studyPlanner.assessments
            .filter { $0.dueDate == date }
            .sorted { a, b in
                if a.isCompleted != b.isCompleted { return !a.isCompleted }
                return a.dueTime < b.dueTime
            }
    }

    public func sortedAssessments(kind: StudyAssessmentKind? = nil, includeCompleted: Bool = false) -> [StudyAssessment] {
        studyPlanner.assessments
            .filter { item in
                if let kind, item.kind != kind { return false }
                if !includeCompleted && item.isCompleted { return false }
                return true
            }
            .sorted { a, b in
                if a.isCompleted != b.isCompleted { return !a.isCompleted }
                if a.dueDate != b.dueDate { return a.dueDate < b.dueDate }
                if a.dueTime != b.dueTime { return a.dueTime < b.dueTime }
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
    }

    public func addStudyAssessment(_ assessment: StudyAssessment) {
        studyPlanner.assessments.append(assessment)
        persistStudyPlanner()
        showToast(assessment.kind == .exam ? "Exam added" : "Project added")
    }

    public func updateStudyAssessment(_ updated: StudyAssessment) {
        guard let idx = studyPlanner.assessments.firstIndex(where: { $0.id == updated.id }) else { return }
        studyPlanner.assessments[idx] = updated
        persistStudyPlanner()
    }

    public func toggleStudyAssessment(_ id: UUID) {
        guard let idx = studyPlanner.assessments.firstIndex(where: { $0.id == id }) else { return }
        studyPlanner.assessments[idx].isCompleted.toggle()
        persistStudyPlanner()
    }

    public func deleteStudyAssessment(_ id: UUID) {
        studyPlanner.assessments.removeAll { $0.id == id }
        persistStudyPlanner()
    }

    // MARK: - UI Layout & Visibility Preferences

    public func updateUIPreferences(_ update: (inout UIPreferences) -> Void) {
        let wasRemindersEnabled = config.uiPreferences.isSectionVisible(.reminders)
        let wasSoundEnabled = config.uiPreferences.reminderSoundEnabled
        update(&config.uiPreferences)
        if !config.uiPreferences.isSectionVisible(selectedSection) {
            selectedSection = .daily
        }
        let isRemindersEnabled = config.uiPreferences.isSectionVisible(.reminders)
        let isSoundEnabled = config.uiPreferences.reminderSoundEnabled
        if wasRemindersEnabled != isRemindersEnabled || wasSoundEnabled != isSoundEnabled {
            NotificationManager.shared.syncAll(
                reminders: isRemindersEnabled ? reminders : [],
                soundEnabled: isSoundEnabled
            )
        }
        persistConfig()
    }

    public func resetUIPreferences() {
        config.uiPreferences = .allVisible
        NotificationManager.shared.syncAll(reminders: reminders, soundEnabled: true)
        persistConfig()
        showToast("All sections shown")
    }

    // MARK: - Social Media Manager

    private func persistSocialPlanner() {
        do {
            try storage.saveSocialPlanner(socialPlanner)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save social media plans: \(error.localizedDescription)"
        }
    }

    public func socialPlans(on date: DateKey) -> [SocialContentPlan] {
        socialPlanner.plans
            .filter { $0.dueDate == date }
            .sorted { a, b in
                if a.isReadyToPublish != b.isReadyToPublish { return !a.isReadyToPublish }
                return a.createdAt < b.createdAt
            }
    }

    public func sortedSocialPlans(platform: String? = nil, includeReady: Bool = true) -> [SocialContentPlan] {
        socialPlanner.plans
            .filter { plan in
                if let platform, !platform.isEmpty, plan.platform.caseInsensitiveCompare(platform) != .orderedSame {
                    return false
                }
                if !includeReady && plan.isReadyToPublish {
                    return false
                }
                return true
            }
            .sorted { a, b in
                if a.isReadyToPublish != b.isReadyToPublish { return !a.isReadyToPublish }
                if a.dueDate != b.dueDate { return a.dueDate < b.dueDate }
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
    }

    public func addSocialPlan(_ plan: SocialContentPlan) {
        socialPlanner.plans.append(plan)
        persistSocialPlanner()
        showToast("Content plan added")
    }

    public func updateSocialPlan(_ updated: SocialContentPlan) {
        guard let idx = socialPlanner.plans.firstIndex(where: { $0.id == updated.id }) else { return }
        socialPlanner.plans[idx] = updated
        persistSocialPlanner()
    }

    public func toggleSocialStage(_ stage: SocialStage, on planId: UUID) {
        guard let idx = socialPlanner.plans.firstIndex(where: { $0.id == planId }) else { return }
        socialPlanner.plans[idx].toggleStage(stage)
        persistSocialPlanner()
    }

    public func deleteSocialPlan(_ id: UUID) {
        socialPlanner.plans.removeAll { $0.id == id }
        persistSocialPlanner()
    }

    // MARK: - Standalone Notes

    private func persistNotesIndex() {
        do {
            try storage.saveNotesIndex(notes)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save notes: \(error.localizedDescription)"
        }
    }

    public func sortedNotes(search: String = "", tag: String? = nil) -> [StandaloneNote] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return notes
            .filter { note in
                if let tag, !tag.isEmpty, note.tag.caseInsensitiveCompare(tag) != .orderedSame {
                    return false
                }
                if !query.isEmpty {
                    let body = noteBody(for: note.id)
                    let matches = note.title.localizedCaseInsensitiveContains(query)
                        || note.tag.localizedCaseInsensitiveContains(query)
                        || body.localizedCaseInsensitiveContains(query)
                    if !matches { return false }
                }
                return true
            }
            .sorted { a, b in
                if a.isPinned != b.isPinned { return a.isPinned }
                return a.updatedAt > b.updatedAt
            }
    }

    @discardableResult
    public func createNote(title: String = "", tag: String = "", body: String = "") -> StandaloneNote {
        let now = Date()
        let note = StandaloneNote(
            title: title,
            tag: tag,
            preview: StandaloneNote.makePreview(from: body),
            isPinned: false,
            createdAt: now,
            updatedAt: now
        )
        notes.insert(note, at: 0)
        noteBodyCache[note.id] = body
        if !body.isEmpty {
            try? storage.saveNoteBody(body, for: note.id)
        }
        persistNotesIndex()
        return note
    }

    public func updateNoteTitle(_ title: String, for id: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].title = title
        notes[idx].updatedAt = Date()
        persistNotesIndex()
    }

    public func updateNoteTag(_ tag: String, for id: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].tag = tag.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[idx].updatedAt = Date()
        persistNotesIndex()
    }

    public func toggleNotePinned(_ id: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].isPinned.toggle()
        persistNotesIndex()
    }

    public func noteBody(for id: UUID) -> String {
        if let cached = noteBodyCache[id] {
            return cached
        }
        let loaded = storage.loadNoteBody(for: id)
        noteBodyCache[id] = loaded
        return loaded
    }

    public func setNoteBody(_ text: String, for id: UUID) {
        noteBodyCache[id] = text
        if let idx = notes.firstIndex(where: { $0.id == id }) {
            notes[idx].preview = StandaloneNote.makePreview(from: text)
            notes[idx].updatedAt = Date()
        }
        noteSaveTask?.cancel()
        noteSaveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            self?.flushNoteBody(for: id)
        }
    }

    public func flushNoteBody(for id: UUID) {
        noteSaveTask?.cancel()
        noteSaveTask = nil
        let body = noteBodyCache[id] ?? ""
        do {
            try storage.saveNoteBody(body, for: id)
            try storage.saveNotesIndex(notes)
            lastSavedAt = Date()
            lastErrorMessage = nil
            refreshStats()
        } catch {
            lastErrorMessage = "Failed to save note: \(error.localizedDescription)"
        }
    }

    public func insertTimestampInNote(for id: UUID) {
        let existing = noteBody(for: id)
        let stamp = "[\(currentTimestampString(use24Hour: config.uiPreferences.use24HourTime))] "
        let updated: String
        if existing.isEmpty || existing.hasSuffix("\n") {
            updated = existing + stamp
        } else {
            updated = existing + "\n" + stamp
        }
        setNoteBody(updated, for: id)
        flushNoteBody(for: id)
    }

    public func deleteNote(_ id: UUID) {
        noteSaveTask?.cancel()
        noteSaveTask = nil
        notes.removeAll { $0.id == id }
        noteBodyCache.removeValue(forKey: id)
        storage.deleteNoteBody(for: id)
        persistNotesIndex()
        showToast("Note deleted")
    }
}
