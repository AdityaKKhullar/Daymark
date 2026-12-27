import Foundation

public enum FinanceNumberSystem: String, Codable, CaseIterable, Identifiable, Sendable {
    case indian
    case international

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .indian: return "Indian"
        case .international: return "International"
        }
    }

    public var description: String {
        switch self {
        case .indian: return "Lakhs & Crores (1,25,00,000)"
        case .international: return "Thousands, Millions & Billions (12,500,000)"
        }
    }

    public var localeIdentifier: String {
        switch self {
        case .indian: return "en_IN"
        case .international: return "en_US"
        }
    }
}

public enum FinanceCurrency: String, Codable, CaseIterable, Identifiable, Sendable {
    case inr = "INR"
    case usd = "USD"
    case eur = "EUR"
    case gbp = "GBP"
    case jpy = "JPY"
    case aud = "AUD"
    case cad = "CAD"
    case sgd = "SGD"
    case aed = "AED"
    case chf = "CHF"

    public var id: String { rawValue }

    public var code: String { rawValue }

    public var symbol: String {
        switch self {
        case .inr: return "₹"
        case .usd: return "$"
        case .eur: return "€"
        case .gbp: return "£"
        case .jpy: return "¥"
        case .aud: return "A$"
        case .cad: return "C$"
        case .sgd: return "S$"
        case .aed: return "AED "
        case .chf: return "CHF "
        }
    }

    public var name: String {
        switch self {
        case .inr: return "Indian Rupee"
        case .usd: return "US Dollar"
        case .eur: return "Euro"
        case .gbp: return "British Pound"
        case .jpy: return "Japanese Yen"
        case .aud: return "Australian Dollar"
        case .cad: return "Canadian Dollar"
        case .sgd: return "Singapore Dollar"
        case .aed: return "UAE Dirham"
        case .chf: return "Swiss Franc"
        }
    }

    public var displayLabel: String {
        "\(name) (\(symbol.trimmingCharacters(in: .whitespaces)))"
    }

    public var localeIdentifier: String {
        switch self {
        case .inr: return "en_IN"
        case .usd: return "en_US"
        case .eur: return "en_IE"
        case .gbp: return "en_GB"
        case .jpy: return "ja_JP"
        case .aud: return "en_AU"
        case .cad: return "en_CA"
        case .sgd: return "en_SG"
        case .aed: return "en_AE"
        case .chf: return "en_CH"
        }
    }

    public var supportsFractionalDigits: Bool {
        self != .jpy
    }

    public var sidebarSystemImage: String {
        switch self {
        case .inr: return "indianrupeesign.circle"
        case .usd, .aud, .cad, .sgd: return "dollarsign.circle"
        case .eur: return "eurosign.circle"
        case .gbp: return "sterlingsign.circle"
        case .jpy: return "yensign.circle"
        case .aed, .chf: return "banknote"
        }
    }
}

public struct PaymentModeItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var systemImage: String
    public var allowsIncome: Bool
    /// Opening balance in ₹; may be positive, 0, or negative (debit/owed balance).
    public var initialBalance: Double

    public init(
        id: String = UUID().uuidString.lowercased(),
        name: String,
        systemImage: String = "banknote",
        allowsIncome: Bool = true,
        initialBalance: Double = 0
    ) {
        self.id = id
        self.name = name
        self.systemImage = systemImage
        self.allowsIncome = allowsIncome
        self.initialBalance = initialBalance
    }

    public static let availableIcons: [(symbol: String, label: String)] = [
        ("banknote", "Cash"),
        ("building.columns", "Bank"),
        ("creditcard", "Card"),
        ("iphone", "UPI / Mobile"),
        ("wallet.pass", "Wallet")
    ]

    public static let defaultModes: [PaymentModeItem] = [
        PaymentModeItem(id: "cash", name: "Cash", systemImage: "banknote", allowsIncome: true, initialBalance: 0),
        PaymentModeItem(id: "bank", name: "Bank", systemImage: "building.columns", allowsIncome: true, initialBalance: 0),
        PaymentModeItem(id: "creditCard", name: "Credit Card", systemImage: "creditcard", allowsIncome: false, initialBalance: 0)
    ]
}

