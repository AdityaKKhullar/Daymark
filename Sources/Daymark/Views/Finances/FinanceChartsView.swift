import Charts
import SwiftUI

private struct TrendPoint: Identifiable {
    let month: MonthKey
    let series: String
    let amount: Double
    var id: String { "\(month.rawValue)-\(series)" }
}

private struct BreakdownSlice: Identifiable {
    let label: String
    let amount: Double
    let color: Color
    var id: String { label }
}

struct FinanceLineChartCard: View {
    @Bindable var store: PlannerStore
    @State private var range: FinanceTrendRange = .quarter

    private var selectedMonth: MonthKey { store.selectedMonth }

    private var months: [MonthKey] {
        switch range {
        case .quarter:
            return MonthKey.monthsInQuarter(selectedMonth.quarterKey)
        case .year:
            return MonthKey.monthsInYear(selectedMonth.year)
        }
    }

    private var points: [TrendPoint] {
        var result: [TrendPoint] = []
        for month in months {
            let summary = store.financeSummary(for: month)
            result.append(TrendPoint(month: month, series: "Income", amount: summary.income))
            result.append(TrendPoint(month: month, series: "Spending", amount: summary.expenses))
        }
        return result
    }

    private var hasAnyData: Bool {
        points.contains { $0.amount > 0 }
    }

