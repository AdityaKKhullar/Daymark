import SwiftUI

struct FinanceSettingsSection: View {
    @Bindable var store: PlannerStore

    @State private var showingAddMode = false
    @State private var editingMode: PaymentModeItem? = nil
    @State private var hoveredModeId: String? = nil

    private var currency: FinanceCurrency { store.financeSettings.currency }
    private var numberSystem: FinanceNumberSystem { store.financeSettings.numberSystem }

    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            // Currency & Number System
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Currency & Format")
                        .font(Theme.font(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                    Text("Choose the currency symbol, comma grouping, and compact notation used across Finances.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)
                }

                PlannerCard(padding: 20) {
                    VStack(spacing: 16) {
                        HStack(spacing: 14) {
                            Text("Display Currency")
                                .font(Theme.font(size: 14, weight: .medium))
                                .foregroundStyle(Theme.ink)

                            Spacer()

                            Menu {
                                ForEach(FinanceCurrency.allCases) { option in
                                    Button {
                                        store.setFinanceCurrency(option)
                                    } label: {
                                        if option == currency {
                                            Label(option.displayLabel, systemImage: "checkmark")
                                        } else {
                                            Text(option.displayLabel)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Text(currency.displayLabel)
                                        .font(Theme.font(size: 13, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Image(systemName: "chevron.up.chevron.down")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(Theme.secondaryInk)
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }

                        Divider().opacity(0.4)

                        HStack(alignment: .center, spacing: 14) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Number System")
                                    .font(Theme.font(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                Text(
                                    "\(FinanceFormatter.format(12_500_000, currency: currency, numberSystem: numberSystem))  (\(FinanceFormatter.compact(12_500_000, currency: currency, numberSystem: numberSystem)))"
                                )
                                .font(Theme.font(size: 11.5))
                                .foregroundStyle(Theme.secondaryInk)
                                .monospacedDigit()
                            }

                            Spacer()

                            HStack(spacing: 4) {
                                ForEach(FinanceNumberSystem.allCases) { system in
                                    let selected = numberSystem == system
                                    Button {
                                        store.setFinanceNumberSystem(system)
                                    } label: {
                                        Text(system.label)
                                            .font(Theme.font(size: 12, weight: selected ? .medium : .regular))
                                            .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 6)
                                            .background(
                                                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                                    .fill(selected ? Theme.surface : Color.clear)
                                                    .shadow(color: selected ? .black.opacity(0.06) : .clear, radius: 2, y: 1)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                                    .strokeBorder(selected ? Theme.hairline : Color.clear, lineWidth: 0.75)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(3)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                        }
                    }
                }
            }

            // Monthly Balance Carry-Forward toggle
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Monthly Rollover")
                        .font(Theme.font(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                    Text("Control whether each month starts with the previous month's closing balance.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)
                }

                PlannerCard(padding: 20) {
                    Toggle(
                        isOn: Binding(
                            get: { store.financeSettings.carryForwardMonthlyBalance },
                            set: { store.setCarryForwardMonthlyBalance($0) }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Carry forward balance to next month")
                                .font(Theme.font(size: 13.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text("Carries over both positive surpluses and negative deficits automatically alongside your initial account balances.")
                                .font(Theme.font(size: 11.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                    }
                    .toggleStyle(.switch)
                    .tint(Theme.accent)
                }
            }

            // Payment Modes & Initial Balances
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Payment Modes & Initial Balances")
                            .font(Theme.font(size: 19, weight: .bold))
                            .tracking(-0.3)
                            .foregroundStyle(Theme.ink)
                        Text("Set starting balances in \(currency.symbol.trimmingCharacters(in: .whitespaces)) (use a minus sign like -15000 for debit or owed balances).")
                            .font(Theme.font(size: 12.5))
                            .foregroundStyle(Theme.secondaryInk)
                    }

                    Spacer()

                    Button {
                        showingAddMode = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("Add Mode")
                                .font(Theme.font(size: 12, weight: .medium))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                    }
                    .buttonStyle(.plain)
                }

                PlannerCard(padding: 22) {
                    VStack(spacing: 0) {
                        ForEach(Array(store.financeSettings.paymentModes.enumerated()), id: \.element.id) { index, mode in
                            let currentBal = store.currentBalance(for: mode)
                            let isHovered = hoveredModeId == mode.id

                            HStack(spacing: 14) {
                                Image(systemName: mode.systemImage)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 28, height: 28)
                                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.accentSoft))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.name)
                                        .font(Theme.font(size: 14, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(mode.allowsIncome ? "Expenses & income" : "Expenses only")
                                        .font(Theme.font(size: 11))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(FinanceFormatter.format(mode.initialBalance, currency: currency, numberSystem: numberSystem))
                                        .font(Theme.font(size: 13.5, weight: .medium))
                                        .foregroundStyle(mode.initialBalance < 0 ? Theme.color(for: .rose) : Theme.ink)
                                        .monospacedDigit()
                                    Text("Initial balance")
                                        .font(Theme.font(size: 10))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }
                                .frame(width: 118, alignment: .trailing)

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(FinanceFormatter.format(currentBal, currency: currency, numberSystem: numberSystem))
                                        .font(Theme.font(size: 13.5, weight: .bold))
                                        .foregroundStyle(currentBal < 0 ? Theme.color(for: .rose) : Theme.accent)
                                        .monospacedDigit()
                                    Text("Current balance")
                                        .font(Theme.font(size: 10))
                                        .foregroundStyle(Theme.tertiaryInk)
                                }
                                .frame(width: 118, alignment: .trailing)

                                HStack(spacing: 8) {
                                    Button {
                                        editingMode = mode
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 11))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Edit payment mode & balance")

                                    if store.financeSettings.paymentModes.count > 1 {
                                        Button {
                                            store.deletePaymentMode(mode.id)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.system(size: 11))
                                                .foregroundStyle(Theme.secondaryInk)
                                        }
                                        .buttonStyle(.plain)
                                        .help("Delete payment mode")
                                    }
                                }
                                .opacity(isHovered ? 1 : 0)
                                .frame(width: 40, alignment: .trailing)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                            .onHover { inside in
                                hoveredModeId = inside ? mode.id : (hoveredModeId == mode.id ? nil : hoveredModeId)
                            }

                            if index < store.financeSettings.paymentModes.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }

            // Default Categories (Spending & Income side-by-side)
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Default Categories")
                        .font(Theme.font(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)
                    Text("Hover any category to rename, reorder, or remove it from the quick-pick menus.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.secondaryInk)
                }

                HStack(alignment: .top, spacing: 16) {
                    CategoryListCard(
                        title: "Spending Categories",
                        icon: "arrow.up.right",
                        tint: Theme.color(for: .rose),
                        placeholder: "Add spending category…",
                        categories: store.financeSettings.expenseCategories,
                        onAdd: { store.addExpenseCategory($0) },
                        onRename: { store.renameExpenseCategory(at: $0, to: $1) },
                        onMove: { store.moveExpenseCategory(from: $0, to: $1) },
                        onDelete: { store.deleteExpenseCategory(at: $0) }
                    )

                    CategoryListCard(
                        title: "Income Categories",
                        icon: "arrow.down.left",
                        tint: Theme.accent,
                        placeholder: "Add income category…",
                        categories: store.financeSettings.incomeCategories,
                        onAdd: { store.addIncomeCategory($0) },
                        onRename: { store.renameIncomeCategory(at: $0, to: $1) },
                        onMove: { store.moveIncomeCategory(from: $0, to: $1) },
                        onDelete: { store.deleteIncomeCategory(at: $0) }
                    )
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $showingAddMode) {
            PaymentModeEditorSheet(mode: nil, currency: currency) { created in
                store.addPaymentMode(created)
            }
        }
        .sheet(item: $editingMode) { mode in
            PaymentModeEditorSheet(mode: mode, currency: currency) { updated in
                store.updatePaymentMode(updated)
            } onDelete: {
                store.deletePaymentMode(mode.id)
            } canDelete: {
                store.financeSettings.paymentModes.count > 1
            }
        }
    }
}

private struct CategoryListCard: View {
    let title: String
    let icon: String
    let tint: Color
    let placeholder: String
    let categories: [String]
    let onAdd: (String) -> Void
    let onRename: (Int, String) -> Void
    let onMove: (Int, Int) -> Void
    let onDelete: (Int) -> Void

    @State private var newName = ""
    @State private var editingIndex: Int? = nil
    @State private var editingDraft = ""
    @State private var hoveredIndex: Int? = nil

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(title)
                        .font(Theme.font(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(categories.count)")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()
                }

                VStack(spacing: 0) {
                    ForEach(Array(categories.enumerated()), id: \.offset) { index, name in
                        let isEditing = editingIndex == index
                        let showActions = isEditing || hoveredIndex == index

                        HStack(spacing: 10) {
                            Circle()
                                .fill(tint.opacity(0.75))
                                .frame(width: 5, height: 5)

                            if isEditing {
                                TextField("Category name", text: $editingDraft)
                                    .textFieldStyle(.plain)
                                    .font(Theme.font(size: 13))
                                    .onSubmit {
                                        onRename(index, editingDraft)
                                        editingIndex = nil
                                    }
                            } else {
                                Text(name)
                                    .font(Theme.font(size: 13))
                                    .foregroundStyle(Theme.ink)
                                    .onTapGesture(count: 2) {
                                        editingIndex = index
                                        editingDraft = name
                                    }
                            }

                            Spacer(minLength: 6)

                            HStack(spacing: 6) {
                                if isEditing {
                                    Button("Save") {
                                        onRename(index, editingDraft)
                                        editingIndex = nil
                                    }
                                    .buttonStyle(.plain)
                                    .font(Theme.font(size: 11, weight: .medium))
                                    .foregroundStyle(Theme.accent)

                                    Button("Cancel") { editingIndex = nil }
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 11))
                                        .foregroundStyle(Theme.tertiaryInk)
                                } else {
                                    Button {
                                        editingIndex = index
                                        editingDraft = name
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 10))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        onMove(index, index - 1)
                                    } label: {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(index == 0 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == 0)

                                    Button {
                                        onMove(index, index + 1)
                                    } label: {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(index == categories.count - 1 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == categories.count - 1)

                                    if categories.count > 1 {
                                        Button {
                                            onDelete(index)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.system(size: 10))
                                                .foregroundStyle(Theme.secondaryInk)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .opacity(showActions ? 1 : 0)
                            .animation(.easeOut(duration: 0.14), value: showActions)
                        }
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            hoveredIndex = inside ? index : (hoveredIndex == index ? nil : hoveredIndex)
                        }

                        if index < categories.count - 1 {
                            Divider().opacity(0.35)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 8) {
                    TextField(placeholder, text: $newName)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .onSubmit(submitNew)

                    Button("Add", action: submitNew)
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(newName.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.tertiaryInk : Theme.accent)
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func submitNew() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed)
        newName = ""
    }
}

private struct PaymentModeEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: String?
    private let currency: FinanceCurrency
    @State private var name: String
    @State private var systemImage: String
    @State private var allowsIncome: Bool
    @State private var initialBalanceText: String

    let onSave: (PaymentModeItem) -> Void
    var onDelete: (() -> Void)? = nil
    var canDelete: () -> Bool = { false }

    init(
        mode: PaymentModeItem?,
        currency: FinanceCurrency,
        onSave: @escaping (PaymentModeItem) -> Void,
        onDelete: (() -> Void)? = nil,
        canDelete: @escaping () -> Bool = { false }
    ) {
        self.isNew = (mode == nil)
        self.existingId = mode?.id
        self.currency = currency
        self._name = State(initialValue: mode?.name ?? "")
        self._systemImage = State(initialValue: mode?.systemImage ?? "banknote")
        self._allowsIncome = State(initialValue: mode?.allowsIncome ?? true)
        if let bal = mode?.initialBalance, abs(bal) > 0.005 {
            let formatted = abs(bal.truncatingRemainder(dividingBy: 1)) < 0.005
                ? String(Int(bal.rounded()))
                : String(format: "%.2f", bal)
            self._initialBalanceText = State(initialValue: formatted)
        } else {
            self._initialBalanceText = State(initialValue: "0")
        }
        self.onSave = onSave
        self.onDelete = onDelete
        self.canDelete = canDelete
    }

    private var parsedBalance: Double? {
        FinanceFormatter.parseSignedAmount(initialBalanceText)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedBalance != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Payment Mode" : "Edit Payment Mode")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. HDFC Bank, UPI, Wallet", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Initial Balance (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 6) {
                    Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                        .font(Theme.font(size: 13.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField("0 (or e.g. -15000 for debit)", text: $initialBalanceText)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13.5))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                Text("Enter 0, a positive balance, or a negative number (e.g. -5000) for a debit or card balance.")
                    .font(Theme.font(size: 10.5))
                    .foregroundStyle(Theme.tertiaryInk)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Icon")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    ForEach(PaymentModeItem.availableIcons, id: \.symbol) { icon in
                        let selected = systemImage == icon.symbol
                        Button {
                            systemImage = icon.symbol
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: icon.symbol)
                                    .font(.system(size: 13, weight: .medium))
                                Text(icon.label)
                                    .font(Theme.font(size: 9))
                            }
                            .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Theme.accentSoft : Theme.subtleFill))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(selected ? Theme.accent.opacity(0.45) : Color.clear, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle("Allow income to be credited to this mode", isOn: $allowsIncome)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.ink)

            Divider().opacity(0.45)

            HStack {
                if let onDelete, canDelete() {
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

                Button(isNew ? "Add Mode" : "Save") {
                    guard let balance = parsedBalance else { return }
                    let mode = PaymentModeItem(
                        id: existingId ?? UUID().uuidString.lowercased(),
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        systemImage: systemImage,
                        allowsIncome: allowsIncome,
                        initialBalance: balance
                    )
                    onSave(mode)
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
        .frame(width: 440)
        .background(Theme.surface)
    }
}
