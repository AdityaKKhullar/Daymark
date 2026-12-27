import Foundation

/// Canonical `YYYY-MM-DD` local-calendar key used for filenames and dictionaries.
public struct DateKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(date: Date, calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 2026
        let month = components.month ?? 1
        let day = components.day ?? 1
        self.rawValue = String(format: "%04d-%02d-%02d", year, month, day)
    }

    public static func today(calendar: Calendar = .current) -> DateKey {
        DateKey(date: Date(), calendar: calendar)
    }

    public var description: String { rawValue }

    public static func < (lhs: DateKey, rhs: DateKey) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public func toDate(calendar: Calendar = .current) -> Date {
        let parts = rawValue.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return Date() }
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = 12 // Noon avoids DST boundary shifts.
        return calendar.date(from: components) ?? Date()
    }

    public func adding(days: Int, calendar: Calendar = .current) -> DateKey {
        let shifted = calendar.date(byAdding: .day, value: days, to: toDate(calendar: calendar)) ?? toDate(calendar: calendar)
        return DateKey(date: shifted, calendar: calendar)
    }

    public func quarterKey(calendar: Calendar = .current) -> QuarterKey {
        QuarterKey(date: toDate(calendar: calendar), calendar: calendar)
    }

    public func isWeekend(calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: toDate(calendar: calendar))
        return weekday == 1 || weekday == 7
    }

    /// Day-of-week index where Sunday = 1 ... Saturday = 7 (matches Calendar).
    public func weekday(calendar: Calendar = .current) -> Int {
        calendar.component(.weekday, from: toDate(calendar: calendar))
    }

    public func formattedLong() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: toDate())
    }

    public func formattedYear() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: toDate())
    }

    public func formattedWeekdayShort() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEEE"
        return formatter.string(from: toDate())
    }

    public func formattedDayNumber() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter.string(from: toDate())
    }

    public func formattedMonthShort() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: toDate())
    }

    public func relativeLabel(today: DateKey = .today()) -> String? {
        if self == today { return "Today" }
        if self == today.adding(days: -1) { return "Yesterday" }
        if self == today.adding(days: 1) { return "Tomorrow" }
        return nil
    }

    /// Returns the last `count` days ending on `self`, ordered oldest -> newest.
    public func trailingDays(count: Int) -> [DateKey] {
        guard count > 0 else { return [] }
        return (0..<count).reversed().map { adding(days: -$0) }
    }
}

/// Canonical `YYYY-Q#` identifier (e.g., `2026-Q4`).
public struct QuarterKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let quarter: Int // 1...4

    public init(year: Int, quarter: Int) {
        self.year = year
        self.quarter = min(max(quarter, 1), 4)
    }

    public init(date: Date = Date(), calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month], from: date)
        let y = components.year ?? 2026
        let m = components.month ?? 1
        self.year = y
        self.quarter = ((m - 1) / 3) + 1
    }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-")
        guard parts.count == 2,
              let year = Int(parts[0]),
              parts[1].hasPrefix("Q"),
              let q = Int(parts[1].dropFirst()),
              (1...4).contains(q) else {
            return nil
        }
        self.year = year
        self.quarter = q
    }

    public var rawValue: String {
        "\(year)-Q\(quarter)"
    }

    public var displayTitle: String {
        "Q\(quarter) \(year)"
    }

    public var dateRangeLabel: String {
        switch quarter {
        case 1: return "Jan – Mar"
        case 2: return "Apr – Jun"
        case 3: return "Jul – Sep"
        default: return "Oct – Dec"
        }
    }

    public var description: String { rawValue }

    public static func < (lhs: QuarterKey, rhs: QuarterKey) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        return lhs.quarter < rhs.quarter
    }

    public func adding(quarters delta: Int) -> QuarterKey {
        let total = (year * 4 + (quarter - 1)) + delta
        let newYear = total >= 0 ? total / 4 : (total - 3) / 4
        let newQ = ((total % 4) + 4) % 4 + 1
        return QuarterKey(year: newYear, quarter: newQ)
    }

    public func progressThroughQuarter(on date: Date = Date(), calendar: Calendar = .current) -> Double {
        let startMonth = (quarter - 1) * 3 + 1
        var startComponents = DateComponents(year: year, month: startMonth, day: 1)
        startComponents.hour = 0
        guard let start = calendar.date(from: startComponents),
              let end = calendar.date(byAdding: .month, value: 3, to: start) else {
            return 0
        }
        if date <= start { return 0 }
        if date >= end { return 1 }
        return date.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    public func daysRemaining(from date: Date = Date(), calendar: Calendar = .current) -> Int? {
        let startMonth = (quarter - 1) * 3 + 1
        guard let start = calendar.date(from: DateComponents(year: year, month: startMonth, day: 1)),
              let end = calendar.date(byAdding: .month, value: 3, to: start) else {
            return nil
        }
        let todayStart = calendar.startOfDay(for: date)
        if todayStart < start || todayStart >= end { return nil }
        return calendar.dateComponents([.day], from: todayStart, to: end).day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = QuarterKey(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid QuarterKey: \(raw)")
        }
        self = parsed
    }
}