    var body: some View {
        PlannerCard(padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Spending & Income")
                            .font(Theme.font(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text(range == .quarter ? selectedMonth.quarterKey.displayTitle : String(selectedMonth.year))
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }

                    Spacer()

                    HStack(spacing: 3) {
                        ForEach(FinanceTrendRange.allCases) { option in
                            let selected = range == option
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    range = option
                                }
                            } label: {
                                Text(option.label)
                                    .font(Theme.font(size: 11, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Theme.surface : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                }

                // Inline legend
                HStack(spacing: 16) {
                    legendDot(label: "Income", color: Theme.accent)
                    legendDot(label: "Spending", color: Theme.color(for: .rose))
                }

                if !hasAnyData {
                    VStack(spacing: 6) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text("Add entries to see trends over time")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .frame(maxWidth: .infinity, minHeight: 190)
                } else {
                    Chart(points) { point in
                        LineMark(
                            x: .value("Month", point.month.shortMonthTitle),
                            y: .value("Amount", point.amount),
                            series: .value("Series", point.series)
                        )
                        .foregroundStyle(by: .value("Series", point.series))
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))

                        PointMark(
                            x: .value("Month", point.month.shortMonthTitle),
                            y: .value("Amount", point.amount)
                        )
                        .foregroundStyle(by: .value("Series", point.series))
                        .symbolSize(point.month == selectedMonth ? 48 : 26)
                    }
                    .chartForegroundStyleScale([
                        "Income": Theme.accent,
                        "Spending": Theme.color(for: .rose)
                    ])
                    .chartLegend(.hidden)
                    .chartXAxis {
                        AxisMarks { value in
                            AxisValueLabel()
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine()
                                .foregroundStyle(Theme.hairline)
                            AxisValueLabel {
                                if let amount = value.as(Double.self) {
                                    Text(FinanceFormatter.compact(amount, currency: store.financeSettings.currency, numberSystem: store.financeSettings.numberSystem))
                                        .font(Theme.font(size: 10))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }
                            }
                        }
                    }
                    .frame(height: 190)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func legendDot(label: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(Theme.font(size: 11.5))
                .foregroundStyle(Theme.secondaryInk)
        }
    }
}

struct FinancePieChartCard: View {
    @Bindable var store: PlannerStore
    @State private var selectedKind: FinanceEntryKind = .expense
    @State private var grouping: FinanceBreakdownGrouping = .category

    private var entries: [FinanceEntry] {
        let doc = store.financeMonths[store.selectedMonth] ?? MonthFinanceDocument(month: store.selectedMonth)
        return doc.entries.filter { $0.kind == selectedKind }
    }

    private var totalAmount: Double {
        entries.reduce(0) { $0 + $1.amount }
    }

    private var palette: [Color] {
        [
            Theme.accent,
            Theme.color(for: .slate),
            Theme.color(for: .amber),
            Theme.color(for: .rose),
            Theme.color(for: .plum),
            Theme.color(for: .graphite),
            Theme.accent.opacity(0.55),
            Theme.color(for: .slate).opacity(0.55)
        ]
    }

    private var slices: [BreakdownSlice] {
        var totals: [String: Double] = [:]
        for entry in entries {
            let key = grouping == .category
                ? entry.category
                : store.financeSettings.paymentModeName(for: entry.paymentMethodId)
            totals[key, default: 0] += entry.amount
        }
        return totals
            .sorted { $0.value > $1.value }
            .enumerated()
            .map { index, pair in
                BreakdownSlice(
                    label: pair.key,
                    amount: pair.value,
                    color: palette[index % palette.count]
                )
            }
    }

    var body: some View {
        PlannerCard(padding: 24) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Breakdown")
                            .font(Theme.font(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Text(store.selectedMonth.displayTitle)
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }

                    Spacer()

                    // Spending / Income mini switch
                    HStack(spacing: 2) {
                        ForEach(FinanceEntryKind.allCases) { kind in
                            let selected = selectedKind == kind
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    selectedKind = kind
                                }
                            } label: {
                                Text(kind.label)
                                    .font(Theme.font(size: 11, weight: selected ? .medium : .regular))
                                    .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Theme.surface : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(2)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                }

                // Category (default) / Payment Mode switch
                HStack(spacing: 6) {
                    ForEach(FinanceBreakdownGrouping.allCases) { option in
                        let selected = grouping == option
                        Button {
                            withAnimation(.easeOut(duration: 0.14)) {
                                grouping = option
                            }
                        } label: {
                            Text("By \(option.label)")
                                .font(Theme.font(size: 11, weight: selected ? .medium : .regular))
                                .foregroundStyle(selected ? Theme.accent : Theme.tertiaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(selected ? Theme.accentSoft : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if slices.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "chart.pie")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text("No \(selectedKind.label.lowercased()) for this month")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .frame(maxWidth: .infinity, minHeight: 190)
                } else {
                    HStack(alignment: .center, spacing: 20) {
                        ZStack {
                            Chart(slices) { slice in
                                SectorMark(
                                    angle: .value("Amount", slice.amount),
                                    innerRadius: .ratio(0.58),
                                    angularInset: 1.5
                                )
                                .foregroundStyle(slice.color)
                                .cornerRadius(3)
                            }
                            .frame(width: 164, height: 164)

                            VStack(spacing: 2) {
                                Text(FinanceFormatter.compact(totalAmount, currency: store.financeSettings.currency, numberSystem: store.financeSettings.numberSystem))
                                    .font(Theme.font(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                    .monospacedDigit()
                                Text("TOTAL")
                                    .font(Theme.font(size: 8.5, weight: .medium))
                                    .tracking(0.8)
                                    .foregroundStyle(Theme.tertiaryInk)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(slices.prefix(6)) { slice in
                                let pct = totalAmount > 0 ? Int(((slice.amount / totalAmount) * 100).rounded()) : 0
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(slice.color)
                                        .frame(width: 7, height: 7)
                                    Text(slice.label)
                                        .font(Theme.font(size: 12))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text("\(pct)%")
                                        .font(Theme.font(size: 11))
                                        .foregroundStyle(Theme.tertiaryInk)
                                        .monospacedDigit()
                                    Text(FinanceFormatter.compact(slice.amount, currency: store.financeSettings.currency, numberSystem: store.financeSettings.numberSystem))
                                        .font(Theme.font(size: 11.5, weight: .medium))
                                        .foregroundStyle(Theme.secondaryInk)
                                        .monospacedDigit()
                                        .frame(minWidth: 46, alignment: .trailing)
                                }
                            }
                            if slices.count > 6 {
                                Text("+\(slices.count - 6) more")
                                    .font(Theme.font(size: 11))
                                    .foregroundStyle(Theme.tertiaryInk)
                                    .padding(.leading, 15)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 190)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}
