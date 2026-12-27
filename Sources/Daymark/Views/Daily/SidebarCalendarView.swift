import SwiftUI

struct SidebarCalendarView: View {
    @Bindable var store: PlannerStore
    @AppStorage("Daymark.sidebarCalendarMode") private var calendarMode: String = "month"

    @State private var displayedMonthStart: Date = {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
    }()
    @State private var hoveredDate: DateKey? = nil

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    private var isMonthMode: Bool { calendarMode != "week" }

    private var monthShortTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: isMonthMode ? displayedMonthStart : DateKey.today().toDate()).uppercased()
    }

    private var yearTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: isMonthMode ? displayedMonthStart : DateKey.today().toDate())
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let start = max(0, calendar.firstWeekday - 1)
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    private var monthGridDays: [SidebarCalendarDay] {
        guard let monthRange = calendar.range(of: .day, in: .month, for: displayedMonthStart),
              let firstWeekdayOfMonth = calendar.dateComponents([.weekday], from: displayedMonthStart).weekday else {
            return []
        }

        let leadingOffset = (firstWeekdayOfMonth - calendar.firstWeekday + 7) % 7
        var result: [SidebarCalendarDay] = []

        if leadingOffset > 0 {
            for i in stride(from: leadingOffset, through: 1, by: -1) {
                if let date = calendar.date(byAdding: .day, value: -i, to: displayedMonthStart) {
                    result.append(SidebarCalendarDay(dateKey: DateKey(date: date, calendar: calendar), inMonth: false))
                }
            }
        }

        for offset in 0..<monthRange.count {
            if let date = calendar.date(byAdding: .day, value: offset, to: displayedMonthStart) {
                result.append(SidebarCalendarDay(dateKey: DateKey(date: date, calendar: calendar), inMonth: true))
            }
        }

        let remainder = result.count % 7
        if remainder != 0 {
            let needed = 7 - remainder
            let lastMonthDate = calendar.date(byAdding: .day, value: monthRange.count - 1, to: displayedMonthStart) ?? displayedMonthStart
            for i in 1...needed {
                if let date = calendar.date(byAdding: .day, value: i, to: lastMonthDate) {
                    result.append(SidebarCalendarDay(dateKey: DateKey(date: date, calendar: calendar), inMonth: false))
                }
            }
        }

        return result
    }

    private var weekStripDays: [DateKey] {
        (-3...3).map { DateKey.today().adding(days: $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header: Month/Year + subtle chevrons + Month/Week switch
            HStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(monthShortTitle)
                        .font(Theme.font(size: 10, weight: .bold))
                        .tracking(0.9)
                        .foregroundStyle(Theme.secondaryInk)
                    Text(yearTitle)
                        .font(Theme.font(size: 10, weight: .regular))
                        .foregroundStyle(Theme.tertiaryInk)
                }

                Spacer()

                if isMonthMode {
                    HStack(spacing: 1) {
                        Button {
                            shiftMonth(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryInk)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Previous month")

                        Button {
                            shiftMonth(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryInk)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Next month")
                    }
                }

                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        calendarMode = isMonthMode ? "week" : "month"
                        if calendarMode == "month" {
                            syncDisplayedMonth(to: store.selectedDate)
                        }
                    }
                } label: {
                    Text(isMonthMode ? "Week" : "Month")
                        .font(Theme.font(size: 9, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(RoundedRectangle(cornerRadius: 4.5, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 4.5, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help(isMonthMode ? "Switch to week view" : "Switch to full month view")
            }
            .padding(.horizontal, 16)

            if isMonthMode {
                monthCalendarGrid
            } else {
                weekCalendarStrip
            }
        }
        .onChange(of: store.selectedDate) { _, newDate in
            if isMonthMode {
                syncDisplayedMonth(to: newDate)
            }
        }
    }

    private var monthCalendarGrid: some View {
        VStack(spacing: 5) {
            // Weekday headers
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                    let weekdayNum = ((calendar.firstWeekday - 1 + index) % 7) + 1
                    let isWeekend = weekdayNum == 1 || weekdayNum == 7
                    Text(symbol)
                        .font(Theme.font(size: 8.5, weight: .medium))
                        .foregroundStyle(isWeekend ? Theme.tertiaryInk.opacity(0.6) : Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                }
            }

            // Day cells
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(monthGridDays) { item in
                    monthDayCell(item)
                }
            }
        }
        .padding(.horizontal, 10)
    }

    private func monthDayCell(_ item: SidebarCalendarDay) -> some View {
        let day = item.dateKey
        let isSelected = day == store.selectedDate && store.selectedSection == .daily
        let isToday = day == .today()
        let isWeekend = day.isWeekend(calendar: calendar)
        let hasActivity = store.hasEntries(on: day)
        let isHovered = hoveredDate == day

        return Button {
            store.selectDate(day)
            store.selectedSection = .daily
        } label: {
            VStack(spacing: 1.5) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 23, height: 23)
                    } else if isToday {
                        Circle()
                            .fill(Theme.accentSoft)
                            .frame(width: 23, height: 23)
                    } else if isHovered {
                        Circle()
                            .fill(Theme.subtleFill)
                            .frame(width: 23, height: 23)
                    }

                    Text(day.formattedDayNumber())
                        .font(Theme.font(size: 10.5, weight: (isSelected || isToday) ? .medium : .regular))
                        .foregroundStyle(textColor(isSelected: isSelected, isToday: isToday, inMonth: item.inMonth, isWeekend: isWeekend))
                }
                .frame(width: 23, height: 23)

                Circle()
                    .fill(hasActivity && !isSelected ? Theme.accent.opacity(item.inMonth ? 0.65 : 0.25) : Color.clear)
                    .frame(width: 3, height: 3)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(day.formattedLong())
        .onHover { inside in
            hoveredDate = inside ? day : (hoveredDate == day ? nil : hoveredDate)
        }
    }

    private var weekCalendarStrip: some View {
        HStack(spacing: 2) {
            ForEach(weekStripDays, id: \.self) { day in
                let isSelected = day == store.selectedDate && store.selectedSection == .daily
                let isToday = day == .today()
                let isWeekend = day.isWeekend(calendar: calendar)
                let hasActivity = store.hasEntries(on: day)

                Button {
                    store.selectDate(day)
                    store.selectedSection = .daily
                } label: {
                    VStack(spacing: 4) {
                        Text(day.formattedWeekdayShort())
                            .font(Theme.font(size: 9, weight: .medium))
                            .foregroundStyle(
                                isSelected ? Theme.accent : (isWeekend ? Theme.tertiaryInk.opacity(0.6) : Theme.tertiaryInk)
                            )
                        Text(day.formattedDayNumber())
                            .font(Theme.font(size: 11, weight: isSelected || isToday ? .medium : .regular))
                            .foregroundStyle(
                                isSelected ? .white : (isToday ? Theme.accent : (isWeekend ? Theme.secondaryInk : Theme.ink))
                            )
                            .frame(width: 24, height: 24)
                            .background(
                                Circle()
                                    .fill(isSelected ? Theme.accent : (isToday ? Theme.accentSoft : Color.clear))
                            )
                        Circle()
                            .fill(hasActivity && !isSelected ? Theme.accent.opacity(0.6) : Color.clear)
                            .frame(width: 3.5, height: 3.5)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(day.formattedLong())
            }
        }
        .padding(.horizontal, 10)
    }

    private func textColor(isSelected: Bool, isToday: Bool, inMonth: Bool, isWeekend: Bool) -> Color {
        if isSelected { return .white }
        if isToday { return Theme.accent }
        if !inMonth { return Theme.tertiaryInk.opacity(0.38) }
        if isWeekend { return Theme.secondaryInk }
        return Theme.ink
    }

    private func shiftMonth(by delta: Int) {
        if let updated = calendar.date(byAdding: .month, value: delta, to: displayedMonthStart) {
            withAnimation(.easeOut(duration: 0.14)) {
                displayedMonthStart = updated
            }
        }
    }

    private func syncDisplayedMonth(to dateKey: DateKey) {
        let date = dateKey.toDate(calendar: calendar)
        if !calendar.isDate(date, equalTo: displayedMonthStart, toGranularity: .month),
           let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) {
            displayedMonthStart = start
        }
    }
}

private struct SidebarCalendarDay: Identifiable {
    let dateKey: DateKey
    let inMonth: Bool
    var id: String { dateKey.rawValue }
}
