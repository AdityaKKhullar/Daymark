import Foundation

public struct SocialPlatformOption: Identifiable, Hashable, Sendable {
    public let name: String
    public let systemImage: String

    public var id: String { name }

    public static let defaults: [SocialPlatformOption] = [
        SocialPlatformOption(name: "YouTube", systemImage: "play.rectangle.fill"),
        SocialPlatformOption(name: "Instagram", systemImage: "camera"),
        SocialPlatformOption(name: "TikTok", systemImage: "music.note"),
        SocialPlatformOption(name: "X", systemImage: "at"),
        SocialPlatformOption(name: "LinkedIn", systemImage: "briefcase"),
        SocialPlatformOption(name: "Newsletter", systemImage: "envelope"),
        SocialPlatformOption(name: "Podcast", systemImage: "mic"),
        SocialPlatformOption(name: "Blog", systemImage: "doc.richtext")
    ]

    public static func systemImage(for platform: String) -> String {
        defaults.first(where: { $0.name.caseInsensitiveCompare(platform) == .orderedSame })?.systemImage
            ?? "megaphone"
    }
}

public enum SocialStage: String, CaseIterable, Identifiable, Sendable {
    case planning
    case scripting
    case recording
    case edited
    case thumbnailAndDescription

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .planning: return "Planning"
        case .scripting: return "Scripting"
        case .recording: return "Recording"
        case .edited: return "Edited"
        case .thumbnailAndDescription: return "Thumbnail / Description"
        }
    }

    public var shortLabel: String {
        switch self {
        case .planning: return "Plan"
        case .scripting: return "Script"
        case .recording: return "Record"
        case .edited: return "Edit"
        case .thumbnailAndDescription: return "Thumb"
        }
    }
}

public struct SocialContentPlan: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var platform: String
    public var planningDone: Bool
    public var scriptingDone: Bool
    public var recordingDone: Bool
    public var editedDone: Bool
    public var thumbnailDescriptionDone: Bool
    public var notes: String
    public var dueDate: DateKey
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        platform: String = "YouTube",
        planningDone: Bool = false,
        scriptingDone: Bool = false,
        recordingDone: Bool = false,
        editedDone: Bool = false,
        thumbnailDescriptionDone: Bool = false,
        notes: String = "",
        dueDate: DateKey = .today(),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.platform = platform
        self.planningDone = planningDone
        self.scriptingDone = scriptingDone
        self.recordingDone = recordingDone
        self.editedDone = editedDone
        self.thumbnailDescriptionDone = thumbnailDescriptionDone
        self.notes = notes
        self.dueDate = dueDate
        self.createdAt = createdAt
    }

    public func isStageDone(_ stage: SocialStage) -> Bool {
        switch stage {
        case .planning: return planningDone
        case .scripting: return scriptingDone
        case .recording: return recordingDone
        case .edited: return editedDone
        case .thumbnailAndDescription: return thumbnailDescriptionDone
        }
    }

    public mutating func toggleStage(_ stage: SocialStage) {
        switch stage {
        case .planning: planningDone.toggle()
        case .scripting: scriptingDone.toggle()
        case .recording: recordingDone.toggle()
        case .edited: editedDone.toggle()
        case .thumbnailAndDescription: thumbnailDescriptionDone.toggle()
        }
    }

    public var completedStageCount: Int {
        SocialStage.allCases.filter { isStageDone($0) }.count
    }

    public var totalStageCount: Int {
        SocialStage.allCases.count
    }

    public var progress: Double {
        Double(completedStageCount) / Double(totalStageCount)
    }

    public var isReadyToPublish: Bool {
        completedStageCount == totalStageCount
    }

    public func daysUntil(from date: DateKey = .today(), calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: date.toDate(calendar: calendar))
        let to = calendar.startOfDay(for: dueDate.toDate(calendar: calendar))
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    public func countdownLabel(from date: DateKey = .today()) -> String {
        if isReadyToPublish { return "Ready" }
        let days = daysUntil(from: date)
        if days == 0 { return "Due today" }
        if days == 1 { return "Tomorrow" }
        if days > 1 { return "In \(days) days" }
        if days == -1 { return "1 day overdue" }
        return "\(abs(days)) days overdue"
    }
}

public struct SocialPlannerDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var plans: [SocialContentPlan]

    public init(schemaVersion: Int = 1, plans: [SocialContentPlan] = []) {
        self.schemaVersion = schemaVersion
        self.plans = plans
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.plans = try c.decodeIfPresent([SocialContentPlan].self, forKey: .plans) ?? []
    }
}
