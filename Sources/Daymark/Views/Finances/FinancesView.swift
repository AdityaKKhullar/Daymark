import SwiftUI

struct FinancesView: View {
    @Bindable var store: PlannerStore

    @State private var sortOption: FinanceSortOption = .dateDescending
    @State private var filterOption: FinanceFilterOption = .all

    @State private var showingAddExpense = false
    @State private var showingAddIncome = false
    @State private var showingAddSubscription = false
    @State private var showingAddSIP = false
    @State private var showingAddInstalment = false

    @State private var editingEntry: FinanceEntry? = nil
    @State private var editingSubscription: SubscriptionItem? = nil
    @State private var editingSIP: SIPItem? = nil
    @State private var editingInstalment: InstalmentItem? = nil

    @State private var hoveredEntryId: UUID? = nil
    @State private var hoveredSubscriptionId: UUID? = nil
    @State private var hoveredSIPId: UUID? = nil
    @State private var hoveredInstalmentId: UUID? = nil

    private var month: MonthKey { store.selectedMonth }
    private var isCurrentMonth: Bool { month == .current() }
    private var currency: FinanceCurrency { store.financeSettings.currency }
    private var numberSystem: FinanceNumberSystem { store.financeSettings.numberSystem }

    private var monthDoc: MonthFinanceDocument {
        store.financeMonths[month] ?? MonthFinanceDocument(month: month)
    }

    private var filteredSortedEntries: [FinanceEntry] {
        let filtered: [FinanceEntry]
        switch filterOption {
        case .all:
            filtered = monthDoc.entries
        case .expenses:
            filtered = monthDoc.entries.filter { $0.kind == .expense }
        case .income:
            filtered = monthDoc.entries.filter { $0.kind == .income }
        }
        return MonthFinanceDocument.sortEntries(filtered, by: sortOption, settings: store.financeSettings)
    }

    private var monthlySubscriptionsTotal: Double {
        store.subscriptions.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        Group {
            if !store.financeSettings.hasSelectedCurrency {
                FinanceCurrencySetupView(store: store)
            } else {
                financesDashboard
            }
        }
        .background(Theme.canvas)
    }