public struct FinanceSettings: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var currencyCode: String
    public var numberSystem: FinanceNumberSystem
    public var expenseCategories: [String]
    public var incomeCategories: [String]
    public var paymentModes: [PaymentModeItem]
    public var carryForwardMonthlyBalance: Bool
    public var hasSelectedCurrency: Bool

    public var currency: FinanceCurrency {
        FinanceCurrency(rawValue: currencyCode) ?? .inr
    }

    public init(
        schemaVersion: Int = 1,
        currencyCode: String = FinanceCurrency.inr.rawValue,
        numberSystem: FinanceNumberSystem = .indian,
        expenseCategories: [String] = FinanceEntry.defaultExpenseCategories,
        incomeCategories: [String] = FinanceEntry.defaultIncomeCategories,
        paymentModes: [PaymentModeItem] = PaymentModeItem.defaultModes,
        carryForwardMonthlyBalance: Bool = true,
        hasSelectedCurrency: Bool = false
    ) {
        self.schemaVersion = schemaVersion
        self.currencyCode = currencyCode
        self.numberSystem = numberSystem
        self.expenseCategories = expenseCategories
        self.incomeCategories = incomeCategories
        self.paymentModes = paymentModes
        self.carryForwardMonthlyBalance = carryForwardMonthlyBalance
        self.hasSelectedCurrency = hasSelectedCurrency
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        self.currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) ?? FinanceCurrency.inr.rawValue
        self.numberSystem = try container.decodeIfPresent(FinanceNumberSystem.self, forKey: .numberSystem) ?? .indian
        self.expenseCategories = try container.decodeIfPresent([String].self, forKey: .expenseCategories) ?? FinanceEntry.defaultExpenseCategories
        self.incomeCategories = try container.decodeIfPresent([String].self, forKey: .incomeCategories) ?? FinanceEntry.defaultIncomeCategories
        let decodedModes = try container.decodeIfPresent([PaymentModeItem].self, forKey: .paymentModes) ?? PaymentModeItem.defaultModes
        self.paymentModes = decodedModes.isEmpty ? PaymentModeItem.defaultModes : decodedModes
        self.carryForwardMonthlyBalance = try container.decodeIfPresent(Bool.self, forKey: .carryForwardMonthlyBalance) ?? true
        // Existing settings files created before this field skip the first-time currency prompt.
        self.hasSelectedCurrency = try container.decodeIfPresent(Bool.self, forKey: .hasSelectedCurrency) ?? true
    }

    public var incomeModes: [PaymentModeItem] {
        let filtered = paymentModes.filter(\.allowsIncome)
        return filtered.isEmpty ? paymentModes : filtered
    }

    public func paymentMode(for id: String) -> PaymentModeItem? {
        paymentModes.first { $0.id == id }
    }

    public func paymentModeName(for id: String) -> String {
        if let found = paymentMode(for: id) { return found.name }
        switch id {
        case "cash": return "Cash"
        case "bank": return "Bank"
        case "creditCard": return "Credit Card"
        default: return id
        }
    }

    public func paymentModeIcon(for id: String) -> String {
        if let found = paymentMode(for: id) { return found.systemImage }
        switch id {
        case "cash": return "banknote"
        case "bank": return "building.columns"
        case "creditCard": return "creditcard"
        default: return "creditcard"
        }
    }

    public static func defaultSettings() -> FinanceSettings {
        FinanceSettings()
    }
}

public enum FinanceEntryKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case expense
    case income

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .expense: return "Spending"
        case .income: return "Income"
        }
    }
}

public enum FinanceSortOption: String, CaseIterable, Identifiable, Sendable {
    case dateDescending
    case dateAscending
    case category
    case paymentModeDescending

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .dateDescending: return "Date (31–1)"
        case .dateAscending: return "Date (1–31)"
        case .category: return "Category"
        case .paymentModeDescending: return "Payment Mode (31–1)"
        }
    }
}