public func currentTimestampString(date: Date = Date(), use24Hour: Bool = true) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = use24Hour ? "HH:mm" : "h:mm a"
    return formatter.string(from: date)
}

/// Canonical `YYYY-MM` identifier (e.g., `2026-12`).
public struct MonthKey: Hashable, Codable, Comparable, Sendable, Identifiable, CustomStringConvertible {
    public let year: Int
    public let month: Int // 1...12

    public var id: String { rawValue }

    public init(year: Int, month: Int) {
        self.year = year
        self.month = min(max(month, 1), 12)
    }

    public init(date: Date = Date(), calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month], from: date)
        self.year = components.year ?? 2026
        self.month = components.month ?? 1
    }

    public init?(dateKey: DateKey) {
        let parts = dateKey.rawValue.split(separator: "-")
        guard parts.count >= 2,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              (1...12).contains(m) else {
            return nil
        }
        self.year = y
        self.month = m
    }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-")
        guard parts.count == 2,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              (1...12).contains(m) else {
            return nil
        }
        self.year = y
        self.month = m
    }

    public static func current(calendar: Calendar = .current) -> MonthKey {
        MonthKey(date: Date(), calendar: calendar)
    }

    public var rawValue: String {
        String(format: "%04d-%02d", year, month)
    }

    public var description: String { rawValue }

    public var quarterKey: QuarterKey {
        QuarterKey(year: year, quarter: ((month - 1) / 3) + 1)
    }

    public var displayTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: firstDayDate())
    }

    public var shortMonthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: firstDayDate())
    }

    public func firstDayDate(calendar: Calendar = .current) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        components.hour = 12
        return calendar.date(from: components) ?? Date()
    }

    public func numberOfDays(calendar: Calendar = .current) -> Int {
        calendar.range(of: .day, in: .month, for: firstDayDate(calendar: calendar))?.count ?? 30
    }

    public func dateKey(clampingDay day: Int, calendar: Calendar = .current) -> DateKey {
        let clamped = min(max(day, 1), numberOfDays(calendar: calendar))
        return DateKey(String(format: "%04d-%02d-%02d", year, month, clamped))
    }

    public func adding(months delta: Int) -> MonthKey {
        let total = (year * 12 + (month - 1)) + delta
        let newYear = total >= 0 ? total / 12 : (total - 11) / 12
        let newMonth = ((total % 12) + 12) % 12 + 1
        return MonthKey(year: newYear, month: newMonth)
    }

    public static func monthsInQuarter(_ quarter: QuarterKey) -> [MonthKey] {
        let start = (quarter.quarter - 1) * 3 + 1
        return (start..<(start + 3)).map { MonthKey(year: quarter.year, month: $0) }
    }

    public static func monthsInYear(_ year: Int) -> [MonthKey] {
        (1...12).map { MonthKey(year: year, month: $0) }
    }

    public static func < (lhs: MonthKey, rhs: MonthKey) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        return lhs.month < rhs.month
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let parsed = MonthKey(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid MonthKey: \(raw)")
        }
        self = parsed
    }
}