    private var financesDashboard: some View {
        let prefs = store.config.uiPreferences
        return ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                header
                summaryRow
                if prefs.showFinanceBalances {
                    accountBalancesStrip
                }

                if prefs.showFinanceCharts {
                    // Analytics: Line chart (Quarter default / Year) + Pie chart (Category default / Payment Mode)
                    HStack(alignment: .top, spacing: 22) {
                        FinanceLineChartCard(store: store)
                            .frame(maxWidth: .infinity)
                        FinancePieChartCard(store: store)
                            .frame(maxWidth: .infinity)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }

                // Monthly transactions list
                transactionsCard

                if prefs.showFinanceSubscriptions {
                    // Separate recurring subscriptions area
                    subscriptionsCard
                }

                if prefs.showFinanceSIPs {
                    // Systematic Investments Plan (SIP) area
                    sipsCard
                }

                if prefs.showFinanceInstalments {
                    // Instalments area
                    instalmentsCard
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(isPresented: $showingAddExpense) {
            TransactionEditorSheet(settings: store.financeSettings) { entry in
                store.addFinanceEntry(entry)
            }
        }
        .sheet(isPresented: $showingAddIncome) {
            IncomeEditorSheet(settings: store.financeSettings) { entry in
                store.addFinanceEntry(entry)
            }
        }
        .sheet(isPresented: $showingAddSubscription) {
            SubscriptionEditorSheet(defaultStartMonth: month, settings: store.financeSettings) { sub in
                store.addSubscription(sub)
            }
        }
        .sheet(item: $editingEntry) { entry in
            let originMonth = MonthKey(dateKey: entry.date) ?? month
            if entry.kind == .income {
                IncomeEditorSheet(entry: entry, settings: store.financeSettings) { updated in
                    store.updateFinanceEntry(updated, from: originMonth)
                } onDelete: {
                    store.deleteFinanceEntry(entry.id, from: originMonth)
                }
            } else {
                TransactionEditorSheet(entry: entry, settings: store.financeSettings) { updated in
                    store.updateFinanceEntry(updated, from: originMonth)
                } onDelete: {
                    store.deleteFinanceEntry(entry.id, from: originMonth)
                }
            }
        }
        .sheet(item: $editingSubscription) { sub in
            SubscriptionEditorSheet(subscription: sub, defaultStartMonth: sub.startMonth, settings: store.financeSettings) { updated in
                store.updateSubscription(updated)
            } onDelete: {
                store.deleteSubscription(sub.id)
            }
        }
        .sheet(isPresented: $showingAddSIP) {
            SIPEditorSheet(viewingMonth: month, settings: store.financeSettings) { sip in
                store.addSIP(sip)
            }
        }
        .sheet(item: $editingSIP) { sip in
            SIPEditorSheet(sip: sip, viewingMonth: month, settings: store.financeSettings) { updated in
                store.updateSIP(updated, from: month)
            } onDelete: {
                store.deleteSIP(sip.id, from: month)
            }
        }
        .sheet(isPresented: $showingAddInstalment) {
            InstalmentEditorSheet(viewingMonth: month, settings: store.financeSettings) { item in
                store.addInstalment(item)
            }
        }
        .sheet(item: $editingInstalment) { item in
            InstalmentEditorSheet(instalment: item, viewingMonth: month, settings: store.financeSettings) { updated in
                store.updateInstalment(updated)
            } onDelete: {
                store.deleteInstalment(item.id)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(month.displayTitle)
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)

                    if isCurrentMonth {
                        Text("THIS MONTH")
                            .font(Theme.font(size: 9.5, weight: .medium))
                            .tracking(0.9)
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                }

                Text("Monthly Finances")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            // Month switcher
            HStack(spacing: 2) {
                Button {
                    store.shiftFinanceMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Previous month")

                Button {
                    store.goToCurrentFinanceMonth()
                } label: {
                    Text("Current")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(isCurrentMonth ? Theme.tertiaryInk : Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCurrentMonth)

                Button {
                    store.shiftFinanceMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Next month")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

            // Add Income button
            Button {
                showingAddIncome = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Income")
                        .font(Theme.font(size: 12.5, weight: .medium))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)

            // Add Transaction (Expense) button
            Button {
                showingAddExpense = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Transaction")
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
        let carried = store.carriedForwardBalance(into: month)
        let closing = store.closingBalance(for: month)
        let showCarryForward = store.financeSettings.carryForwardMonthlyBalance

        return HStack(spacing: 20) {
            if showCarryForward {
                summaryCard(
                    label: "Carried Forward",
                    value: signedFormatted(carried),
                    tint: carried < 0 ? Theme.color(for: .rose) : (carried > 0 ? Theme.accent : Theme.secondaryInk),
                    icon: "arrow.uturn.right"
                )
            }
            summaryCard(
                label: "Income",
                value: FinanceFormatter.format(monthDoc.totalIncome, currency: currency, numberSystem: numberSystem),
                tint: Theme.accent,
                icon: "arrow.down.left"
            )
            summaryCard(
                label: "Spending",
                value: FinanceFormatter.format(monthDoc.totalExpenses, currency: currency, numberSystem: numberSystem),
                tint: Theme.color(for: .rose),
                icon: "arrow.up.right"
            )
            summaryCard(
                label: showCarryForward ? "Closing Balance" : "Net Balance",
                value: signedFormatted(showCarryForward ? closing : monthDoc.netBalance),
                tint: (showCarryForward ? closing : monthDoc.netBalance) < 0 ? Theme.color(for: .rose) : Theme.ink,
                icon: "equal"
            )
        }
    }

    private func signedFormatted(_ amount: Double) -> String {
        if amount > 0 {
            return "+\(FinanceFormatter.format(amount, currency: currency, numberSystem: numberSystem))"
        }
        return FinanceFormatter.format(amount, currency: currency, numberSystem: numberSystem)
    }

    private var accountBalancesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(store.financeSettings.paymentModes) { mode in
                    let bal = store.financeSettings.carryForwardMonthlyBalance
                        ? store.balance(for: mode, through: month)
                        : store.currentBalance(for: mode)
                    HStack(spacing: 10) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(bal < 0 ? Theme.color(for: .rose) : Theme.accent)
                            .frame(width: 24, height: 24)
                            .background(
                                Circle()
                                    .fill(bal < 0 ? Theme.color(for: .rose).opacity(0.14) : Theme.accentSoft)
                            )

                        VStack(alignment: .leading, spacing: 1) {
                            Text(mode.name)
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.secondaryInk)
                            Text(FinanceFormatter.format(bal, currency: currency, numberSystem: numberSystem))
                                .font(Theme.font(size: 13, weight: .bold))
                                .foregroundStyle(bal < 0 ? Theme.color(for: .rose) : Theme.ink)
                                .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                }
            }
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
                    .font(Theme.font(size: 22, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(tint)
                    .monospacedDigit()
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
            }
        }
    }

    private var transactionsCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Transactions")
                        .font(Theme.font(size: 17, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)

                    Text("\(filteredSortedEntries.count)")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()

                    Spacer()

                    // Filter: All / Expenses / Income
                    HStack(spacing: 2) {
                        ForEach(FinanceFilterOption.allCases) { option in
                            let selected = filterOption == option
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    filterOption = option
                                }
                            } label: {
                                Text(option.label)
                                    .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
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

                    // Sort menu
                    Menu {
                        ForEach(FinanceSortOption.allCases) { option in
                            Button {
                                sortOption = option
                            } label: {
                                if sortOption == option {
                                    Label(option.label, systemImage: "checkmark")
                                } else {
                                    Text(option.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                            Text(sortOption.label)
                                .font(Theme.font(size: 11.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.8))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                if filteredSortedEntries.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: currency.sidebarSystemImage)
                            .font(.system(size: 24, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text("No entries recorded for \(month.displayTitle)")
                            .font(Theme.font(size: 13))
                            .foregroundStyle(Theme.secondaryInk)
                        HStack(spacing: 14) {
                            Button("Add transaction") { showingAddExpense = true }
                                .buttonStyle(.plain)
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.accent)
                            Button("Add income") { showingAddIncome = true }
                                .buttonStyle(.plain)
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredSortedEntries.enumerated()), id: \.element.id) { index, entry in
                            transactionRow(entry)
                            if index < filteredSortedEntries.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private func transactionRow(_ entry: FinanceEntry) -> some View {
        let isHovered = hoveredEntryId == entry.id
        let isIncome = entry.kind == .income

        return HStack(spacing: 14) {
            // Date column
            Text(shortDayLabel(entry.date))
                .font(Theme.font(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondaryInk)
                .frame(width: 52, alignment: .leading)
                .monospacedDigit()

            // Name & recurring badge
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.title)
                        .font(Theme.font(size: 13.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)

                    if entry.subscriptionId != nil {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .help("Recurring subscription")
                    } else if entry.sipId != nil {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(Theme.color(for: .slate))
                            .help("Systematic Investment Plan")
                    } else if entry.instalmentId != nil {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(Theme.color(for: .amber))
                            .help("Monthly instalment")
                    }
                }

                Text(entry.category)
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.tertiaryInk)
            }

            Spacer(minLength: 8)

            // Payment mode badge
            HStack(spacing: 5) {
                Image(systemName: store.financeSettings.paymentModeIcon(for: entry.paymentMethodId))
                    .font(.system(size: 10))
                Text(store.financeSettings.paymentModeName(for: entry.paymentMethodId))
                    .font(Theme.font(size: 11))
            }
            .foregroundStyle(Theme.secondaryInk)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(Theme.subtleFill))

            // Amount
            Text("\(isIncome ? "+" : "−")\(FinanceFormatter.format(entry.amount, currency: currency, numberSystem: numberSystem))")
                .font(Theme.font(size: 13.5, weight: .medium))
                .foregroundStyle(isIncome ? Theme.accent : Theme.ink)
                .monospacedDigit()
                .frame(width: 110, alignment: .trailing)

            // Hover actions
            HStack(spacing: 8) {
                Button {
                    editingEntry = entry
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Edit")

                Button {
                    let origin = MonthKey(dateKey: entry.date) ?? month
                    store.deleteFinanceEntry(entry.id, from: origin)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Delete")
            }
            .opacity(isHovered ? 1 : 0)
            .frame(width: 38, alignment: .trailing)
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredEntryId = inside ? entry.id : (hoveredEntryId == entry.id ? nil : hoveredEntryId)
        }
    }

    private var subscriptionsCard: some View {
        let sortedSubs = store.subscriptions.sorted { $0.dueDay < $1.dueDay }

        return PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("Subscriptions")
                                .font(Theme.font(size: 17, weight: .bold))
                                .tracking(-0.2)
                                .foregroundStyle(Theme.ink)
                            if !sortedSubs.isEmpty {
                                Text("\(FinanceFormatter.format(monthlySubscriptionsTotal, currency: currency, numberSystem: numberSystem)) / month")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.secondaryInk)
                                    .monospacedDigit()
                            }
                        }
                        Text("Automatically added to every month's tracker on their due date until removed.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showingAddSubscription = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("Add Subscription")
                                .font(Theme.font(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                if sortedSubs.isEmpty {
                    Text("No recurring subscriptions yet.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(sortedSubs.enumerated()), id: \.element.id) { index, sub in
                            let isHovered = hoveredSubscriptionId == sub.id

                            HStack(spacing: 14) {
                                Text("Day \(sub.dueDay)")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 52, alignment: .leading)
                                    .monospacedDigit()

                                Text(sub.name)
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)

                                Spacer()

                                HStack(spacing: 5) {
                                    Image(systemName: store.financeSettings.paymentModeIcon(for: sub.paymentMethodId))
                                        .font(.system(size: 10))
                                    Text(store.financeSettings.paymentModeName(for: sub.paymentMethodId))
                                        .font(Theme.font(size: 11))
                                }
                                .foregroundStyle(Theme.secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Theme.subtleFill))

                                Text(FinanceFormatter.format(sub.amount, currency: currency, numberSystem: numberSystem))
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .monospacedDigit()
                                    .frame(width: 100, alignment: .trailing)

                                HStack(spacing: 8) {
                                    Button {
                                        editingSubscription = sub
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit subscription")

                                    Button {
                                        store.deleteSubscription(sub.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete subscription")
                                }
                                .opacity(isHovered ? 1 : 0)
                                .frame(width: 38, alignment: .trailing)
                            }
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                hoveredSubscriptionId = inside ? sub.id : (hoveredSubscriptionId == sub.id ? nil : hoveredSubscriptionId)
                            }

                            if index < sortedSubs.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private var sipsCard: some View {
        let activeList = store.activeSIPs(in: month)
        let totalSIPs = activeList.reduce(0) { $0 + $1.amount }

        return PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("Systematic Investments Plan")
                                .font(Theme.font(size: 17, weight: .bold))
                                .tracking(-0.2)
                                .foregroundStyle(Theme.ink)
                            if !activeList.isEmpty {
                                Text("\(FinanceFormatter.format(totalSIPs, currency: currency, numberSystem: numberSystem)) / month")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.secondaryInk)
                                    .monospacedDigit()
                            }
                        }
                        Text("Automatically added every month as Investments until modified or deleted from another month.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showingAddSIP = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("Add Investment")
                                .font(Theme.font(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                if activeList.isEmpty {
                    Text("No active systematic investments for \(month.displayTitle).")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(activeList.enumerated()), id: \.element.id) { index, sip in
                            let isHovered = hoveredSIPId == sip.id

                            HStack(spacing: 14) {
                                Text("Day \(sip.dueDay)")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.color(for: .slate))
                                    .frame(width: 52, alignment: .leading)
                                    .monospacedDigit()

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sip.name)
                                        .font(Theme.font(size: 13.5, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text("Investments")
                                        .font(Theme.font(size: 11))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }

                                Spacer()

                                HStack(spacing: 5) {
                                    Image(systemName: store.financeSettings.paymentModeIcon(for: sip.paymentMethodId))
                                        .font(.system(size: 10))
                                    Text(store.financeSettings.paymentModeName(for: sip.paymentMethodId))
                                        .font(Theme.font(size: 11))
                                }
                                .foregroundStyle(Theme.secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Theme.subtleFill))

                                Text(FinanceFormatter.format(sip.amount, currency: currency, numberSystem: numberSystem))
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .monospacedDigit()
                                    .frame(width: 100, alignment: .trailing)

                                HStack(spacing: 8) {
                                    Button {
                                        editingSIP = sip
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit SIP")

                                    Button {
                                        store.deleteSIP(sip.id, from: month)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help(month > sip.startMonth ? "Stop SIP from this month" : "Delete SIP")
                                }
                                .opacity(isHovered ? 1 : 0)
                                .frame(width: 38, alignment: .trailing)
                            }
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                hoveredSIPId = inside ? sip.id : (hoveredSIPId == sip.id ? nil : hoveredSIPId)
                            }

                            if index < activeList.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private var instalmentsCard: some View {
        let activeList = store.activeInstalments(in: month)
        let totalInstalments = activeList.reduce(0) { $0 + $1.amount }

        return PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("Instalments")
                                .font(Theme.font(size: 17, weight: .bold))
                                .tracking(-0.2)
                                .foregroundStyle(Theme.ink)
                            if !activeList.isEmpty {
                                Text("\(FinanceFormatter.format(totalInstalments, currency: currency, numberSystem: numberSystem)) / month")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.secondaryInk)
                                    .monospacedDigit()
                            }
                        }
                        Text("Automatically recorded every month until the chosen end month and year.")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showingAddInstalment = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("Add Instalment")
                                .font(Theme.font(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                if activeList.isEmpty {
                    Text("No active instalments for \(month.displayTitle).")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(activeList.enumerated()), id: \.element.id) { index, item in
                            let isHovered = hoveredInstalmentId == item.id
                            let number = item.instalmentNumber(in: month) ?? 1

                            HStack(spacing: 14) {
                                Text("Day \(item.dueDay)")
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.color(for: .amber))
                                    .frame(width: 52, alignment: .leading)
                                    .monospacedDigit()

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(Theme.font(size: 13.5, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text("\(item.category)  |  Instalment \(number) of \(item.totalMonths) (ends \(item.endMonth.shortMonthTitle) \(String(item.endMonth.year)))")
                                        .font(Theme.font(size: 11))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }

                                Spacer()

                                HStack(spacing: 5) {
                                    Image(systemName: store.financeSettings.paymentModeIcon(for: item.paymentMethodId))
                                        .font(.system(size: 10))
                                    Text(store.financeSettings.paymentModeName(for: item.paymentMethodId))
                                        .font(Theme.font(size: 11))
                                }
                                .foregroundStyle(Theme.secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Theme.subtleFill))

                                Text(FinanceFormatter.format(item.amount, currency: currency, numberSystem: numberSystem))
                                    .font(Theme.font(size: 13.5, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .monospacedDigit()
                                    .frame(width: 100, alignment: .trailing)

                                HStack(spacing: 8) {
                                    Button {
                                        editingInstalment = item
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit instalment")

                                    Button {
                                        store.deleteInstalment(item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete instalment")
                                }
                                .opacity(isHovered ? 1 : 0)
                                .frame(width: 38, alignment: .trailing)
                            }
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                hoveredInstalmentId = inside ? item.id : (hoveredInstalmentId == item.id ? nil : hoveredInstalmentId)
                            }

                            if index < activeList.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private func shortDayLabel(_ dateKey: DateKey) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return formatter.string(from: dateKey.toDate())
    }
}

private struct FinanceCurrencySetupView: View {
    @Bindable var store: PlannerStore

    @State private var selectedCurrency: FinanceCurrency = .inr
    @State private var selectedNumberSystem: FinanceNumberSystem = .indian

    var body: some View {
        ZStack {
            Theme.canvas

            PlannerCard(padding: 34) {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Choose Your Currency")
                            .font(Theme.font(size: 24, weight: .bold))
                            .tracking(-0.5)
                            .foregroundStyle(Theme.ink)
                        Text("Pick the currency you want to use in Finances. You can change this anytime in Settings.")
                            .font(Theme.font(size: 13))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(FinanceCurrency.allCases) { option in
                                let isSelected = option == selectedCurrency
                                Button {
                                    selectedCurrency = option
                                    selectedNumberSystem = (option == .inr) ? .indian : .international
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(option.symbol.trimmingCharacters(in: .whitespaces))
                                            .font(Theme.font(size: 14, weight: .bold))
                                            .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryInk)
                                            .frame(width: 40, height: 30)
                                            .background(
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .fill(isSelected ? Theme.accentSoft : Theme.subtleFill)
                                            )

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(option.name)
                                                .font(Theme.font(size: 13.5, weight: isSelected ? .medium : .regular))
                                                .foregroundStyle(isSelected ? Theme.ink : Theme.secondaryInk)
                                            Text(option.code)
                                                .font(Theme.font(size: 11))
                                                .foregroundStyle(Theme.tertiaryInk)
                                        }

                                        Spacer()

                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundStyle(Theme.accent)
                                        }
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(isSelected ? Theme.accentSoft.opacity(0.6) : Color.clear)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(height: 250)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.canvas))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

                    HStack(alignment: .center, spacing: 12) {
                        Text("Number Format")
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)

                        Spacer()

                        HStack(spacing: 2) {
                            ForEach(FinanceNumberSystem.allCases) { sys in
                                let selected = selectedNumberSystem == sys
                                Button {
                                    selectedNumberSystem = sys
                                } label: {
                                    Text(sys.label)
                                        .font(Theme.font(size: 11.5, weight: selected ? .medium : .regular))
                                        .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                        .padding(.horizontal, 12)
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

                    HStack {
                        Text("Preview: \(FinanceFormatter.format(1250000, currency: selectedCurrency, numberSystem: selectedNumberSystem))")
                            .font(Theme.font(size: 12))
                            .foregroundStyle(Theme.tertiaryInk)
                            .monospacedDigit()

                        Spacer()

                        Button {
                            store.completeFinanceCurrencySetup(selectedCurrency, numberSystem: selectedNumberSystem)
                        } label: {
                            Text("Continue")
                                .font(Theme.font(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: 500)
            .padding(36)
        }
    }
}