public enum FinanceFilterOption: String, CaseIterable, Identifiable, Sendable {
    case all
    case expenses
    case income

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .all: return "All"
        case .expenses: return "Expenses"
        case .income: return "Income"
        }
    }
}

public enum FinanceTrendRange: String, CaseIterable, Identifiable, Sendable {
    case quarter
    case year

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .quarter: return "Quarter"
        case .year: return "Year"
        }
    }
}

public enum FinanceBreakdownGrouping: String, CaseIterable, Identifiable, Sendable {
    case category
    case paymentMode

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .category: return "Category"
        case .paymentMode: return "Payment Mode"
        }
    }
}

public struct FinanceEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var kind: FinanceEntryKind
    public var title: String
    public var amount: Double
    public var category: String
    /// Matches `PaymentModeItem.id` (e.g., `"cash"`, `"bank"`, `"creditCard"`, or custom ID).
    public var paymentMethodId: String
    public var date: DateKey
    public var subscriptionId: UUID?
    public var sipId: UUID?
    public var instalmentId: UUID?
    public var createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case title
        case amount
        case category
        case paymentMethodId = "paymentMethod"
        case date
        case subscriptionId
        case sipId
        case instalmentId
        case createdAt
    }

    public init(
        id: UUID = UUID(),
        kind: FinanceEntryKind,
        title: String,
        amount: Double,
        category: String,
        paymentMethodId: String,
        date: DateKey = .today(),
        subscriptionId: UUID? = nil,
        sipId: UUID? = nil,
        instalmentId: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.amount = max(0, amount)
        self.category = category
        self.paymentMethodId = paymentMethodId
        self.date = date
        self.subscriptionId = subscriptionId
        self.sipId = sipId
        self.instalmentId = instalmentId
        self.createdAt = createdAt
    }

    public static let defaultExpenseCategories: [String] = [
        "Food & Dining",
        "Groceries",
        "Transport",
        "Bills & Utilities",
        "Subscriptions",
        "Investments",
        "Shopping",
        "Health",
        "Entertainment",
        "Travel",
        "Other"
    ]

    public static let defaultIncomeCategories: [String] = [
        "Salary",
        "Freelance",
        "Investment",
        "Refund",
        "Gift",
        "Other"
    ]
}

public struct SubscriptionItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Double
    /// Matches `PaymentModeItem.id`.
    public var paymentMethodId: String
    public var category: String
    public var dueDay: Int // 1...31
    public var startMonth: MonthKey
    public var createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case amount
        case paymentMethodId = "paymentMethod"
        case category
        case dueDay
        case startMonth
        case createdAt
    }

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        paymentMethodId: String = "creditCard",
        category: String = "Subscriptions",
        dueDay: Int = 1,
        startMonth: MonthKey = .current(),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.amount = max(0, amount)
        self.paymentMethodId = paymentMethodId
        self.category = category
        self.dueDay = min(max(dueDay, 1), 31)
        self.startMonth = startMonth
        self.createdAt = createdAt
    }
}

public struct SubscriptionDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var items: [SubscriptionItem]

    public init(schemaVersion: Int = 1, items: [SubscriptionItem] = []) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}

public struct SIPItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Double
    /// Matches `PaymentModeItem.id`.
    public var paymentMethodId: String
    public var dueDay: Int // 1...31
    public var startMonth: MonthKey
    /// When set, the SIP stops recurring after this month (inclusive).
    public var endMonth: MonthKey?
    public var createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case amount
        case paymentMethodId = "paymentMethod"
        case dueDay
        case startMonth
        case endMonth
        case createdAt
    }

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        paymentMethodId: String = "bank",
        dueDay: Int = 1,
        startMonth: MonthKey = .current(),
        endMonth: MonthKey? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.amount = max(0, amount)
        self.paymentMethodId = paymentMethodId
        self.dueDay = min(max(dueDay, 1), 31)
        self.startMonth = startMonth
        self.endMonth = endMonth
        self.createdAt = createdAt
    }

    public func isActive(in month: MonthKey) -> Bool {
        if month < startMonth { return false }
        if let endMonth, month > endMonth { return false }
        return true
    }
}

