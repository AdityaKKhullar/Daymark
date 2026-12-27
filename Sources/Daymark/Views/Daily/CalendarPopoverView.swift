import SwiftUI

struct CalendarPopoverView: View {
    @Bindable var store: PlannerStore
    let onSelectDate: (DateKey) -> Void

    @State private var displayedMonthStart: Date
    @State private var hoveredDate: DateKey? = nil

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    init(store: PlannerStore, onSelectDate: @escaping (DateKey) -> Void) {
        self.store = store
        self.onSelectDate = onSelectDate
        let cal = Calendar.current
        let selected = store.selectedDate.toDate(calendar: cal)
        let start = cal.date(from: cal.dateComponents([.year, .month], from: selected)) ?? selected
        self._displayedMonthStart = State(initialValue: start)
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: displayedMonthStart)
    }

    private var yearTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: displayedMonthStart)
    }

    private var weekdaySymbols: [String] {
        // Sunday-first short single-letter headers matching Calendar.current.firstWeekday
        let symbols = calendar.veryShortWeekdaySymbols
        let start = max(0, calendar.firstWeekday - 1)
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    private var monthGridDays: [CalendarGridDay] {
        guard let monthRange = calendar.range(of: .day, in: .month, for: displayedMonthStart),
              let firstWeekdayOfMonth = calendar.dateComponents([.weekday], from: displayedMonthStart).weekday else {
            return []
        }

        let leadingOffset = (firstWeekdayOfMonth - calendar.firstWeekday + 7) % 7
        var result: [CalendarGridDay] = []

        // Leading days from previous month
        if leadingOffset > 0 {
            for i in stride(from: leadingOffset, through: 1, by: -1) {
                if let date = calendar.date(byAdding: .day, value: -i, to: displayedMonthStart) {
                    result.append(CalendarGridDay(dateKey: DateKey(date: date, calendar: calendar), isInDisplayedMonth: false))
                }
            }
        }

        // Days in current displayed month
        for offset in 0..<monthRange.count {
            if let date = calendar.date(byAdding: .day, value: offset, to: displayedMonthStart) {
                result.append(CalendarGridDay(dateKey: DateKey(date: date, calendar: calendar), isInDisplayedMonth: true))
            }
        }

        // Trailing days to complete the last week row (5 or 6 clean rows)
        let remainder = result.count % 7
        if remainder != 0 {
            let needed = 7 - remainder
            let lastMonthDate = calendar.date(byAdding: .day, value: monthRange.count - 1, to: displayedMonthStart) ?? displayedMonthStart
            for i in 1...needed {
                if let date = calendar.date(byAdding: .day, value: i, to: lastMonthDate) {
                    result.append(CalendarGridDay(dateKey: DateKey(date: date, calendar: calendar), isInDisplayedMonth: false))
                }
            }
        }

        return result
    }

    private var isViewingCurrentMonth: Bool {
        calendar.isDate(displayedMonthStart, equalTo: Date(), toGranularity: .month)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Month + Year header with Apple Calendar-style controls
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(monthTitle)
                        .font(Theme.font(size: 16, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                    Text(yearTitle)
                        .font(Theme.font(size: 16, weight: .light))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.secondaryInk)
                }

                Spacer()

                HStack(spacing: 2) {
                    Button {
                        shiftMonth(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 24, height: 24)
                            .background(
                                Circle()
                                    .fill(Color.clear)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Previous month")

                    Button {
                        jumpToCurrentMonth()
                    } label: {
                        Circle()
                            .fill(isViewingCurrentMonth ? Theme.tertiaryInk.opacity(0.35) : Theme.accent)
                            .frame(width: 6, height: 6)
                            .frame(width: 20, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Current month")

                    Button {
                        shiftMonth(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Next month")
                }
            }

            // Weekday header row
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                    let weekdayNum = ((calendar.firstWeekday - 1 + index) % 7) + 1
                    let isWeekend = weekdayNum == 1 || weekdayNum == 7
                    Text(symbol)
                        .font(Theme.font(size: 10, weight: .medium))
                        .foregroundStyle(isWeekend ? Theme.tertiaryInk.opacity(0.7) : Theme.secondaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 4)
                }
            }

            Divider().opacity(0.45)

            // Calendar day grid
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(monthGridDays) { item in
                    dayCell(item)
                }
            }

            // Quiet footer button to jump directly to Today
            if store.selectedDate != .today() || !isViewingCurrentMonth {
                Divider().opacity(0.4)
                HStack {
                    Spacer()
                    Button {
                        onSelectDate(.today())
                    } label: {
                        Text("Go to Today")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }
        }
        .padding(16)
        .frame(width: 274)
        .background(Theme.surface)
    }

    @ViewBuilder
    private func dayCell(_ item: CalendarGridDay) -> some View {
        let day = item.dateKey
        let isSelected = day == store.selectedDate
        let isToday = day == .today()
        let isWeekend = day.isWeekend(calendar: calendar)
        let hasEntries = store.hasEntries(on: day)
        let isHovered = hoveredDate == day

        Button {
            onSelectDate(day)
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 28, height: 28)
                    } else if isToday {
                        Circle()
                            .fill(Theme.accentSoft)
                            .frame(width: 28, height: 28)
                    } else if isHovered {
                        Circle()
                            .fill(Theme.subtleFill)
                            .frame(width: 28, height: 28)
                    }

                    Text(day.formattedDayNumber())
                        .font(Theme.font(size: 12, weight: (isSelected || isToday) ? .medium : .regular))
                        .foregroundStyle(textColor(isSelected: isSelected, isToday: isToday, inMonth: item.isInDisplayedMonth, isWeekend: isWeekend))
                }
                .frame(width: 28, height: 28)

                Circle()
                    .fill(hasEntries && !isSelected ? Theme.accent.opacity(item.isInDisplayedMonth ? 0.65 : 0.3) : Color.clear)
                    .frame(width: 3.5, height: 3.5)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hoveredDate = inside ? day : (hoveredDate == day ? nil : hoveredDate)
        }
    }

    private func textColor(isSelected: Bool, isToday: Bool, inMonth: Bool, isWeekend: Bool) -> Color {
        if isSelected { return .white }
        if isToday { return Theme.accent }
        if !inMonth { return Theme.tertiaryInk.opacity(0.45) }
        if isWeekend { return Theme.secondaryInk }
        return Theme.ink
    }

    private func shiftMonth(by delta: Int) {
        if let updated = calendar.date(byAdding: .month, value: delta, to: displayedMonthStart) {
            withAnimation(.easeOut(duration: 0.16)) {
                displayedMonthStart = updated
            }
        }
    }

    private func jumpToCurrentMonth() {
        let now = Date()
        if let start = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) {
            withAnimation(.easeOut(duration: 0.16)) {
                displayedMonthStart = start
            }
        }
    }
}

private struct CalendarGridDay: Identifiable {
    let dateKey: DateKey
    let isInDisplayedMonth: Bool
    var id: String { dateKey.rawValue }
}
