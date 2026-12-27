import Foundation

public struct StorageStats: Sendable, Equatable {
    public var dailyFileCount: Int
    public var journalFileCount: Int
    public var goalFileCount: Int
    public var photoFileCount: Int
    public var totalBytes: Int64

    public init(
        dailyFileCount: Int = 0,
        journalFileCount: Int = 0,
        goalFileCount: Int = 0,
        photoFileCount: Int = 0,
        totalBytes: Int64 = 0
    ) {
        self.dailyFileCount = dailyFileCount
        self.journalFileCount = journalFileCount
        self.goalFileCount = goalFileCount
        self.photoFileCount = photoFileCount
        self.totalBytes = totalBytes
    }

    public var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useBytes]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: totalBytes)
    }
}

public final class LocalStorage: Sendable {
    public let rootURL: URL

    public var configURL: URL { rootURL.appendingPathComponent("config.json") }
    public var goalsDirectory: URL { rootURL.appendingPathComponent("goals", isDirectory: true) }
    public var dailyDirectory: URL { rootURL.appendingPathComponent("daily", isDirectory: true) }
    public var journalDirectory: URL { rootURL.appendingPathComponent("journal", isDirectory: true) }
    public var photosDirectory: URL { rootURL.appendingPathComponent("photos", isDirectory: true) }
    public var financesDirectory: URL { rootURL.appendingPathComponent("finances", isDirectory: true) }
    public var readingDirectory: URL { rootURL.appendingPathComponent("reading", isDirectory: true) }
    public var readingNotesDirectory: URL { readingDirectory.appendingPathComponent("notes", isDirectory: true) }
    public var readingCoversDirectory: URL { readingDirectory.appendingPathComponent("covers", isDirectory: true) }
    public var readingListURL: URL { readingDirectory.appendingPathComponent("books.json") }
    public var studyDirectory: URL { rootURL.appendingPathComponent("study", isDirectory: true) }
    public var studyCoversDirectory: URL { studyDirectory.appendingPathComponent("covers", isDirectory: true) }
    public var studyPlannerURL: URL { studyDirectory.appendingPathComponent("planner.json") }
    public var socialDirectory: URL { rootURL.appendingPathComponent("social", isDirectory: true) }
    public var socialPlansURL: URL { socialDirectory.appendingPathComponent("plans.json") }
    public var notesDirectory: URL { rootURL.appendingPathComponent("notes", isDirectory: true) }
    public var notesBodyDirectory: URL { notesDirectory.appendingPathComponent("body", isDirectory: true) }
    public var notesIndexURL: URL { notesDirectory.appendingPathComponent("index.json") }
    public var subscriptionsURL: URL { financesDirectory.appendingPathComponent("subscriptions.json") }
    public var sipsURL: URL { financesDirectory.appendingPathComponent("sips.json") }
    public var instalmentsURL: URL { financesDirectory.appendingPathComponent("instalments.json") }
    public var financeSettingsURL: URL { financesDirectory.appendingPathComponent("settings.json") }
    public var remindersURL: URL { rootURL.appendingPathComponent("reminders.json") }
    public var profileURL: URL { rootURL.appendingPathComponent("profile.json") }
    public var profileDirectory: URL { rootURL.appendingPathComponent("profile", isDirectory: true) }