public struct SIPDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var items: [SIPItem]

    public init(schemaVersion: Int = 1, items: [SIPItem] = []) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}

public struct InstalmentItem: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var amount: Double
    public var category: String
    /// Matches `PaymentModeItem.id`.
    public var paymentMethodId: String
    public var dueDay: Int // 1...31
    public var startMonth: MonthKey
    /// Inclusive final month/year of the instalment plan.
    public var endMonth: MonthKey
    public var createdAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case amount
        case category
        case paymentMethodId = "paymentMethod"
        case dueDay
        case startMonth
        case endMonth
        case createdAt
    }

    public init(
        id: UUID = UUID(),
        name: String,
        amount: Double,
        category: String = "Shopping",
        paymentMethodId: String = "creditCard",
        dueDay: Int = 1,
        startMonth: MonthKey = .current(),
        endMonth: MonthKey? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.amount = max(0, amount)
        self.category = category
        self.paymentMethodId = paymentMethodId
        self.dueDay = min(max(dueDay, 1), 31)
        self.startMonth = startMonth
        let resolvedEnd = endMonth ?? startMonth.adding(months: 5)
        self.endMonth = max(resolvedEnd, startMonth)
        self.createdAt = createdAt
    }

    public func isActive(in month: MonthKey) -> Bool {
        month >= startMonth && month <= endMonth
    }

    public var totalMonths: Int {
        let startIdx = startMonth.year * 12 + (startMonth.month - 1)
        let endIdx = endMonth.year * 12 + (endMonth.month - 1)
        return max(1, endIdx - startIdx + 1)
    }

    public func instalmentNumber(in month: MonthKey) -> Int? {
        guard isActive(in: month) else { return nil }
        let startIdx = startMonth.year * 12 + (startMonth.month - 1)
        let curIdx = month.year * 12 + (month.month - 1)
        return curIdx - startIdx + 1
    }

    public var totalPayable: Double {
        amount * Double(totalMonths)
    }
}

public struct InstalmentDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var items: [InstalmentItem]

    public init(schemaVersion: Int = 1, items: [InstalmentItem] = []) {
        self.schemaVersion = schemaVersion
        self.items = items
    }
}

public struct MonthFinanceDocument: Codable, Sendable, Equatable {
    public var schemaVersion: Int
    public var month: MonthKey
    public var entries: [FinanceEntry]

    public init(schemaVersion: Int = 1, month: MonthKey, entries: [FinanceEntry] = []) {
        self.schemaVersion = schemaVersion
        self.month = month
        self.entries = entries
    }

    public var totalExpenses: Double {
        entries.filter { $0.kind == .expense }.reduce(0) { $0 + $1.amount }
    }

    public var totalIncome: Double {
        entries.filter { $0.kind == .income }.reduce(0) { $0 + $1.amount }
    }

    public var netBalance: Double {
        totalIncome - totalExpenses
    }

    /// Ensures every active subscription with `startMonth <= month` has an auto-added entry in this month.
    public mutating func syncSubscriptions(_ subscriptions: [SubscriptionItem]) -> Bool {
        var changed = false

        for sub in subscriptions where sub.startMonth <= month {
            let expectedDate = month.dateKey(clampingDay: sub.dueDay)
            if let index = entries.firstIndex(where: { $0.subscriptionId == sub.id }) {
                var updated = entries[index]
                var didUpdate = false
                if updated.title != sub.name { updated.title = sub.name; didUpdate = true }
                if updated.amount != sub.amount { updated.amount = sub.amount; didUpdate = true }
                if updated.paymentMethodId != sub.paymentMethodId { updated.paymentMethodId = sub.paymentMethodId; didUpdate = true }
                if updated.category != sub.category { updated.category = sub.category; didUpdate = true }
                if updated.date != expectedDate { updated.date = expectedDate; didUpdate = true }
                if didUpdate {
                    entries[index] = updated
                    changed = true
                }
            } else {
                let entry = FinanceEntry(
                    kind: .expense,
                    title: sub.name,
                    amount: sub.amount,
                    category: sub.category,
                    paymentMethodId: sub.paymentMethodId,
                    date: expectedDate,
                    subscriptionId: sub.id
                )
                entries.append(entry)
                changed = true
            }
        }

        return changed
    }

