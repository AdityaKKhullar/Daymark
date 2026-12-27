import Foundation

public enum ReminderRepeat: String, Codable, CaseIterable, Identifiable, Sendable {
    case daily
    case weekdays
    case weekends
    case weekly
    case monthly

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekends: return "Weekends"
        case .weekly: return "Weekly"
        case .monthly: return "Monthly"
        }
    }
}

public struct CustomReminder: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var hour: Int // 0...23
    public var minute: Int // 0...59
    public var repeatRule: ReminderRepeat
    /// Calendar weekday (`1` = Sunday ... `7` = Saturday), used when `repeatRule == .weekly`.
    public var weekday: Int
    /// Day of month (`1...31`), used when `repeatRule == .monthly`.
    public var dayOfMonth: Int
    public var isEnabled: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        hour: Int = 9,
        minute: Int = 0,
        repeatRule: ReminderRepeat = .daily,
        weekday: Int = WeekdayOption.sunday.rawValue,
        dayOfMonth: Int = 1,
        isEnabled: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.repeatRule = repeatRule
        self.weekday = min(max(weekday, 1), 7)
        self.dayOfMonth = min(max(dayOfMonth, 1), 31)
        self.isEnabled = isEnabled
        self.createdAt = createdAt
    }

    public var formattedTime: String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let date = Calendar.current.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    public var scheduleDescription: String {
        switch repeatRule {
        case .daily:
            return "Every day at \(formattedTime)"
        case .weekdays:
            return "Weekdays at \(formattedTime)"
        case .weekends:
            return "Weekends at \(formattedTime)"
        case .weekly:
            let dayName = WeekdayOption(rawValue: weekday)?.title ?? "Sunday"
            return "Every \(dayName) at \(formattedTime)"
        case .monthly:
            return "Day \(dayOfMonth) of every month at \(formattedTime)"
        }
    }

    /// Generates `DateComponents` triggers suitable for `UNCalendarNotificationTrigger(..., repeats: true)`.
    public func triggerDateComponents() -> [DateComponents] {
        switch repeatRule {
        case .daily:
            return [DateComponents(hour: hour, minute: minute)]
        case .weekdays:
            return (2...6).map { DateComponents(hour: hour, minute: minute, weekday: $0) }
        case .weekends:
            return [1, 7].map { DateComponents(hour: hour, minute: minute, weekday: $0) }
        case .weekly:
            return [DateComponents(hour: hour, minute: minute, weekday: weekday)]
        case .monthly:
            return [DateComponents(day: dayOfMonth, hour: hour, minute: minute)]
        }
    }
}

public struct RemindersDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var items: [CustomReminder]

    public init(schemaVersion: Int = 1, items: [CustomReminder] = []) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}
