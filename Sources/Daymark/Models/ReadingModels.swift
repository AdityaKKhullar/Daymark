import Foundation

public enum ReadingStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case wantToRead
    case reading
    case finished

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .wantToRead: return "Want to Read"
        case .reading: return "Reading"
        case .finished: return "Finished"
        }
    }

    public var systemImage: String {
        switch self {
        case .wantToRead: return "bookmark"
        case .reading: return "book"
        case .finished: return "checkmark.circle.fill"
        }
    }
}

public struct BookItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var author: String
    public var genre: String
    public var status: ReadingStatus
    public var startDate: DateKey?
    public var plannedEndDate: DateKey?
    public var finishedDate: DateKey?
    public var addedOn: DateKey
    public var hasNotes: Bool
    public var coverFilename: String?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        author: String = "",
        genre: String = "Non-Fiction",
        status: ReadingStatus = .wantToRead,
        startDate: DateKey? = nil,
        plannedEndDate: DateKey? = nil,
        finishedDate: DateKey? = nil,
        addedOn: DateKey = .today(),
        hasNotes: Bool = false,
        coverFilename: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.genre = genre
        self.status = status
        self.startDate = startDate
        self.plannedEndDate = plannedEndDate
        self.finishedDate = finishedDate
        self.addedOn = addedOn
        self.hasNotes = hasNotes
        self.coverFilename = coverFilename
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, author, genre, status, startDate, plannedEndDate, finishedDate, addedOn, hasNotes, coverFilename, createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.title = try c.decode(String.self, forKey: .title)
        self.author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        self.genre = try c.decodeIfPresent(String.self, forKey: .genre) ?? "Non-Fiction"
        self.status = try c.decodeIfPresent(ReadingStatus.self, forKey: .status) ?? .wantToRead
        self.startDate = try c.decodeIfPresent(DateKey.self, forKey: .startDate)
        self.plannedEndDate = try c.decodeIfPresent(DateKey.self, forKey: .plannedEndDate)
        self.finishedDate = try c.decodeIfPresent(DateKey.self, forKey: .finishedDate)
        self.addedOn = try c.decodeIfPresent(DateKey.self, forKey: .addedOn) ?? .today()
        self.hasNotes = try c.decodeIfPresent(Bool.self, forKey: .hasNotes) ?? false
        self.coverFilename = try c.decodeIfPresent(String.self, forKey: .coverFilename)
        self.createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    public var addedYear: Int {
        Int(addedOn.rawValue.prefix(4)) ?? Calendar.current.component(.year, from: Date())
    }

    public var finishedYear: Int? {
        guard status == .finished else { return nil }
        if let finishedDate {
            return Int(finishedDate.rawValue.prefix(4))
        }
        if let plannedEndDate {
            return Int(plannedEndDate.rawValue.prefix(4))
        }
        return addedYear
    }

    public var isOverdue: Bool {
        guard status != .finished, let plannedEndDate else { return false }
        return plannedEndDate < .today()
    }

    /// Primary date used for grouping and sorting by quarter or month.
    public var sortDate: DateKey {
        if status == .finished {
            return finishedDate ?? plannedEndDate ?? startDate ?? addedOn
        }
        return startDate ?? plannedEndDate ?? addedOn
    }

    public var sortMonth: MonthKey {
        MonthKey(dateKey: sortDate) ?? MonthKey(year: addedYear, month: 1)
    }

    public var sortQuarter: QuarterKey {
        sortMonth.quarterKey
    }

    public static let defaultGenres: [String] = [
        "Fiction",
        "Non-Fiction",
        "Self-Improvement",
        "Biography",
        "History",
        "Philosophy",
        "Psychology",
        "Science",
        "Technology",
        "Business",
        "Finance",
        "Classics",
        "Fantasy",
        "Other"
    ]
}

public struct ReadingListDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var books: [BookItem]

    public init(schemaVersion: Int = 1, books: [BookItem] = []) {
        self.schemaVersion = schemaVersion
        self.books = books
    }
}