    /// Ensures every active SIP for this month has an auto-added transaction with category `"Investments"`.
    public mutating func syncSIPs(_ sips: [SIPItem]) -> Bool {
        var changed = false

        for sip in sips where sip.isActive(in: month) {
            let expectedDate = month.dateKey(clampingDay: sip.dueDay)
            if let index = entries.firstIndex(where: { $0.sipId == sip.id }) {
                var updated = entries[index]
                var didUpdate = false
                if updated.title != sip.name { updated.title = sip.name; didUpdate = true }
                if updated.amount != sip.amount { updated.amount = sip.amount; didUpdate = true }
                if updated.paymentMethodId != sip.paymentMethodId { updated.paymentMethodId = sip.paymentMethodId; didUpdate = true }
                if updated.category != "Investments" { updated.category = "Investments"; didUpdate = true }
                if updated.date != expectedDate { updated.date = expectedDate; didUpdate = true }
                if didUpdate {
                    entries[index] = updated
                    changed = true
                }
            } else {
                let entry = FinanceEntry(
                    kind: .expense,
                    title: sip.name,
                    amount: sip.amount,
                    category: "Investments",
                    paymentMethodId: sip.paymentMethodId,
                    date: expectedDate,
                    sipId: sip.id
                )
                entries.append(entry)
                changed = true
            }
        }

        return changed
    }

    /// Ensures every instalment active during `month` has an auto-added transaction
    /// with its configured category and payment method, stopping after `endMonth`.
    public mutating func syncInstalments(_ instalments: [InstalmentItem]) -> Bool {
        var changed = false

        for item in instalments {
            if item.isActive(in: month) {
                let expectedDate = month.dateKey(clampingDay: item.dueDay)
                if let index = entries.firstIndex(where: { $0.instalmentId == item.id }) {
                    var updated = entries[index]
                    var didUpdate = false
                    if updated.title != item.name { updated.title = item.name; didUpdate = true }
                    if updated.amount != item.amount { updated.amount = item.amount; didUpdate = true }
                    if updated.paymentMethodId != item.paymentMethodId { updated.paymentMethodId = item.paymentMethodId; didUpdate = true }
                    if updated.category != item.category { updated.category = item.category; didUpdate = true }
                    if updated.date != expectedDate { updated.date = expectedDate; didUpdate = true }
                    if didUpdate {
                        entries[index] = updated
                        changed = true
                    }
                } else {
                    entries.append(
                        FinanceEntry(
                            kind: .expense,
                            title: item.name,
                            amount: item.amount,
                            category: item.category,
                            paymentMethodId: item.paymentMethodId,
                            date: expectedDate,
                            instalmentId: item.id
                        )
                    )
                    changed = true
                }
            } else {
                let before = entries.count
                entries.removeAll { $0.instalmentId == item.id }
                if entries.count != before {
                    changed = true
                }
            }
        }

        return changed
    }

