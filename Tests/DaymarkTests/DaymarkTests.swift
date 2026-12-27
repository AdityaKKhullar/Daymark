import Foundation
import Testing
@testable import Daymark

struct DaymarkTests {
    private func makeTempStorage() throws -> (LocalStorage, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DaymarkTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (LocalStorage(rootURL: dir), dir)
    }

    @Test func quarterKeyMathAndParsing() {
        let q4 = QuarterKey(year: 2026, quarter: 4)
        #expect(q4.rawValue == "2026-Q4")
        #expect(q4.displayTitle == "Q4 2026")
        #expect(q4.adding(quarters: 1) == QuarterKey(year: 2027, quarter: 1))
        #expect(q4.adding(quarters: -4) == QuarterKey(year: 2025, quarter: 4))
        #expect(QuarterKey(rawValue: "2027-Q2") == QuarterKey(year: 2027, quarter: 2))
        #expect(QuarterKey(rawValue: "2027-Q5") == nil)
        #expect(QuarterKey(rawValue: "invalid") == nil)
    }

    @Test func localStorageRoundTripAndZipBackup() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let config = PlannerConfig.defaultConfig(today: DateKey("2026-12-25"))
        try storage.saveConfig(config)
        #expect(try storage.loadConfig() == config)

        let fixedDate = Date(timeIntervalSince1970: 1_798_180_000)
        let quarter = QuarterKey(year: 2026, quarter: 4)
        let goal = QuarterlyGoal(
            title: "Build Daymark",
            category: "Craft",
            milestones: [
                GoalMilestone(title: "Models", isCompleted: true),
                GoalMilestone(title: "Views", isCompleted: false)
            ],
            createdAt: fixedDate
        )
        #expect(goal.progressPercent == 50)
        let doc = QuarterDocument(quarter: quarter, focusTheme: "Keep it simple", goals: [goal])
        try storage.saveQuarter(doc)
        #expect(try storage.loadQuarter(quarter) == doc)
        #expect(storage.listStoredQuarters() == [quarter])

        let date = DateKey("2026-12-25")
        var daily = DailyRecord(
            date: date,
            todos: [TodoItem(title: "Write tests", isFocus: true, linkedGoalId: goal.id, createdAt: fixedDate)],
            events: [ImportantEvent(title: "Lunch", time: "12:30", notes: "Downtown")]
        )
        _ = daily.syncRoutineTemplates(with: config.routineItems)
        try storage.saveDaily(daily)
        #expect(try storage.loadDaily(for: date) == daily)

        try storage.saveJournal("**[12:46]** Started Daymark prototype.", for: date)
        #expect(try storage.loadJournal(for: date) == "**[12:46]** Started Daymark prototype.")

