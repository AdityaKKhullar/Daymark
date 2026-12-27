import Foundation

public struct StandaloneNote: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var tag: String
    public var preview: String
    public var isPinned: Bool
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String = "",
        tag: String = "",
        preview: String = "",
        isPinned: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.tag = tag
        self.preview = preview
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Note" : trimmed
    }

    public func formattedTimestamp(_ date: Date, use24Hour: Bool = true) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = use24Hour ? "d MMM yyyy, HH:mm" : "d MMM yyyy, h:mm a"
        return formatter.string(from: date)
    }

    public func shortTimestamp(use24Hour: Bool = true, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        if calendar.isDateInToday(updatedAt) {
            formatter.dateFormat = use24Hour ? "HH:mm" : "h:mm a"
        } else {
            formatter.dateFormat = "d MMM"
        }
        return formatter.string(from: updatedAt)
    }

    public static func makePreview(from body: String) -> String {
        let line = body
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        if line.count <= 90 { return line }
        return String(line.prefix(90)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

public struct NotesDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var notes: [StandaloneNote]

    public init(schemaVersion: Int = 1, notes: [StandaloneNote] = []) {
        self.schemaVersion = schemaVersion
        self.notes = notes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.notes = try c.decodeIfPresent([StandaloneNote].self, forKey: .notes) ?? []
    }
}