    public static func sortEntries(
        _ list: [FinanceEntry],
        by option: FinanceSortOption,
        settings: FinanceSettings = .defaultSettings()
    ) -> [FinanceEntry] {
        switch option {
        case .dateDescending:
            return list.sorted {
                if $0.date != $1.date { return $0.date > $1.date }
                return $0.createdAt > $1.createdAt
            }
        case .dateAscending:
            return list.sorted {
                if $0.date != $1.date { return $0.date < $1.date }
                return $0.createdAt < $1.createdAt
            }
        case .category:
            return list.sorted {
                let cmp = $0.category.localizedCaseInsensitiveCompare($1.category)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                if $0.date != $1.date { return $0.date > $1.date }
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        case .paymentModeDescending:
            return list.sorted {
                let nameA = settings.paymentModeName(for: $0.paymentMethodId)
                let nameB = settings.paymentModeName(for: $1.paymentMethodId)
                let cmp = nameA.localizedCaseInsensitiveCompare(nameB)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                if $0.date != $1.date { return $0.date > $1.date }
                return $0.createdAt > $1.createdAt
            }
        }
    }
}

public enum FinanceFormatter {
    public static func format(
        _ amount: Double,
        currency: FinanceCurrency = .inr,
        numberSystem: FinanceNumberSystem = .indian,
        showDecimalsIfNeeded: Bool = true
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: numberSystem.localeIdentifier)
        formatter.currencyCode = currency.code
        formatter.currencySymbol = currency.symbol
        let hasFraction = currency.supportsFractionalDigits && abs(amount.truncatingRemainder(dividingBy: 1)) > 0.005
        if showDecimalsIfNeeded && hasFraction {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        } else {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
        }
        return formatter.string(from: NSNumber(value: amount)) ?? "\(currency.symbol)\(Int(amount.rounded()))"
    }

    public static func compact(
        _ amount: Double,
        currency: FinanceCurrency = .inr,
        numberSystem: FinanceNumberSystem = .indian
    ) -> String {
        let absVal = abs(amount)
        let sign = amount < 0 ? "-" : ""
        switch numberSystem {
        case .indian:
            if absVal >= 10_000_000 {
                return String(format: "%@%@%.1fCr", sign, currency.symbol, absVal / 10_000_000)
                    .replacingOccurrences(of: ".0Cr", with: "Cr")
            } else if absVal >= 100_000 {
                return String(format: "%@%@%.1fL", sign, currency.symbol, absVal / 100_000)
                    .replacingOccurrences(of: ".0L", with: "L")
            } else if absVal >= 1_000 {
                return String(format: "%@%@%.1fk", sign, currency.symbol, absVal / 1_000)
                    .replacingOccurrences(of: ".0k", with: "k")
            } else {
                return String(format: "%@%@%.0f", sign, currency.symbol, absVal)
            }
        case .international:
            if absVal >= 1_000_000_000 {
                return String(format: "%@%@%.1fB", sign, currency.symbol, absVal / 1_000_000_000)
                    .replacingOccurrences(of: ".0B", with: "B")
            } else if absVal >= 1_000_000 {
                return String(format: "%@%@%.1fM", sign, currency.symbol, absVal / 1_000_000)
                    .replacingOccurrences(of: ".0M", with: "M")
            } else if absVal >= 1_000 {
                return String(format: "%@%@%.1fk", sign, currency.symbol, absVal / 1_000)
                    .replacingOccurrences(of: ".0k", with: "k")
            } else {
                return String(format: "%@%@%.0f", sign, currency.symbol, absVal)
            }
        }
    }

    public static func inr(_ amount: Double, showDecimalsIfNeeded: Bool = true) -> String {
        format(amount, currency: .inr, numberSystem: .indian, showDecimalsIfNeeded: showDecimalsIfNeeded)
    }

    public static func compactINR(_ amount: Double) -> String {
        compact(amount, currency: .inr, numberSystem: .indian)
    }

    /// Parses signed or unsigned currency text (e.g. `"-15,000"`, `"₹2500.50"`, `"$120"`, `"0"`).
    public static func parseSignedAmount(_ text: String) -> Double? {
        var cleaned = text
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "−", with: "-")
        for currency in FinanceCurrency.allCases {
            cleaned = cleaned.replacingOccurrences(of: currency.symbol.trimmingCharacters(in: .whitespaces), with: "")
            cleaned = cleaned.replacingOccurrences(of: currency.code, with: "")
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return 0 }
        return Double(cleaned)
    }
}