        let zipURL = tempDir.appendingPathComponent("backup.zip")
        try storage.exportZipBackup(to: zipURL)
        #expect(FileManager.default.fileExists(atPath: zipURL.path))
    }

    @Test func routineSyncPreservesHistoryAndRemovesUncheckedDeletedItems() {
        let m1 = RoutineTemplateItem(title: "Water", period: .morning)
        let m2 = RoutineTemplateItem(title: "Stretch", period: .morning)
        var record = DailyRecord(date: DateKey("2026-12-25"))
        let firstChanged = record.syncRoutineTemplates(with: [m1, m2])
        #expect(firstChanged)
        #expect(record.routineChecks.count == 2)

        record.routineChecks[0].isCompleted = true

        let m3 = RoutineTemplateItem(title: "Sunlight", period: .morning)
        let secondChanged = record.syncRoutineTemplates(with: [m3])
        #expect(secondChanged)

        #expect(Set(record.routineChecks.map(\.title)) == Set(["Water", "Sunlight"]))
    }

    @MainActor
    @Test func plannerStoreHabitsStreaksAndCarryOver() throws {
        let (_, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let day1 = DateKey("2026-12-23")
        let day2 = DateKey("2026-12-24")
        let day3 = DateKey("2026-12-25")

        let habit = HabitDefinition(name: "Read", color: .slate, schedule: .daily, createdOn: day1)
        store.config.habits = [habit]
        store.toggleHabit(habit.id, on: day1)
        store.toggleHabit(habit.id, on: day2)
        #expect(store.habitStreak(for: habit, endingOn: day3) == 2)
        store.toggleHabit(habit.id, on: day3)
        #expect(store.habitStreak(for: habit, endingOn: day3) == 3)

        store.addTodo(title: "Finish outline", isFocus: true, on: day2)
        store.addTodo(title: "Already done", isFocus: false, on: day2)
        let doneId = store.dailyRecords[day2]!.todos[1].id
        store.toggleTodo(doneId, on: day2)

        let candidate = store.unfinishedTodosFromPreviousDay(before: day3)
        #expect(candidate?.date == day2)
        #expect(candidate?.items.map(\.title) == ["Finish outline"])

        store.carryOverUnfinishedTodos(from: day2, to: day3)
        #expect(store.dailyRecords[day3]?.todos.map(\.title) == ["Finish outline"])
    }

    @MainActor
    @Test func weeklyMaintenanceAutoPopulatesOnConfiguredDayAndBackfillsOldJSON() throws {
        let (_, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Backward-compatibility: decode legacy config & daily JSON lacking weekly fields.
        let legacyConfigJSON = """
        {
          "schemaVersion": 1,
          "routineItems": [],
          "habits": []
        }
        """.data(using: .utf8)!
        let decodedConfig = try JSONDecoder().decode(PlannerConfig.self, from: legacyConfigJSON)
        #expect(decodedConfig.weeklyMaintenanceDay == WeekdayOption.sunday.rawValue)
        #expect(!decodedConfig.weeklyMaintenanceItems.isEmpty)

        let legacyDailyJSON = """
        {
          "schemaVersion": 1,
          "date": { "rawValue": "2026-12-25" },
          "todos": [],
          "events": [],
          "routineChecks": [],
          "completedHabitIds": []
        }
        """.data(using: .utf8)!
        let decodedDaily = try JSONDecoder().decode(DailyRecord.self, from: legacyDailyJSON)
        #expect(decodedDaily.weeklyMaintenanceChecks.isEmpty)

        // 2026-12-25 is Friday; 2026-12-27 is Sunday.
        let store = PlannerStore(customRootURL: tempDir)
        let friday = DateKey("2026-12-25")
        let sunday = DateKey("2026-12-27")

        #expect(!store.shouldShowWeeklyMaintenance(on: friday))
        #expect(store.shouldShowWeeklyMaintenance(on: sunday))

        let sundayRecord = store.ensureDailyRecord(for: sunday)
        #expect(sundayRecord.weeklyMaintenanceChecks.count == store.config.weeklyMaintenanceItems.count)

        let firstId = sundayRecord.weeklyMaintenanceChecks[0].id
        store.toggleWeeklyMaintenanceCheck(firstId, on: sunday)
        #expect(store.dailyRecords[sunday]?.weeklyMaintenanceChecks[0].isCompleted == true)

        // Switching to Monday preserves completed Sunday items for history.
        store.setWeeklyMaintenanceDay(.monday)
        _ = store.ensureDailyRecord(for: sunday)
        #expect(store.shouldShowWeeklyMaintenance(on: sunday))
        #expect(store.shouldShowWeeklyMaintenance(on: DateKey("2026-12-28")))
        #expect(store.dailyRecords[sunday]?.weeklyMaintenanceChecks.count == 1)
        #expect(store.dailyRecords[sunday]?.weeklyMaintenanceChecks[0].isCompleted == true)
    }

    @MainActor
    @Test func journalPhotoStorageCaptionStatsAndZipBackup() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let date = DateKey("2026-12-27")

        // Create a temporary source image file outside the Daymark folder
        let sourceImage = tempDir.appendingPathComponent("sample.png")
        let dummyBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        try dummyBytes.write(to: sourceImage)

        store.addJournalPhotos(from: [sourceImage], on: date)
        let attached = store.journalPhotos(on: date)
        #expect(attached.count == 1)
        #expect(store.hasEntries(on: date))

        let savedURL = store.photoURL(for: attached[0], on: date)
        #expect(FileManager.default.fileExists(atPath: savedURL.path))
        #expect(store.storageStats.photoFileCount == 1)

        // Caption update persists
        store.updateJournalPhotoCaption(attached[0].id, caption: "Morning walk", on: date)
        #expect(store.journalPhotos(on: date)[0].caption == "Morning walk")

        // Zip backup includes the photos folder & image file
        let zipURL = tempDir.appendingPathComponent("with-photos.zip")
        try storage.exportZipBackup(to: zipURL)
        #expect(FileManager.default.fileExists(atPath: zipURL.path))

        // Verify zip contains the attached photo
        let listProc = Process()
        let pipe = Pipe()
        listProc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        listProc.arguments = ["-l", zipURL.path]
        listProc.standardOutput = pipe
        try listProc.run()
        listProc.waitUntilExit()
        let listing = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        #expect(listing.contains("photos/2026-12-27/\(attached[0].filename)"))

        // Deleting removes both metadata and file on disk
        store.deleteJournalPhoto(attached[0].id, on: date)
        #expect(store.journalPhotos(on: date).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: savedURL.path))
        #expect(store.storageStats.photoFileCount == 0)
    }

    @MainActor
    @Test func financesSortingINRFormattingAndSubscriptionPropagation() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // MonthKey math & clamping
        let dec = MonthKey(year: 2026, month: 12)
        let jan = dec.adding(months: 1)
        let feb = jan.adding(months: 1)
        #expect(jan == MonthKey(year: 2027, month: 1))
        #expect(feb.dateKey(clampingDay: 31) == DateKey("2027-02-28"))
        #expect(MonthKey.monthsInQuarter(dec.quarterKey).count == 3)

        // Indian & International comma / compact notation formatting
        #expect(FinanceFormatter.inr(125000) == "₹1,25,000")
        #expect(FinanceFormatter.format(12_500_000, currency: .inr, numberSystem: .indian) == "₹1,25,00,000")
        #expect(FinanceFormatter.compactINR(250000) == "₹2.5L")
        #expect(FinanceFormatter.compact(12_500_000, currency: .inr, numberSystem: .indian) == "₹1.2Cr" || FinanceFormatter.compact(12_500_000, currency: .inr, numberSystem: .indian) == "₹1.3Cr")
        #expect(FinanceFormatter.format(12_500_000, currency: .inr, numberSystem: .international) == "₹12,500,000")
        #expect(FinanceFormatter.compact(12_500_000, currency: .inr, numberSystem: .international) == "₹12.5M")
        #expect(FinanceFormatter.format(1250, currency: .usd, numberSystem: .international) == "$1,250")
        #expect(FinanceFormatter.compact(2_500_000_000, currency: .usd, numberSystem: .international) == "$2.5B")
        #expect(FinanceFormatter.format(1250.5, currency: .jpy) == "¥1,250" || FinanceFormatter.format(1250.5, currency: .jpy) == "¥1,251")
        #expect(FinanceFormatter.parseSignedAmount("$1,250.50") == 1250.50)

        let store = PlannerStore(customRootURL: tempDir)
        #expect(store.financeSettings.hasSelectedCurrency == false)
        store.completeFinanceCurrencySetup(.usd, numberSystem: .international)
        #expect(store.financeSettings.hasSelectedCurrency == true)
        #expect(store.financeSettings.currency == .usd)
        #expect(store.financeSettings.numberSystem == .international)

        // Legacy finance settings JSON without hasSelectedCurrency skips prompt
        let legacyFinanceSettingsJSON = """
        { "schemaVersion": 1, "currencyCode": "INR" }
        """.data(using: .utf8)!
        let decodedLegacySettings = try JSONDecoder().decode(FinanceSettings.self, from: legacyFinanceSettingsJSON)
        #expect(decodedLegacySettings.hasSelectedCurrency == true)

        // Reset back to INR for subsequent INR assertions
        store.completeFinanceCurrencySetup(.inr, numberSystem: .indian)

        let e1 = FinanceEntry(kind: .expense, title: "Lunch", amount: 350, category: "Food & Dining", paymentMethodId: "cash", date: DateKey("2026-12-05"))
        let e2 = FinanceEntry(kind: .expense, title: "Flight", amount: 6500, category: "Travel", paymentMethodId: "creditCard", date: DateKey("2026-12-20"))
        let e3 = FinanceEntry(kind: .income, title: "Salary", amount: 120000, category: "Salary", paymentMethodId: "bank", date: DateKey("2026-12-01"))

        store.addFinanceEntry(e1)
        store.addFinanceEntry(e2)
        store.addFinanceEntry(e3)

        let decDoc = store.ensureFinanceMonth(dec)
        #expect(decDoc.totalIncome == 120000)
        #expect(decDoc.totalExpenses == 6850)
        #expect(decDoc.netBalance == 113150)

        // Sorting checks
        #expect(MonthFinanceDocument.sortEntries(decDoc.entries, by: .dateAscending, settings: store.financeSettings).first?.title == "Salary")
        #expect(MonthFinanceDocument.sortEntries(decDoc.entries, by: .dateDescending, settings: store.financeSettings).first?.title == "Flight")
        #expect(MonthFinanceDocument.sortEntries(decDoc.entries, by: .category, settings: store.financeSettings).first?.category == "Food & Dining")
        #expect(MonthFinanceDocument.sortEntries(decDoc.entries, by: .paymentModeDescending, settings: store.financeSettings).first?.paymentMethodId == "bank")

        // Initial balance (including negative debit balance) + custom mode check
        var cardMode = store.financeSettings.paymentMode(for: "creditCard")!
        cardMode.initialBalance = -10000
        store.updatePaymentMode(cardMode)
        #expect(store.currentBalance(for: cardMode) == -16500)

        var bankMode = store.financeSettings.paymentMode(for: "bank")!
        bankMode.initialBalance = 50000
        store.updatePaymentMode(bankMode)
        #expect(store.currentBalance(for: bankMode) == 170000)

        // Signed rupee parsing check
        #expect(FinanceFormatter.parseSignedAmount("-15,000") == -15000)
        #expect(FinanceFormatter.parseSignedAmount("₹2,500.50") == 2500.50)

        // Custom categories round-trip persistence
        store.addExpenseCategory("Pets")
        store.addIncomeCategory("Dividend")
        let reloadedSettings = try storage.loadFinanceSettings()
        #expect(reloadedSettings?.expenseCategories.contains("Pets") == true)
        #expect(reloadedSettings?.incomeCategories.contains("Dividend") == true)

        // Subscriptions auto-populate in start month & future months (with Feb clamping)
        let sub = SubscriptionItem(name: "Netflix", amount: 649, paymentMethodId: "creditCard", dueDay: 31, startMonth: dec)
        store.addSubscription(sub)
        #expect(store.ensureFinanceMonth(dec).entries.contains { $0.subscriptionId == sub.id })
        let febDoc = store.ensureFinanceMonth(feb, persistIfChanged: true)
        let febSub = febDoc.entries.first { $0.subscriptionId == sub.id }
        #expect(febSub?.date == DateKey("2027-02-28"))

        // Round-trip persistence check
        #expect(try storage.loadSubscriptions().count == 1)
        #expect(try storage.loadFinanceMonth(feb)?.entries.contains { $0.subscriptionId == sub.id } == true)

        // Deleting removes subscription & cleans current/future entries
        store.deleteSubscription(sub.id)
        #expect(store.subscriptions.isEmpty)
        #expect(!store.ensureFinanceMonth(feb).entries.contains { $0.subscriptionId == sub.id })

        // Carry-forward positive balance from Dec -> Jan
        // Initial balances: bank (+50000) + card (-10000) = +40000
        // Dec net: +120000 - 6850 = +113150 -> Closing Dec = +153150
        #expect(store.carriedForwardBalance(into: dec) == 40000)
        #expect(store.closingBalance(for: dec) == 153150)
        #expect(store.carriedForwardBalance(into: jan) == 153150)

        // Carry-forward negative balance from Jan -> Feb
        store.addFinanceEntry(FinanceEntry(kind: .expense, title: "Large purchase", amount: 200000, category: "Other", paymentMethodId: "bank", date: DateKey("2027-01-10")))
        #expect(store.closingBalance(for: jan) == -46850)
        #expect(store.carriedForwardBalance(into: feb) == -46850)
        #expect(store.balance(for: bankMode, through: jan) == -30000)

        // Turning off carry-forward isolates each month cleanly
        store.setCarryForwardMonthlyBalance(false)
        #expect(store.carriedForwardBalance(into: feb) == 0)
        #expect(store.closingBalance(for: jan) == -200000)
    }

    @MainActor
    @Test func customRecurringRemindersPersistenceAndTriggers() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let daily = CustomReminder(title: "Morning review", hour: 9, minute: 0, repeatRule: .daily)
        let weekdays = CustomReminder(title: "Deep work", hour: 10, minute: 30, repeatRule: .weekdays)
        let weekly = CustomReminder(title: "Weekly reset", hour: 19, minute: 0, repeatRule: .weekly, weekday: WeekdayOption.sunday.rawValue)
        let monthly = CustomReminder(title: "Pay credit card", hour: 11, minute: 0, repeatRule: .monthly, dayOfMonth: 5)

        #expect(daily.triggerDateComponents().count == 1)
        #expect(weekdays.triggerDateComponents().count == 5)
        #expect(weekly.triggerDateComponents().count == 1)
        #expect(weekly.triggerDateComponents().first?.weekday == 1)
        #expect(monthly.triggerDateComponents().first?.day == 5)
        #expect(weekly.scheduleDescription.contains("Every Sunday"))
        #expect(monthly.scheduleDescription.contains("Day 5"))

        store.addReminder(daily)
        store.addReminder(weekdays)
        store.addReminder(weekly)
        store.addReminder(monthly)

        let loaded = try storage.loadReminders()
        #expect(loaded.count == 4)

        store.toggleReminderEnabled(daily.id)
        #expect(store.reminders.first(where: { $0.id == daily.id })?.isEnabled == false)

        store.deleteReminder(monthly.id)
        #expect(try storage.loadReminders().count == 3)
    }

    @MainActor
    @Test func onboardingProfileDefaultsAndPersistence() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        #expect(store.needsOnboarding == true)
        #expect(store.profile.countryCode == "IN")
        #expect(store.profile.countryName == "India")
        #expect(UserProfile.allCountries().contains { $0.code == "IN" && $0.name == "India" })

        let avatarSrc = tempDir.appendingPathComponent("avatar-src.png")
        try Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]).write(to: avatarSrc)

        store.completeOnboarding(name: "Aditya", countryCode: "IN", countryName: "India", avatarSourceURL: avatarSrc)
        #expect(store.needsOnboarding == false)
        #expect(store.profile.hasAcceptedEULA == true)
        #expect(store.profile.initials == "A")
        #expect(store.profileAvatarURL != nil)

        let loaded = try storage.loadProfile()
        #expect(loaded?.name == "Aditya")
        #expect(loaded?.hasCompletedSetup == true)
        #expect(loaded?.countryCode == "IN")

        store.removeProfileAvatar()
        #expect(store.profileAvatarURL == nil)
    }

    @MainActor
    @Test func resetAllDataWipesStorageAndRestartsOnboarding() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        store.completeOnboarding(name: "Aditya", countryCode: "IN", countryName: "India", avatarSourceURL: nil)
        store.addTodo(title: "Sample task")
        store.addFinanceEntry(FinanceEntry(kind: .expense, title: "Tea", amount: 50, category: "Food & Dining", paymentMethodId: "cash"))
        store.addReminder(CustomReminder(title: "Check in"))
        store.setJournalText("Hello journal", for: .today())
        store.flushPendingJournalSave()

        #expect(store.needsOnboarding == false)
        #expect(try storage.loadProfile() != nil)
        #expect(try storage.loadReminders().count == 1)

        store.resetAllDataAndRestartSetup()

        #expect(store.needsOnboarding == true)
        #expect(store.profile.name.isEmpty)
        #expect(store.reminders.isEmpty)
        #expect(store.financeMonths.isEmpty)
        #expect(store.subscriptions.isEmpty)
        #expect(store.journalText(for: .today()).isEmpty)
        #expect(try storage.loadProfile() == nil)
        #expect(try storage.loadReminders().isEmpty)
    }

    @MainActor
    @Test func sipAutoRenewsWithInvestmentsCategoryAndStopsWhenModifiedOrDeletedFromLaterMonth() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let dec = MonthKey(year: 2026, month: 12)
        let jan = dec.adding(months: 1)
        let feb = jan.adding(months: 1)

        let sip = SIPItem(name: "Nifty 50 Index", amount: 10000, paymentMethodId: "bank", dueDay: 15, startMonth: dec)
        store.addSIP(sip)

        // Automatically added to Dec, Jan, and Feb with category "Investments"
        let decEntry = store.ensureFinanceMonth(dec).entries.first { $0.sipId == sip.id }
        #expect(decEntry?.category == "Investments")
        #expect(decEntry?.amount == 10000)
        #expect(store.ensureFinanceMonth(jan, persistIfChanged: true).entries.contains { $0.sipId == sip.id })
        #expect(store.ensureFinanceMonth(feb, persistIfChanged: true).entries.contains { $0.sipId == sip.id })
        #expect(try storage.loadSIPs().count == 1)

        // Modifying from Jan stops recurrence after Dec (Jan gets standalone modified entry, Feb is removed)
        var modified = sip
        modified.amount = 15000
        store.updateSIP(modified, from: jan)

        #expect(store.activeSIPs(in: dec).count == 1)
        #expect(store.activeSIPs(in: jan).isEmpty)
        #expect(store.activeSIPs(in: feb).isEmpty)
        #expect(store.ensureFinanceMonth(dec).entries.first(where: { $0.sipId == sip.id })?.amount == 10000)
        #expect(store.ensureFinanceMonth(jan).entries.first(where: { $0.title == "Nifty 50 Index" })?.amount == 15000)
        #expect(!store.ensureFinanceMonth(feb).entries.contains { $0.sipId == sip.id })

        // Deleting a second SIP from a later month stops future recurrence while preserving start month
        let sip2 = SIPItem(name: "Gold ETF", amount: 2500, paymentMethodId: "bank", dueDay: 5, startMonth: dec)
        store.addSIP(sip2)
        _ = store.ensureFinanceMonth(jan, persistIfChanged: true)
        _ = store.ensureFinanceMonth(feb, persistIfChanged: true)

        store.deleteSIP(sip2.id, from: feb)
        #expect(store.ensureFinanceMonth(dec).entries.contains { $0.sipId == sip2.id })
        #expect(store.ensureFinanceMonth(jan).entries.contains { $0.sipId == sip2.id })
        #expect(!store.ensureFinanceMonth(feb).entries.contains { $0.sipId == sip2.id })
    }

    @MainActor
    @Test func readingListNotesAndYearlyOverview() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let book1 = BookItem(
            title: "Meditations",
            author: "Marcus Aurelius",
            genre: "Philosophy",
            status: .reading,
            startDate: DateKey("2026-12-01"),
            plannedEndDate: DateKey("2026-12-30"),
            addedOn: DateKey("2026-12-01")
        )
        let book2 = BookItem(
            title: "The Psychology of Money",
            author: "Morgan Housel",
            genre: "Finance",
            status: .finished,
            startDate: DateKey("2026-11-01"),
            plannedEndDate: DateKey("2026-11-20"),
            finishedDate: DateKey("2026-11-18"),
            addedOn: DateKey("2026-10-15")
        )

        store.addBook(book1)
        store.addBook(book2)
        #expect(store.booksAddedCount(in: 2026) == 2)
        #expect(store.booksReadCount(in: 2026) == 1)
        #expect(try storage.loadReadingList().count == 2)

        store.setBookNotes("Control what you can control.", for: book1.id)
        store.flushBookNotes(for: book1.id)
        #expect(store.bookNotes(for: book1.id) == "Control what you can control.")
        #expect(storage.loadBookNotes(for: book1.id) == "Control what you can control.")
        #expect(store.books.first(where: { $0.id == book1.id })?.hasNotes == true)

        store.toggleBookFinished(book1.id)
        #expect(store.booksReadCount(in: 2026) == 2)

        // Quarter & month sorting keys
        #expect(book2.sortMonth == MonthKey(year: 2026, month: 11))
        #expect(book2.sortQuarter == QuarterKey(year: 2026, quarter: 4))
        let q1Book = BookItem(title: "Dune", startDate: DateKey("2026-02-10"), addedOn: DateKey("2026-02-01"))
        #expect(q1Book.sortMonth == MonthKey(year: 2026, month: 2))
        #expect(q1Book.sortQuarter == QuarterKey(year: 2026, quarter: 1))

        // Book cover attach, load, legacy JSON decode, and delete cleanup
        let coverSrc = tempDir.appendingPathComponent("book-cover.png")
        try Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]).write(to: coverSrc)
        store.setBookCover(book1.id, from: coverSrc)
        let savedBookCover = store.bookCoverURL(for: store.books.first(where: { $0.id == book1.id })!)
        #expect(savedBookCover != nil)
        #expect(FileManager.default.fileExists(atPath: savedBookCover!.path))

        let legacyBookJSON = """
        { "id": "\(UUID().uuidString)", "title": "Legacy Book" }
        """.data(using: .utf8)!
        let decodedLegacyBook = try JSONDecoder().decode(BookItem.self, from: legacyBookJSON)
        #expect(decodedLegacyBook.coverFilename == nil)

        store.deleteBook(book1.id)
        #expect(store.books.count == 1)
        #expect(storage.loadBookNotes(for: book1.id).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: savedBookCover!.path))
    }

    @MainActor
    @Test func instalmentsAutoPopulateThroughEndMonthAndStopAfter() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let dec = MonthKey(year: 2026, month: 12)
        let jan = dec.adding(months: 1)
        let feb = jan.adding(months: 1)
        let mar = feb.adding(months: 1)

        let item = InstalmentItem(
            name: "MacBook Pro EMI",
            amount: 12000,
            category: "Electronics",
            paymentMethodId: "creditCard",
            dueDay: 31,
            startMonth: dec,
            endMonth: feb
        )
        #expect(item.totalMonths == 3)
        #expect(item.instalmentNumber(in: dec) == 1)
        #expect(item.instalmentNumber(in: jan) == 2)
        #expect(item.instalmentNumber(in: feb) == 3)
        #expect(item.instalmentNumber(in: mar) == nil)
        #expect(item.totalPayable == 36000)

        store.addInstalment(item)

        // Populated in Dec, Jan, Feb with chosen category & payment method and Feb clamping
        let decEntry = store.ensureFinanceMonth(dec).entries.first { $0.instalmentId == item.id }
        let janEntry = store.ensureFinanceMonth(jan).entries.first { $0.instalmentId == item.id }
        let febEntry = store.ensureFinanceMonth(feb).entries.first { $0.instalmentId == item.id }
        #expect(decEntry?.category == "Electronics")
        #expect(decEntry?.paymentMethodId == "creditCard")
        #expect(janEntry?.amount == 12000)
        #expect(febEntry?.date == DateKey("2027-02-28"))

        // Does NOT appear after endMonth
        #expect(!store.ensureFinanceMonth(mar).entries.contains { $0.instalmentId == item.id })
        #expect(store.activeInstalments(in: feb).count == 1)
        #expect(store.activeInstalments(in: mar).isEmpty)
        #expect(try storage.loadInstalments().count == 1)

        // Shortening endMonth removes out-of-range entries automatically
        var shortened = item
        shortened.endMonth = jan
        store.updateInstalment(shortened)
        #expect(store.ensureFinanceMonth(jan).entries.contains { $0.instalmentId == item.id })
        #expect(!store.ensureFinanceMonth(feb).entries.contains { $0.instalmentId == item.id })

        // Deleting cleans up stored instalment and its generated entries
        store.deleteInstalment(item.id)
        #expect(store.instalments.isEmpty)
        #expect(try storage.loadInstalments().isEmpty)
        #expect(!store.ensureFinanceMonth(dec).entries.contains { $0.instalmentId == item.id })
        #expect(!store.ensureFinanceMonth(jan).entries.contains { $0.instalmentId == item.id })
    }

    @MainActor
    @Test func studyPlannerSemestersSubjectsTasksAssessmentsAndReset() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let sem = StudySemester(
            name: "Semester 4",
            startDate: DateKey("2026-08-01"),
            endDate: DateKey("2026-12-31")
        )
        #expect(sem.status(on: DateKey("2026-07-15")) == .upcoming)
        #expect(sem.status(on: DateKey("2026-10-15")) == .active)
        #expect(sem.status(on: DateKey("2027-01-10")) == .completed)
        store.addSemester(sem)
        #expect(store.activeSemester(on: DateKey("2026-12-27"))?.id == sem.id)

        let coreSub = StudySubject(
            name: "Algorithms",
            code: "CS 301",
            credits: "4",
            kind: .core,
            semesterId: sem.id,
            color: .sage,
            meetingDays: ["Monday", "Wednesday", "Friday"],
            timeSlot: "9:30 AM to 10:30 AM",
            periodLabel: "Period 1"
        )
        let extraCourse = StudySubject(name: "Rust Systems", code: "Online", kind: .extra, color: .slate)
        store.addStudySubject(coreSub)
        store.addStudySubject(extraCourse)
        #expect(store.coreSubjects(semesterId: sem.id).count == 1)
        #expect(store.extraCourses.count == 1)

        // Cover photo attach, persist, and cleanup on delete
        let sampleCover = tempDir.appendingPathComponent("cover.png")
        try Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]).write(to: sampleCover)
        store.setStudySubjectCover(coreSub.id, from: sampleCover)
        let savedCoverURL = store.studyCoverURL(for: store.studySubject(for: coreSub.id)!)
        #expect(savedCoverURL != nil)
        #expect(FileManager.default.fileExists(atPath: savedCoverURL!.path))

        // Backward-compatibility decode check for subjects without cover/schedule fields
        let legacySubjectJSON = """
        { "id": "\(UUID().uuidString)", "name": "History" }
        """.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(StudySubject.self, from: legacySubjectJSON)
        #expect(decodedLegacy.meetingDays.isEmpty)
        #expect(decodedLegacy.coverFilename == nil)
        #expect(decodedLegacy.periodLabel.isEmpty)

        let day = DateKey("2026-12-28")
        let task = StudyTask(title: "Revise dynamic programming", date: day, subjectId: coreSub.id)
        store.addStudyTask(task)
        #expect(store.studyTasks(on: day).count == 1)
        store.toggleStudyTask(task.id)
        #expect(store.studyTasks(on: day).first?.isCompleted == true)

        let exam = StudyAssessment(title: "Midterm Exam", kind: .exam, subjectId: coreSub.id, dueDate: DateKey("2026-12-30"), dueTime: "09:30")
        let project = StudyAssessment(title: "Compiler Project", kind: .project, subjectId: coreSub.id, dueDate: DateKey("2027-01-05"))
        store.addStudyAssessment(exam)
        store.addStudyAssessment(project)
        #expect(exam.countdownLabel(from: DateKey("2026-12-27")) == "In 3 days")
        #expect(store.sortedAssessments().map(\.title) == ["Midterm Exam", "Compiler Project"])
        #expect(store.sortedAssessments(kind: .project).count == 1)

        // Persistence round-trip check
        let loaded = try storage.loadStudyPlanner()
        #expect(loaded.semesters.count == 1)
        #expect(loaded.subjects.count == 2)
        #expect(loaded.tasks.count == 1)
        #expect(loaded.assessments.count == 2)

        // Deleting semester detaches subjects rather than deleting them
        store.deleteSemester(sem.id)
        #expect(store.studyPlanner.subjects.first(where: { $0.id == coreSub.id })?.semesterId == nil)

        // Deleting subject detaches linked tasks & assessments and removes cover photo
        store.deleteStudySubject(coreSub.id)
        #expect(store.studyTasks(on: day).first?.subjectId == nil)
        #expect(store.sortedAssessments(kind: .exam).first?.subjectId == nil)
        #expect(!FileManager.default.fileExists(atPath: savedCoverURL!.path))

        // Reset wipes Study Planner cleanly
        store.resetAllDataAndRestartSetup()
        #expect(store.studyPlanner.subjects.isEmpty)
        #expect(store.studyPlanner.tasks.isEmpty)
        #expect(store.studyPlanner.assessments.isEmpty)
        #expect(try storage.loadStudyPlanner().subjects.isEmpty)
    }

    @MainActor
    @Test func uiPreferencesTogglePersistAndFallbackToDaily() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Legacy config without uiPreferences defaults to all visible
        let legacyConfigJSON = """
        { "schemaVersion": 1, "routineItems": [], "habits": [] }
        """.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(PlannerConfig.self, from: legacyConfigJSON)
        #expect(decodedLegacy.uiPreferences == .allVisible)

        let store = PlannerStore(customRootURL: tempDir)
        store.selectedSection = .study
        store.updateUIPreferences { prefs in
            prefs.showSidebarCalendar = false
            prefs.showDailyTodos = false
            prefs.showDailyWeeklyMaintenance = false
            prefs.showStudyTimetable = false
            prefs.setSectionVisible(.study, false)
            prefs.setSectionVisible(.daily, false) // Today cannot be hidden
        }

        // Hiding active section falls back to Today
        #expect(store.selectedSection == .daily)
        #expect(store.config.uiPreferences.isSectionVisible(.daily) == true)
        #expect(store.config.uiPreferences.isSectionVisible(.study) == false)

        // Persisted to config.json
        let reloaded = try storage.loadConfig()
        #expect(reloaded?.uiPreferences.showSidebarCalendar == false)
        #expect(reloaded?.uiPreferences.showDailyTodos == false)
        #expect(reloaded?.uiPreferences.showDailyWeeklyMaintenance == false)
        #expect(reloaded?.uiPreferences.showStudyTimetable == false)
        #expect(reloaded?.uiPreferences.isSectionVisible(.study) == false)

        // Persist additional page defaults (Reading, Social, Menu Bar, Time Format, Reminders)
        store.updateUIPreferences { prefs in
            prefs.readingAnnualGoal = 24
            prefs.readingDefaultSort = "quarterAscending"
            prefs.menuBarTaskLimit = 5
            prefs.menuBarEventLimit = 4
            prefs.use24HourTime = false
            prefs.reminderSoundEnabled = false
            prefs.showJournalWordCount = false
            prefs.showTodoCarryOver = false
            prefs.socialPlatforms.append("Threads")
        }
        let reloadedDefaults = try storage.loadConfig()?.uiPreferences
        #expect(reloadedDefaults?.readingAnnualGoal == 24)
        #expect(reloadedDefaults?.readingDefaultSort == "quarterAscending")
        #expect(reloadedDefaults?.menuBarTaskLimit == 5)
        #expect(reloadedDefaults?.menuBarEventLimit == 4)
        #expect(reloadedDefaults?.use24HourTime == false)
        #expect(reloadedDefaults?.reminderSoundEnabled == false)
        #expect(reloadedDefaults?.showJournalWordCount == false)
        #expect(reloadedDefaults?.showTodoCarryOver == false)
        #expect(reloadedDefaults?.socialPlatforms.contains("Threads") == true)

        let fixedTime = Date(timeIntervalSince1970: 1_798_180_000)
        #expect(currentTimestampString(date: fixedTime, use24Hour: true).contains(":") )
        #expect(currentTimestampString(date: fixedTime, use24Hour: false).contains("M"))

        // Show All restores everything
        store.resetUIPreferences()
        #expect(store.config.uiPreferences == .allVisible)
    }

    @MainActor
    @Test func socialMediaManagerPlansStagesPersistenceAndReset() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let due = DateKey("2026-12-30")
        let plan = SocialContentPlan(
            title: "Daymark Tour Video",
            platform: "YouTube",
            planningDone: true,
            scriptingDone: true,
            notes: "Cover study planner & finances",
            dueDate: due
        )
        #expect(plan.completedStageCount == 2)
        #expect(plan.isReadyToPublish == false)
        #expect(plan.countdownLabel(from: DateKey("2026-12-27")) == "In 3 days")

        store.addSocialPlan(plan)
        #expect(store.socialPlans(on: due).count == 1)
        #expect(try storage.loadSocialPlanner().plans.count == 1)

        // Toggle remaining 3 ticks -> Ready to Publish
        store.toggleSocialStage(.recording, on: plan.id)
        store.toggleSocialStage(.edited, on: plan.id)
        store.toggleSocialStage(.thumbnailAndDescription, on: plan.id)
        let updated = store.socialPlans(on: due).first
        #expect(updated?.completedStageCount == 5)
        #expect(updated?.isReadyToPublish == true)
        #expect(updated?.countdownLabel(from: DateKey("2026-12-27")) == "Ready")

        // Filter excludes ready when requested
        #expect(store.sortedSocialPlans(platform: "YouTube", includeReady: true).count == 1)
        #expect(store.sortedSocialPlans(platform: "YouTube", includeReady: false).isEmpty)

        // Reset wipes social plans cleanly
        store.resetAllDataAndRestartSetup()
        #expect(store.socialPlanner.plans.isEmpty)
        #expect(try storage.loadSocialPlanner().plans.isEmpty)
    }

    @MainActor
    @Test func standaloneNotesCreatePersistPinConvertAndReset() throws {
        let (storage, tempDir) = try makeTempStorage()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = PlannerStore(customRootURL: tempDir)
        let n1 = store.createNote(title: "Project Kickoff", tag: "Work", body: "Prepare architecture doc\nCheck timeline")
        let n2 = store.createNote(title: "Grocery List", tag: "Personal", body: "Coffee beans\nOat milk")

        #expect(store.notes.count == 2)
        #expect(n1.preview == "Prepare architecture doc")
        #expect(store.noteBody(for: n1.id).contains("architecture"))

        store.toggleNotePinned(n1.id)
        #expect(store.sortedNotes().first?.id == n1.id)
        #expect(store.sortedNotes(search: "oat").first?.id == n2.id)
        #expect(store.sortedNotes(tag: "Work").map(\.id) == [n1.id])

        // Timestamp insertion uses configured format
        store.insertTimestampInNote(for: n1.id)
        store.flushNoteBody(for: n1.id)
        #expect(storage.loadNoteBody(for: n1.id).contains("["))
        #expect(try storage.loadNotesIndex().count == 2)

        // Delete removes both metadata and markdown file
        store.deleteNote(n2.id)
        #expect(store.notes.count == 1)
        #expect(storage.loadNoteBody(for: n2.id).isEmpty)

        // Reset wipes notes cleanly
        store.resetAllDataAndRestartSetup()
        #expect(store.notes.isEmpty)
        #expect(try storage.loadNotesIndex().isEmpty)
    }
}
