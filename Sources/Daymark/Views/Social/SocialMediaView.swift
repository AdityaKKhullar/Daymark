import SwiftUI

private enum SocialCalendarMode: String, CaseIterable, Identifiable {
    case month
    case week

    var id: String { rawValue }

    var label: String {
        switch self {
        case .month: return "Month"
        case .week: return "Week"
        }
    }
}

struct SocialMediaView: View {
    @Bindable var store: PlannerStore

    @AppStorage("Daymark.socialCalendarMode") private var calendarModeRaw: String = SocialCalendarMode.month.rawValue
    @State private var selectedDate: DateKey = .today()
    @State private var displayedMonthStart: Date = {
        let cal = Calendar.current
        return cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
    }()
    @State private var platformFilter: String? = nil
    @State private var showReadyPlans = true

    @State private var showingAddPlan = false
    @State private var editingPlan: SocialContentPlan? = nil

    @State private var hoveredPlanId: UUID? = nil
    @State private var hoveredDayKey: DateKey? = nil

    private let calendar = Calendar.current

    private var calendarMode: SocialCalendarMode {
        SocialCalendarMode(rawValue: calendarModeRaw) ?? .month
    }

    private var activePlatforms: [String] {
        let names = Set(store.socialPlanner.plans.map(\.platform).filter { !$0.isEmpty })
        return names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var filteredPlans: [SocialContentPlan] {
        store.sortedSocialPlans(platform: platformFilter, includeReady: showReadyPlans)
    }

    private var inProgressCount: Int {
        store.socialPlanner.plans.filter { !$0.isReadyToPublish }.count
    }

    private var readyCount: Int {
        store.socialPlanner.plans.filter(\.isReadyToPublish).count
    }

    private var dueThisWeekCount: Int {
        let today = DateKey.today()
        return store.socialPlanner.plans.filter {
            let days = $0.daysUntil(from: today)
            return days >= 0 && days <= 7
        }.count
    }

    var body: some View {
        let prefs = store.config.uiPreferences
        return ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                if prefs.showSocialSummary {
                    summaryRow
                }
                calendarCard
                if prefs.showSocialPipeline {
                    upcomingPlansCard
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(isPresented: $showingAddPlan) {
            SocialContentEditorSheet(
                defaultDueDate: selectedDate,
                platformOptions: store.config.uiPreferences.socialPlatforms
            ) { plan in
                store.addSocialPlan(plan)
                selectDate(plan.dueDate)
            }
        }
        .sheet(item: $editingPlan) { plan in
            SocialContentEditorSheet(
                plan: plan,
                platformOptions: store.config.uiPreferences.socialPlatforms
            ) { updated in
                store.updateSocialPlan(updated)
                selectDate(updated.dueDate)
            } onDelete: {
                store.deleteSocialPlan(plan.id)
            }
        }
    }

    // MARK: - Header & Summary

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Social Media Manager")
                    .font(Theme.font(size: 30, weight: .bold))
                    .tracking(-0.6)
                    .foregroundStyle(Theme.ink)
                Text("Plan publishing dates and track every step from idea to thumbnail.")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            Button {
                showingAddPlan = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("New Content Plan")
                        .font(Theme.font(size: 12.5, weight: .medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
            }
            .buttonStyle(.plain)
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 20) {
            summaryCard(label: "In Progress", value: "\(inProgressCount)", tint: Theme.color(for: .slate), icon: "sparkles")
            summaryCard(label: "Ready to Publish", value: "\(readyCount)", tint: Theme.accent, icon: "checkmark.circle")
            summaryCard(label: "Due Next 7 Days", value: "\(dueThisWeekCount)", tint: Theme.color(for: .amber), icon: "calendar")
            summaryCard(label: "Total Planned", value: "\(store.socialPlanner.plans.count)", tint: Theme.ink, icon: "megaphone")
        }
    }

    private func summaryCard(label: String, value: String, tint: Color, icon: String) -> some View {
        PlannerCard(padding: 20) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(label.uppercased())
                        .font(Theme.font(size: 10, weight: .medium))
                        .tracking(0.9)
                        .foregroundStyle(Theme.secondaryInk)
                }
                Text(value)
                    .font(Theme.font(size: 24, weight: .bold))
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Publishing Calendar (Month / Week)

    private var calendarTitle: String {
        let formatter = DateFormatter()
        if calendarMode == .month {
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: displayedMonthStart)
        } else {
            let days = weekGridDays
            guard let first = days.first?.toDate(), let last = days.last?.toDate() else { return "" }
            formatter.dateFormat = "d MMM"
            let startLabel = formatter.string(from: first)
            formatter.dateFormat = "d MMM yyyy"
            return "\(startLabel) to \(formatter.string(from: last))"
        }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let start = max(0, calendar.firstWeekday - 1)
        return Array(symbols[start...]) + Array(symbols[..<start])
    }

    private var monthGridDays: [(dateKey: DateKey, inMonth: Bool)] {
        guard let monthRange = calendar.range(of: .day, in: .month, for: displayedMonthStart),
              let firstWeekdayOfMonth = calendar.dateComponents([.weekday], from: displayedMonthStart).weekday else {
            return []
        }

        let leadingOffset = (firstWeekdayOfMonth - calendar.firstWeekday + 7) % 7
        var result: [(dateKey: DateKey, inMonth: Bool)] = []

        if leadingOffset > 0 {
            for i in stride(from: leadingOffset, through: 1, by: -1) {
                if let date = calendar.date(byAdding: .day, value: -i, to: displayedMonthStart) {
                    result.append((DateKey(date: date, calendar: calendar), false))
                }
            }
        }

        for offset in 0..<monthRange.count {
            if let date = calendar.date(byAdding: .day, value: offset, to: displayedMonthStart) {
                result.append((DateKey(date: date, calendar: calendar), true))
            }
        }

        let remainder = result.count % 7
        if remainder != 0 {
            let needed = 7 - remainder
            let lastDate = calendar.date(byAdding: .day, value: monthRange.count - 1, to: displayedMonthStart) ?? displayedMonthStart
            for i in 1...needed {
                if let date = calendar.date(byAdding: .day, value: i, to: lastDate) {
                    result.append((DateKey(date: date, calendar: calendar), false))
                }
            }
        }

        return result
    }

    private var weekGridDays: [DateKey] {
        let anchor = selectedDate.toDate(calendar: calendar)
        let weekday = calendar.component(.weekday, from: anchor)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        guard let weekStart = calendar.date(byAdding: .day, value: -offset, to: anchor) else {
            return [selectedDate]
        }
        return (0..<7).compactMap { delta in
            calendar.date(byAdding: .day, value: delta, to: weekStart)
                .map { DateKey(date: $0, calendar: calendar) }
        }
    }

    private var calendarCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Content Calendar")
                            .font(Theme.font(size: 17, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                        Text(calendarTitle)
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    HStack(spacing: 2) {
                        Button {
                            shiftCalendar(by: -1)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.secondaryInk)

                        Button("Today") {
                            selectDate(.today())
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 28)

                        Button {
                            shiftCalendar(by: 1)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.secondaryInk)
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))

                    HStack(spacing: 2) {
                        ForEach(SocialCalendarMode.allCases) { mode in
                            let selected = calendarMode == mode
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    calendarModeRaw = mode.rawValue
                                }
                            } label: {
                                Text(mode.label)
                                    .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Theme.surface : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                }

                if calendarMode == .month {
                    HStack(alignment: .top, spacing: 22) {
                        monthGridView
                            .frame(maxWidth: .infinity)
                        Divider().opacity(0.4)
                        selectedDayPane
                            .frame(width: 330)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        weekStripView
                        Divider().opacity(0.4)
                        selectedDayPane
                    }
                }
            }
        }
    }

    private var monthGridView: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let today = DateKey.today()

        return VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol.uppercased())
                        .font(Theme.font(size: 10, weight: .medium))
                        .tracking(0.6)
                        .foregroundStyle(Theme.tertiaryInk)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(monthGridDays.enumerated()), id: \.offset) { _, entry in
                    let dateKey = entry.dateKey
                    let isToday = dateKey == today
                    let isSelected = dateKey == selectedDate
                    let isHovered = hoveredDayKey == dateKey
                    let dayPlans = store.socialPlans(on: dateKey)
                    let dayNumber = calendar.component(.day, from: dateKey.toDate(calendar: calendar))

                    Button {
                        selectDate(dateKey)
                    } label: {
                        VStack(spacing: 5) {
                            HStack {
                                Text("\(dayNumber)")
                                    .font(Theme.font(size: 12, weight: isToday || isSelected ? .bold : .regular))
                                    .foregroundStyle(isToday ? .white : (entry.inMonth ? Theme.ink : Theme.tertiaryInk.opacity(0.6)))
                                    .monospacedDigit()
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(isToday ? Theme.accent : Color.clear))
                                Spacer()
                            }

                            Spacer(minLength: 0)

                            if !dayPlans.isEmpty {
                                HStack(spacing: 3) {
                                    ForEach(dayPlans.prefix(3)) { plan in
                                        Circle()
                                            .fill(plan.isReadyToPublish ? Theme.accent : SocialPlatformPalette.color(for: plan.platform))
                                            .frame(width: 5.5, height: 5.5)
                                    }
                                    Spacer()
                                    if dayPlans.count > 1 {
                                        Text("\(dayPlans.count)")
                                            .font(Theme.font(size: 9.5, weight: .medium))
                                            .foregroundStyle(Theme.tertiaryInk)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        .padding(7)
                        .frame(height: 60)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    isSelected ? Theme.accentSoft.opacity(0.65)
                                    : (isHovered ? Theme.subtleFill : Theme.subtleFill.opacity(entry.inMonth ? 0.45 : 0.16))
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Theme.accent.opacity(0.6) : Theme.hairline.opacity(entry.inMonth ? 0.8 : 0.3), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in
                        hoveredDayKey = inside ? dateKey : (hoveredDayKey == dateKey ? nil : hoveredDayKey)
                    }
                }
            }
        }
    }

    private var weekStripView: some View {
        let today = DateKey.today()

        return HStack(alignment: .top, spacing: 8) {
            ForEach(weekGridDays, id: \.self) { dateKey in
                let date = dateKey.toDate(calendar: calendar)
                let isToday = dateKey == today
                let isSelected = dateKey == selectedDate
                let dayPlans = store.socialPlans(on: dateKey)

                Button {
                    selectDate(dateKey)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(dayWeekdayShort(date).uppercased())
                                    .font(Theme.font(size: 9.5, weight: .medium))
                                    .tracking(0.6)
                                    .foregroundStyle(isToday ? Theme.accent : Theme.tertiaryInk)
                                Text("\(calendar.component(.day, from: date))")
                                    .font(Theme.font(size: 16, weight: .bold))
                                    .foregroundStyle(isToday ? .white : Theme.ink)
                                    .monospacedDigit()
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(isToday ? Theme.accent : Color.clear))
                            }
                            Spacer()
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(dayPlans.prefix(3)) { plan in
                                let tint = plan.isReadyToPublish ? Theme.accent : SocialPlatformPalette.color(for: plan.platform)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(plan.title)
                                        .font(Theme.font(size: 10, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text("\(plan.platform)  |  \(plan.completedStageCount)/\(plan.totalStageCount)")
                                        .font(Theme.font(size: 9))
                                        .foregroundStyle(tint)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 5).fill(tint.opacity(0.14)))
                            }
                            if dayPlans.count > 3 {
                                Text("+\(dayPlans.count - 3) more")
                                    .font(Theme.font(size: 9.5))
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(minHeight: 132, alignment: .topLeading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? Theme.accentSoft.opacity(0.6) : Theme.subtleFill.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? Theme.accent.opacity(0.6) : Theme.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var selectedDayPane: some View {
        let dayPlans = store.socialPlans(on: selectedDate)

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedDateTitle)
                        .font(Theme.font(size: 14.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("\(dayPlans.count) \(dayPlans.count == 1 ? "post" : "posts") scheduled")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                }
                Spacer()
                Button {
                    showingAddPlan = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 26, height: 26)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft))
                }
                .buttonStyle(.plain)
                .help("Schedule content on this date")
            }

            if dayPlans.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No content planned for this day.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                    Button("Plan a post") {
                        showingAddPlan = true
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)
                }
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 10) {
                    ForEach(dayPlans) { plan in
                        compactPlanCard(plan)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func compactPlanCard(_ plan: SocialContentPlan) -> some View {
        let tint = SocialPlatformPalette.color(for: plan.platform)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: SocialPlatformOption.systemImage(for: plan.platform))
                    .font(.system(size: 10.5))
                    .foregroundStyle(tint)
                Text(plan.platform)
                    .font(Theme.font(size: 10.5, weight: .medium))
                    .foregroundStyle(tint)
                Spacer()
                Text("\(plan.completedStageCount)/\(plan.totalStageCount)")
                    .font(Theme.font(size: 10.5, weight: .medium))
                    .foregroundStyle(plan.isReadyToPublish ? Theme.accent : Theme.secondaryInk)
                    .monospacedDigit()
            }

            Button {
                editingPlan = plan
            } label: {
                Text(plan.title)
                    .font(Theme.font(size: 13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            // Inline stage ticks
            HStack(spacing: 5) {
                ForEach(SocialStage.allCases) { stage in
                    let done = plan.isStageDone(stage)
                    Button {
                        store.toggleSocialStage(stage, on: plan.id)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: done ? "checkmark" : "")
                                .font(.system(size: 7.5, weight: .bold))
                            Text(stage.shortLabel)
                                .font(Theme.font(size: 9.5, weight: done ? .medium : .regular))
                        }
                        .foregroundStyle(done ? .white : Theme.secondaryInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 4.5).fill(done ? Theme.accent : Theme.surface.opacity(0.8)))
                    }
                    .buttonStyle(.plain)
                    .help("Toggle \(stage.label)")
                }
            }
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill.opacity(0.7)))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
    }

    // MARK: - Upcoming Content List

    private var upcomingPlansCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Content Pipeline")
                            .font(Theme.font(size: 17, weight: .bold))
                            .tracking(-0.2)
                            .foregroundStyle(Theme.ink)
                        Text("Click any stage pill to tick off progress directly.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showReadyPlans.toggle()
                    } label: {
                        Text(showReadyPlans ? "Hide Ready" : "Show Ready")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(!showReadyPlans ? Theme.accent : Theme.secondaryInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(!showReadyPlans ? Theme.accentSoft : Theme.subtleFill))
                    }
                    .buttonStyle(.plain)

                    if !activePlatforms.isEmpty {
                        Menu {
                            Button("All Platforms") { platformFilter = nil }
                            Divider()
                            ForEach(activePlatforms, id: \.self) { name in
                                Button {
                                    platformFilter = name
                                } label: {
                                    if platformFilter == name {
                                        Label(name, systemImage: "checkmark")
                                    } else {
                                        Text(name)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(platformFilter ?? "All Platforms")
                                    .font(Theme.font(size: 11.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, lineWidth: 0.8))
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }

                if filteredPlans.isEmpty {
                    Text(store.socialPlanner.plans.isEmpty ? "No content plans yet. Add your first post to start tracking." : "No matching content plans.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredPlans.enumerated()), id: \.element.id) { index, plan in
                            pipelineRow(plan)
                            if index < filteredPlans.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private func pipelineRow(_ plan: SocialContentPlan) -> some View {
        let isHovered = hoveredPlanId == plan.id
        let tint = SocialPlatformPalette.color(for: plan.platform)
        let days = plan.daysUntil(from: .today())
        let countdownColor: Color = {
            if plan.isReadyToPublish { return Theme.accent }
            if days < 0 { return .red }
            if days <= 2 { return Theme.color(for: .rose) }
            if days <= 5 { return Theme.color(for: .amber) }
            return Theme.secondaryInk
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(plan.title)
                            .font(Theme.font(size: 14, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        HStack(spacing: 4) {
                            Image(systemName: SocialPlatformOption.systemImage(for: plan.platform))
                                .font(.system(size: 9.5))
                            Text(plan.platform)
                                .font(Theme.font(size: 10, weight: .medium))
                        }
                        .foregroundStyle(tint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(tint.opacity(0.14)))
                    }
                    if !plan.notes.isEmpty {
                        Text(plan.notes)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .lineLimit(1)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(shortDateLabel(plan.dueDate))
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                    Text(plan.countdownLabel(from: .today()))
                        .font(Theme.font(size: 11, weight: .medium))
                        .foregroundStyle(countdownColor)
                }

                HStack(spacing: 8) {
                    Button {
                        editingPlan = plan
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.deleteSocialPlan(plan.id)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                }
                .opacity(isHovered ? 1 : 0)
                .frame(width: 38, alignment: .trailing)
            }

            // 5 requested checklist ticks
            HStack(spacing: 8) {
                ForEach(SocialStage.allCases) { stage in
                    let done = plan.isStageDone(stage)
                    Button {
                        store.toggleSocialStage(stage, on: plan.id)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: done ? "checkmark.square.fill" : "square")
                                .font(.system(size: 12))
                                .foregroundStyle(done ? Theme.accent : Theme.tertiaryInk)
                            Text(stage.label)
                                .font(Theme.font(size: 11, weight: done ? .medium : .regular))
                                .foregroundStyle(done ? Theme.ink : Theme.secondaryInk)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(done ? Theme.accentSoft.opacity(0.65) : Theme.subtleFill)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Text("\(plan.completedStageCount)/\(plan.totalStageCount)")
                    .font(Theme.font(size: 11, weight: .medium))
                    .foregroundStyle(plan.isReadyToPublish ? Theme.accent : Theme.tertiaryInk)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredPlanId = inside ? plan.id : (hoveredPlanId == plan.id ? nil : hoveredPlanId)
        }
    }

    // MARK: - Helpers

    private func selectDate(_ key: DateKey) {
        selectedDate = key
        let date = key.toDate(calendar: calendar)
        if let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) {
            displayedMonthStart = monthStart
        }
    }

    private func shiftCalendar(by delta: Int) {
        if calendarMode == .month {
            if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonthStart) {
                displayedMonthStart = next
            }
        } else {
            selectDate(selectedDate.adding(days: delta * 7))
        }
    }

    private var selectedDateTitle: String {
        if selectedDate == .today() { return "Today" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, d MMM"
        return formatter.string(from: selectedDate.toDate(calendar: calendar))
    }

    private func dayWeekdayShort(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    private func shortDateLabel(_ key: DateKey) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: key.toDate(calendar: calendar))
    }
}

struct SocialContentEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCreatedAt: Date
    private let platformOptions: [String]

    @State private var title: String
    @State private var platform: String
    @State private var dueDate: Date
    @State private var planningDone: Bool
    @State private var scriptingDone: Bool
    @State private var recordingDone: Bool
    @State private var editedDone: Bool
    @State private var thumbnailDescriptionDone: Bool
    @State private var notes: String

    let onSave: (SocialContentPlan) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        plan: SocialContentPlan? = nil,
        defaultDueDate: DateKey = .today(),
        platformOptions: [String] = UIPreferences.defaultSocialPlatforms,
        onSave: @escaping (SocialContentPlan) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (plan == nil)
        self.existingId = plan?.id
        self.existingCreatedAt = plan?.createdAt ?? Date()
        self.platformOptions = platformOptions

        self._title = State(initialValue: plan?.title ?? "")
        self._platform = State(initialValue: plan?.platform ?? platformOptions.first ?? "YouTube")
        self._dueDate = State(initialValue: (plan?.dueDate ?? defaultDueDate).toDate())
        self._planningDone = State(initialValue: plan?.planningDone ?? false)
        self._scriptingDone = State(initialValue: plan?.scriptingDone ?? false)
        self._recordingDone = State(initialValue: plan?.recordingDone ?? false)
        self._editedDone = State(initialValue: plan?.editedDone ?? false)
        self._thumbnailDescriptionDone = State(initialValue: plan?.thumbnailDescriptionDone ?? false)
        self._notes = State(initialValue: plan?.notes ?? "")
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(isNew ? "New Content Plan" : "Edit Content Plan")
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Title")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField("e.g. Mac Setup Tour 2027, Productivity Reel", text: $title)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13.5))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Platform")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        HStack(spacing: 6) {
                            TextField("Platform", text: $platform)
                                .textFieldStyle(.plain)
                                .font(Theme.font(size: 13))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                            Menu {
                                ForEach(platformOptions, id: \.self) { optionName in
                                    Button {
                                        platform = optionName
                                    } label: {
                                        Label(optionName, systemImage: SocialPlatformOption.systemImage(for: optionName))
                                    }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Theme.secondaryInk)
                                    .frame(width: 32, height: 32)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Due Date")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        DatePicker("", selection: $dueDate, displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Checklist")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)

                    VStack(spacing: 0) {
                        stageToggleRow(label: "Planning", isOn: $planningDone)
                        Divider().opacity(0.35)
                        stageToggleRow(label: "Scripting", isOn: $scriptingDone)
                        Divider().opacity(0.35)
                        stageToggleRow(label: "Recording", isOn: $recordingDone)
                        Divider().opacity(0.35)
                        stageToggleRow(label: "Edited", isOn: $editedDone)
                        Divider().opacity(0.35)
                        stageToggleRow(label: "Thumbnail / Description", isOn: $thumbnailDescriptionDone)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Notes")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextEditor(text: $notes)
                        .font(Theme.font(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 92)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                Divider().opacity(0.45)

                HStack {
                    if let onDelete {
                        Button("Delete", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(.red)
                    }
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)

                    Button(isNew ? "Add Plan" : "Save") {
                        let cleanedPlatform = platform.trimmingCharacters(in: .whitespacesAndNewlines)
                        let plan = SocialContentPlan(
                            id: existingId ?? UUID(),
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            platform: cleanedPlatform.isEmpty ? "YouTube" : cleanedPlatform,
                            planningDone: planningDone,
                            scriptingDone: scriptingDone,
                            recordingDone: recordingDone,
                            editedDone: editedDone,
                            thumbnailDescriptionDone: thumbnailDescriptionDone,
                            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            dueDate: DateKey(date: dueDate),
                            createdAt: existingCreatedAt
                        )
                        onSave(plan)
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .font(Theme.font(size: 12.5, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(canSave ? Theme.accent : Theme.tertiaryInk.opacity(0.4)))
                    .disabled(!canSave)
                }
            }
            .padding(24)
        }
        .frame(width: 470)
        .frame(maxHeight: 620)
        .background(Theme.surface)
    }

    private func stageToggleRow(label: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isOn.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(.system(size: 15))
                    .foregroundStyle(isOn.wrappedValue ? Theme.accent : Theme.tertiaryInk)
                Text(label)
                    .font(Theme.font(size: 13, weight: isOn.wrappedValue ? .medium : .regular))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

enum SocialPlatformPalette {
    static func color(for platform: String) -> Color {
        switch platform.lowercased() {
        case "youtube": return Theme.color(for: .rose)
        case "instagram": return Theme.color(for: .plum)
        case "tiktok": return Theme.color(for: .slate)
        case "x", "twitter": return Theme.color(for: .graphite)
        case "linkedin": return Theme.color(for: .slate)
        case "newsletter", "blog": return Theme.color(for: .amber)
        case "podcast": return Theme.accent
        default: return Theme.accent
        }
    }
}
