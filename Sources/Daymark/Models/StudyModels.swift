import Foundation

public enum StudySubjectKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case core
    case extra

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .core: return "Subject"
        case .extra: return "Extra Course"
        }
    }
}

public enum StudyAssessmentKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case exam
    case project

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .exam: return "Exam"
        case .project: return "Project"
        }
    }

    public var systemImage: String {
        switch self {
        case .exam: return "doc.text.magnifyingglass"
        case .project: return "hammer"
        }
    }
}

public enum StudySemesterStatus: String, Sendable {
    case upcoming
    case active
    case completed

    public var label: String {
        switch self {
        case .upcoming: return "Upcoming"
        case .active: return "Active"
        case .completed: return "Completed"
        }
    }
}

public struct StudySemester: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var startDate: DateKey
    public var endDate: DateKey
    public var notes: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        startDate: DateKey,
        endDate: DateKey,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.endDate = max(endDate, startDate)
        self.notes = notes
        self.createdAt = createdAt
    }

    public func status(on date: DateKey = .today()) -> StudySemesterStatus {
        if date < startDate { return .upcoming }
        if date > endDate { return .completed }
        return .active
    }

    public func progress(on date: DateKey = .today()) -> Double {
        let start = startDate.toDate()
        let end = endDate.toDate()
        let current = date.toDate()
        if current <= start { return 0 }
        if current >= end { return 1 }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(max(current.timeIntervalSince(start) / total, 0), 1)
    }

    public func daysRemaining(from date: DateKey = .today(), calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: date.toDate(calendar: calendar))
        let to = calendar.startOfDay(for: endDate.toDate(calendar: calendar))
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    public func daysUntilStart(from date: DateKey = .today(), calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: date.toDate(calendar: calendar))
        let to = calendar.startOfDay(for: startDate.toDate(calendar: calendar))
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    public var dateRangeLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        return "\(formatter.string(from: startDate.toDate())) to \(formatter.string(from: endDate.toDate()))"
    }
}

public struct StudySubject: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var code: String
    public var instructor: String
    public var credits: String
    public var kind: StudySubjectKind
    public var semesterId: UUID?
    public var color: AccentTag
    public var coverFilename: String?
    public var meetingDays: [String]
    public var timeSlot: String
    public var periodLabel: String
    public var notes: String
    public var createdAt: Date

    public static let allWeekdays: [String] = [
        "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"
    ]

    public init(
        id: UUID = UUID(),
        name: String,
        code: String = "",
        instructor: String = "",
        credits: String = "",
        kind: StudySubjectKind = .core,
        semesterId: UUID? = nil,
        color: AccentTag = .sage,
        coverFilename: String? = nil,
        meetingDays: [String] = [],
        timeSlot: String = "",
        periodLabel: String = "",
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.code = code
        self.instructor = instructor
        self.credits = credits
        self.kind = kind
        self.semesterId = semesterId
        self.color = color
        self.coverFilename = coverFilename
        self.meetingDays = meetingDays
        self.timeSlot = timeSlot
        self.periodLabel = periodLabel
        self.notes = notes
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, code, instructor, credits, kind, semesterId, color
        case coverFilename, meetingDays, timeSlot, periodLabel, notes, createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(UUID.self, forKey: .id)
        self.name = try c.decode(String.self, forKey: .name)
        self.code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        self.instructor = try c.decodeIfPresent(String.self, forKey: .instructor) ?? ""
        self.credits = try c.decodeIfPresent(String.self, forKey: .credits) ?? ""
        self.kind = try c.decodeIfPresent(StudySubjectKind.self, forKey: .kind) ?? .core
        self.semesterId = try c.decodeIfPresent(UUID.self, forKey: .semesterId)
        self.color = try c.decodeIfPresent(AccentTag.self, forKey: .color) ?? .sage
        self.coverFilename = try c.decodeIfPresent(String.self, forKey: .coverFilename)
        self.meetingDays = try c.decodeIfPresent([String].self, forKey: .meetingDays) ?? []
        self.timeSlot = try c.decodeIfPresent(String.self, forKey: .timeSlot) ?? ""
        self.periodLabel = try c.decodeIfPresent(String.self, forKey: .periodLabel) ?? ""
        self.notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        self.createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }
}

public struct StudyTask: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var date: DateKey
    public var subjectId: UUID?
    public var isCompleted: Bool
    public var notes: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        date: DateKey,
        subjectId: UUID? = nil,
        isCompleted: Bool = false,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.subjectId = subjectId
        self.isCompleted = isCompleted
        self.notes = notes
        self.createdAt = createdAt
    }
}

public struct StudyAssessment: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var kind: StudyAssessmentKind
    public var subjectId: UUID?
    public var dueDate: DateKey
    public var dueTime: String
    public var isCompleted: Bool
    public var notes: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        kind: StudyAssessmentKind = .exam,
        subjectId: UUID? = nil,
        dueDate: DateKey,
        dueTime: String = "",
        isCompleted: Bool = false,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.subjectId = subjectId
        self.dueDate = dueDate
        self.dueTime = dueTime
        self.isCompleted = isCompleted
        self.notes = notes
        self.createdAt = createdAt
    }

    public func daysUntil(from date: DateKey = .today(), calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: date.toDate(calendar: calendar))
        let to = calendar.startOfDay(for: dueDate.toDate(calendar: calendar))
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    public func countdownLabel(from date: DateKey = .today()) -> String {
        if isCompleted { return "Completed" }
        let days = daysUntil(from: date)
        if days == 0 { return "Today" }
        if days == 1 { return "Tomorrow" }
        if days > 1 { return "In \(days) days" }
        if days == -1 { return "1 day overdue" }
        return "\(abs(days)) days overdue"
    }
}

public struct StudyPlannerDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var semesters: [StudySemester]
    public var subjects: [StudySubject]
    public var tasks: [StudyTask]
    public var assessments: [StudyAssessment]

    public init(
        schemaVersion: Int = 1,
        semesters: [StudySemester] = [],
        subjects: [StudySubject] = [],
        tasks: [StudyTask] = [],
        assessments: [StudyAssessment] = []
    ) {
        self.schemaVersion = schemaVersion
        self.semesters = semesters
        self.subjects = subjects
        self.tasks = tasks
        self.assessments = assessments
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case semesters
        case subjects
        case tasks
        case assessments
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.semesters = try container.decodeIfPresent([StudySemester].self, forKey: .semesters) ?? []
        self.subjects = try container.decodeIfPresent([StudySubject].self, forKey: .subjects) ?? []
        self.tasks = try container.decodeIfPresent([StudyTask].self, forKey: .tasks) ?? []
        self.assessments = try container.decodeIfPresent([StudyAssessment].self, forKey: .assessments) ?? []
    }
}