    public static var defaultRootURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Daymark", isDirectory: true)
    }

    public init(rootURL: URL = LocalStorage.defaultRootURL) {
        self.rootURL = rootURL
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public func ensureDirectories() throws {
        let fm = FileManager.default
        for dir in [rootURL, goalsDirectory, dailyDirectory, journalDirectory, photosDirectory, financesDirectory, readingDirectory, readingNotesDirectory, readingCoversDirectory, studyDirectory, studyCoversDirectory, socialDirectory, notesDirectory, notesBodyDirectory] {
            if !fm.fileExists(atPath: dir.path) {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }
    }

    // MARK: - Config

    public func loadConfig() throws -> PlannerConfig? {
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: configURL)
        return try Self.makeDecoder().decode(PlannerConfig.self, from: data)
    }

    public func saveConfig(_ config: PlannerConfig) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(config)
        try data.write(to: configURL, options: .atomic)
    }

    // MARK: - Quarterly Goals

    public func goalURL(for quarter: QuarterKey) -> URL {
        goalsDirectory.appendingPathComponent("\(quarter.rawValue).json")
    }

    public func loadQuarter(_ quarter: QuarterKey) throws -> QuarterDocument? {
        let url = goalURL(for: quarter)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try Self.makeDecoder().decode(QuarterDocument.self, from: data)
    }

    public func saveQuarter(_ document: QuarterDocument) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(document)
        try data.write(to: goalURL(for: document.quarter), options: .atomic)
    }

    public func listStoredQuarters() -> [QuarterKey] {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: goalsDirectory.path) else {
            return []
        }
        return items
            .filter { $0.hasSuffix(".json") }
            .compactMap { name -> QuarterKey? in
                let stem = String(name.dropLast(5))
                return QuarterKey(rawValue: stem)
            }
            .sorted()
    }

    // MARK: - Daily Records

    public func dailyURL(for dateKey: DateKey) -> URL {
        dailyDirectory.appendingPathComponent("\(dateKey.rawValue).json")
    }

    public func loadDaily(for dateKey: DateKey) throws -> DailyRecord? {
        let url = dailyURL(for: dateKey)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try Self.makeDecoder().decode(DailyRecord.self, from: data)
    }

    public func saveDaily(_ record: DailyRecord) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(record)
        try data.write(to: dailyURL(for: record.date), options: .atomic)
    }

    public func loadAllDailies() -> [DateKey: DailyRecord] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dailyDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return [:]
        }
        let decoder = Self.makeDecoder()
        var result: [DateKey: DailyRecord] = [:]
        for url in urls where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url),
               let record = try? decoder.decode(DailyRecord.self, from: data) {
                result[record.date] = record
            }
        }
        return result
    }

    // MARK: - Journal (Plain Markdown)

    public func journalURL(for dateKey: DateKey) -> URL {
        journalDirectory.appendingPathComponent("\(dateKey.rawValue).md")
    }

    public func loadJournal(for dateKey: DateKey) throws -> String {
        let url = journalURL(for: dateKey)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return ""
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    public func saveJournal(_ text: String, for dateKey: DateKey) throws {
        try ensureDirectories()
        let url = journalURL(for: dateKey)
        let trimmedIsEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if trimmedIsEmpty {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            return
        }
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    public func listJournalDates() -> Set<DateKey> {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: journalDirectory.path) else {
            return []
        }
        return Set(items.filter { $0.hasSuffix(".md") }.map { DateKey(String($0.dropLast(3))) })
    }

    // MARK: - Journal Photos (photos/YYYY-MM-DD/<file>)

    public func photosDirectory(for dateKey: DateKey) -> URL {
        photosDirectory.appendingPathComponent(dateKey.rawValue, isDirectory: true)
    }

    public func photoURL(for photo: JournalPhoto, on dateKey: DateKey) -> URL {
        photosDirectory(for: dateKey).appendingPathComponent(photo.filename)
    }

    public func addPhoto(from sourceURL: URL, for dateKey: DateKey) throws -> JournalPhoto {
        let fm = FileManager.default
        let dayDir = photosDirectory(for: dateKey)
        if !fm.fileExists(atPath: dayDir.path) {
            try fm.createDirectory(at: dayDir, withIntermediateDirectories: true)
        }

        let ext = sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension.lowercased()
        let photoId = UUID()
        let shortId = photoId.uuidString.prefix(8).lowercased()
        let filename = "photo-\(shortId).\(ext)"
        let destinationURL = dayDir.appendingPathComponent(filename)

        let data = try Data(contentsOf: sourceURL)
        try data.write(to: destinationURL, options: .atomic)

        return JournalPhoto(id: photoId, filename: filename, caption: "", addedAt: Date())
    }

    public func deletePhoto(_ photo: JournalPhoto, for dateKey: DateKey) throws {
        let fm = FileManager.default
        let url = photoURL(for: photo, on: dateKey)
        if fm.fileExists(atPath: url.path) {
            try fm.removeItem(at: url)
        }
        let dayDir = photosDirectory(for: dateKey)
        if let remaining = try? fm.contentsOfDirectory(atPath: dayDir.path),
           remaining.filter({ !$0.hasPrefix(".") }).isEmpty {
            try? fm.removeItem(at: dayDir)
        }
    }

    // MARK: - Finances (finances/YYYY-MM.json & subscriptions.json)

    public func financeMonthURL(for month: MonthKey) -> URL {
        financesDirectory.appendingPathComponent("\(month.rawValue).json")
    }

    public func loadFinanceMonth(_ month: MonthKey) throws -> MonthFinanceDocument? {
        let url = financeMonthURL(for: month)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        let data = try Data(contentsOf: url)
        return try Self.makeDecoder().decode(MonthFinanceDocument.self, from: data)
    }

    public func saveFinanceMonth(_ document: MonthFinanceDocument) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(document)
        try data.write(to: financeMonthURL(for: document.month), options: .atomic)
    }

    public func listStoredFinanceMonths() -> [MonthKey] {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: financesDirectory.path) else {
            return []
        }
        return items
            .filter { $0.hasSuffix(".json") && $0 != "subscriptions.json" && $0 != "settings.json" && $0 != "sips.json" && $0 != "instalments.json" }
            .compactMap { MonthKey(rawValue: String($0.dropLast(5))) }
            .sorted()
    }

    public func loadFinanceSettings() throws -> FinanceSettings? {
        guard FileManager.default.fileExists(atPath: financeSettingsURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: financeSettingsURL)
        return try Self.makeDecoder().decode(FinanceSettings.self, from: data)
    }

    public func saveFinanceSettings(_ settings: FinanceSettings) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(settings)
        try data.write(to: financeSettingsURL, options: .atomic)
    }

    public func loadSubscriptions() throws -> [SubscriptionItem] {
        guard FileManager.default.fileExists(atPath: subscriptionsURL.path) else {
            return []
        }
        let data = try Data(contentsOf: subscriptionsURL)
        return try Self.makeDecoder().decode(SubscriptionDocument.self, from: data).items
    }

    public func saveSubscriptions(_ items: [SubscriptionItem]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(SubscriptionDocument(items: items))
        try data.write(to: subscriptionsURL, options: .atomic)
    }

    // MARK: - Systematic Investments Plan (finances/sips.json)

    public func loadSIPs() throws -> [SIPItem] {
        guard FileManager.default.fileExists(atPath: sipsURL.path) else {
            return []
        }
        let data = try Data(contentsOf: sipsURL)
        return try Self.makeDecoder().decode(SIPDocument.self, from: data).items
    }

    public func saveSIPs(_ items: [SIPItem]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(SIPDocument(items: items))
        try data.write(to: sipsURL, options: .atomic)
    }

    // MARK: - Instalments (finances/instalments.json)

    public func loadInstalments() throws -> [InstalmentItem] {
        guard FileManager.default.fileExists(atPath: instalmentsURL.path) else {
            return []
        }
        let data = try Data(contentsOf: instalmentsURL)
        return try Self.makeDecoder().decode(InstalmentDocument.self, from: data).items
    }

    public func saveInstalments(_ items: [InstalmentItem]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(InstalmentDocument(items: items))
        try data.write(to: instalmentsURL, options: .atomic)
    }

    // MARK: - Reading List (reading/books.json & reading/notes/<id>.md)

    public func loadReadingList() throws -> [BookItem] {
        guard FileManager.default.fileExists(atPath: readingListURL.path) else {
            return []
        }
        let data = try Data(contentsOf: readingListURL)
        return try Self.makeDecoder().decode(ReadingListDocument.self, from: data).books
    }

    public func saveReadingList(_ books: [BookItem]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(ReadingListDocument(books: books))
        try data.write(to: readingListURL, options: .atomic)
    }

    public func bookNotesURL(for bookId: UUID) -> URL {
        readingNotesDirectory.appendingPathComponent("\(bookId.uuidString.lowercased()).md")
    }

    public func loadBookNotes(for bookId: UUID) -> String {
        let url = bookNotesURL(for: bookId)
        guard FileManager.default.fileExists(atPath: url.path) else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    public func saveBookNotes(_ text: String, for bookId: UUID) throws {
        try ensureDirectories()
        let url = bookNotesURL(for: bookId)
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            return
        }
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    public func deleteBookNotes(for bookId: UUID) {
        let url = bookNotesURL(for: bookId)
        try? FileManager.default.removeItem(at: url)
    }

    public func bookCoverURL(filename: String) -> URL {
        readingCoversDirectory.appendingPathComponent(filename)
    }

    public func saveBookCover(for bookId: UUID, from sourceURL: URL) throws -> String {
        try ensureDirectories()
        let fm = FileManager.default
        let prefix = bookId.uuidString.lowercased()
        if let existing = try? fm.contentsOfDirectory(atPath: readingCoversDirectory.path) {
            for item in existing where item.lowercased().hasPrefix(prefix) {
                try? fm.removeItem(at: readingCoversDirectory.appendingPathComponent(item))
            }
        }
        let ext = sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension.lowercased()
        let filename = "\(prefix).\(ext)"
        let data = try Data(contentsOf: sourceURL)
        try data.write(to: readingCoversDirectory.appendingPathComponent(filename), options: .atomic)
        return filename
    }

    public func removeBookCover(filename: String?) {
        guard let filename else { return }
        try? FileManager.default.removeItem(at: bookCoverURL(filename: filename))
    }

    // MARK: - Study Planner (study/planner.json)

    public func loadStudyPlanner() throws -> StudyPlannerDocument {
        guard FileManager.default.fileExists(atPath: studyPlannerURL.path) else {
            return StudyPlannerDocument()
        }
        let data = try Data(contentsOf: studyPlannerURL)
        return try Self.makeDecoder().decode(StudyPlannerDocument.self, from: data)
    }

    public func saveStudyPlanner(_ document: StudyPlannerDocument) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(document)
        try data.write(to: studyPlannerURL, options: .atomic)
    }

    public func studyCoverURL(filename: String) -> URL {
        studyCoversDirectory.appendingPathComponent(filename)
    }

    public func saveStudyCover(for subjectId: UUID, from sourceURL: URL) throws -> String {
        try ensureDirectories()
        let fm = FileManager.default
        let prefix = subjectId.uuidString
        if let existing = try? fm.contentsOfDirectory(atPath: studyCoversDirectory.path) {
            for item in existing where item.hasPrefix(prefix) {
                try? fm.removeItem(at: studyCoversDirectory.appendingPathComponent(item))
            }
        }
        let ext = sourceURL.pathExtension.isEmpty ? "jpg" : sourceURL.pathExtension.lowercased()
        let filename = "\(prefix).\(ext)"
        let data = try Data(contentsOf: sourceURL)
        try data.write(to: studyCoversDirectory.appendingPathComponent(filename), options: .atomic)
        return filename
    }

    public func removeStudyCover(filename: String?) {
        guard let filename else { return }
        try? FileManager.default.removeItem(at: studyCoverURL(filename: filename))
    }

    // MARK: - Social Media Manager (social/plans.json)

    public func loadSocialPlanner() throws -> SocialPlannerDocument {
        guard FileManager.default.fileExists(atPath: socialPlansURL.path) else {
            return SocialPlannerDocument()
        }
        let data = try Data(contentsOf: socialPlansURL)
        return try Self.makeDecoder().decode(SocialPlannerDocument.self, from: data)
    }

    public func saveSocialPlanner(_ document: SocialPlannerDocument) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(document)
        try data.write(to: socialPlansURL, options: .atomic)
    }

    // MARK: - Standalone Notes (notes/index.json & notes/body/<id>.md)

    public func noteBodyURL(for id: UUID) -> URL {
        notesBodyDirectory.appendingPathComponent("\(id.uuidString).md")
    }

    public func loadNotesIndex() throws -> [StandaloneNote] {
        guard FileManager.default.fileExists(atPath: notesIndexURL.path) else {
            return []
        }
        let data = try Data(contentsOf: notesIndexURL)
        return try Self.makeDecoder().decode(NotesDocument.self, from: data).notes
    }

    public func saveNotesIndex(_ notes: [StandaloneNote]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(NotesDocument(notes: notes))
        try data.write(to: notesIndexURL, options: .atomic)
    }

    public func loadNoteBody(for id: UUID) -> String {
        let url = noteBodyURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    public func saveNoteBody(_ text: String, for id: UUID) throws {
        try ensureDirectories()
        try text.write(to: noteBodyURL(for: id), atomically: true, encoding: .utf8)
    }

    public func deleteNoteBody(for id: UUID) {
        try? FileManager.default.removeItem(at: noteBodyURL(for: id))
    }

    // MARK: - Custom Recurring Reminders (reminders.json)

    public func loadReminders() throws -> [CustomReminder] {
        guard FileManager.default.fileExists(atPath: remindersURL.path) else {
            return []
        }
        let data = try Data(contentsOf: remindersURL)
        return try Self.makeDecoder().decode(RemindersDocument.self, from: data).items
    }

    public func saveReminders(_ items: [CustomReminder]) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(RemindersDocument(items: items))
        try data.write(to: remindersURL, options: .atomic)
    }

    // MARK: - Offline User Profile (profile.json & profile/avatar.*)

    public func loadProfile() throws -> UserProfile? {
        guard FileManager.default.fileExists(atPath: profileURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: profileURL)
        return try Self.makeDecoder().decode(UserProfile.self, from: data)
    }

    public func saveProfile(_ profile: UserProfile) throws {
        try ensureDirectories()
        let data = try Self.makeEncoder().encode(profile)
        try data.write(to: profileURL, options: .atomic)
    }

    public func profileAvatarURL(filename: String) -> URL {
        profileDirectory.appendingPathComponent(filename)
    }

    public func saveProfileAvatar(from sourceURL: URL) throws -> String {
        let fm = FileManager.default
        if !fm.fileExists(atPath: profileDirectory.path) {
            try fm.createDirectory(at: profileDirectory, withIntermediateDirectories: true)
        }
        // Clear any previous avatar files
        if let existing = try? fm.contentsOfDirectory(atPath: profileDirectory.path) {
            for item in existing where item.hasPrefix("avatar.") {
                try? fm.removeItem(at: profileDirectory.appendingPathComponent(item))
            }
        }
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension.lowercased()
        let filename = "avatar.\(ext)"
        let data = try Data(contentsOf: sourceURL)
        try data.write(to: profileDirectory.appendingPathComponent(filename), options: .atomic)
        return filename
    }

    public func removeProfileAvatar(filename: String?) {
        guard let filename else { return }
        let url = profileAvatarURL(filename: filename)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Stats & Backups

    public func computeStats() -> StorageStats {
        let fm = FileManager.default
        var dailyCount = 0
        var journalCount = 0
        var goalCount = 0
        var photoCount = 0
        var bytes: Int64 = 0

        if let enumerator = fm.enumerator(at: rootURL, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
            for case let url as URL in enumerator {
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                      values.isRegularFile == true else { continue }
                bytes += Int64(values.fileSize ?? 0)
                let parent = url.deletingLastPathComponent().lastPathComponent
                let grandparent = url.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
                if parent == "daily" && url.pathExtension == "json" { dailyCount += 1 }
                if parent == "journal" && url.pathExtension == "md" { journalCount += 1 }
                if parent == "goals" && url.pathExtension == "json" { goalCount += 1 }
                if grandparent == "photos" && !url.lastPathComponent.hasPrefix(".") { photoCount += 1 }
            }
        }

        return StorageStats(
            dailyFileCount: dailyCount,
            journalFileCount: journalCount,
            goalFileCount: goalCount,
            photoFileCount: photoCount,
            totalBytes: bytes
        )
    }

    /// Creates a clean zip archive of the entire data directory using macOS `ditto`.
    public func exportZipBackup(to zipURL: URL) throws {
        try ensureDirectories()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-c", "-k", "--keepParent", rootURL.path, zipURL.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw NSError(
                domain: "Daymark.LocalStorage",
                code: Int(process.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: "Failed to create zip backup (exit code \(process.terminationStatus))."]
            )
        }
    }

    /// Copies a readable README into the root folder so backups are self-documenting.
    public func writeReadmeIfMissing() {
        let readmeURL = rootURL.appendingPathComponent("README.txt")
        guard !FileManager.default.fileExists(atPath: readmeURL.path) else { return }
        let contents = """
        Daymark Local Data Folder
        =========================

        This folder holds all of your Daymark planning data in plain, human-readable files:
        - config.json        Your morning/night routine templates and habit definitions
        - goals/YYYY-Q#.json Quarterly goals and milestones
        - daily/YYYY-MM-DD.json To-dos, important events, routine checkmarks, and habit completions
        - journal/YYYY-MM-DD.md Daily logging journal entries in plain Markdown
        - photos/YYYY-MM-DD/   Photos linked to each day's journal
        - finances/YYYY-MM.json Monthly expenses, income, and subscription entries
        - finances/subscriptions.json Recurring monthly subscriptions
        - finances/sips.json Systematic Investments Plan (recurring investments)
        - finances/instalments.json Fixed-term monthly instalments
        - reading/books.json Reading list metadata
        - reading/notes/     Per-book Markdown notes
        - reading/covers/    Optional book cover pictures
        - study/planner.json Semesters, subjects, extra courses, study tasks, exams & projects
        - study/covers/      Custom cover photos for subjects and courses
        - social/plans.json  Social media content publishing calendar & checklists
        - notes/index.json   Standalone timestamped notes metadata
        - notes/body/        Per-note Markdown files
        - reminders.json     Custom recurring notification reminders
        - profile.json       Offline profile name, country, and EULA status
        - profile/           Optional offline profile photo

        To back up your data, simply copy this folder to any safe location
        (iCloud Drive, external drive, Git repository, etc.).
        """
        try? contents.write(to: readmeURL, atomically: true, encoding: .utf8)
    }

    /// Removes all Daymark data files and subdirectories inside `rootURL`
    /// and recreates empty folder structure for a clean first-time setup.
    public func wipeAllData() throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: rootURL.path) {
            let contents = try fm.contentsOfDirectory(at: rootURL, includingPropertiesForKeys: nil)
            for item in contents {
                try fm.removeItem(at: item)
            }
        }
        try ensureDirectories()
        writeReadmeIfMissing()
    }
}
