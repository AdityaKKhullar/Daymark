import SwiftUI

struct TransactionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingSubscriptionId: UUID?
    private let existingSipId: UUID?
    private let existingInstalmentId: UUID?
    private let existingCreatedAt: Date
    private let currency: FinanceCurrency
    private let expenseCategories: [String]
    private let paymentModes: [PaymentModeItem]

    @State private var title: String
    @State private var amountText: String
    @State private var category: String
    @State private var paymentMethodId: String
    @State private var date: Date

    let onSave: (FinanceEntry) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        entry: FinanceEntry? = nil,
        settings: FinanceSettings,
        onSave: @escaping (FinanceEntry) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (entry == nil)
        self.existingId = entry?.id
        self.existingSubscriptionId = entry?.subscriptionId
        self.existingSipId = entry?.sipId
        self.existingInstalmentId = entry?.instalmentId
        self.existingCreatedAt = entry?.createdAt ?? Date()
        self.currency = settings.currency
        self.expenseCategories = settings.expenseCategories
        self.paymentModes = settings.paymentModes

        let defaultCategory = settings.expenseCategories.first ?? "Other"
        let defaultModeId = settings.paymentModes.first(where: { $0.id == "bank" })?.id
            ?? settings.paymentModes.first?.id
            ?? "cash"

        self._title = State(initialValue: entry?.title ?? "")
        self._amountText = State(initialValue: entry.map { Self.formatEditableAmount($0.amount) } ?? "")
        self._category = State(initialValue: entry?.category ?? defaultCategory)
        self._paymentMethodId = State(initialValue: entry?.paymentMethodId ?? defaultModeId)
        self._date = State(initialValue: entry?.date.toDate() ?? Date())
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var parsedAmount: Double? {
        guard let value = FinanceFormatter.parseSignedAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Transaction" : "Edit Transaction")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Coffee, Groceries, Rent", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Amount (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                            .font(Theme.font(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("0", text: $amountText)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13.5))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Date")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Category")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    TextField("Category", text: $category)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                    Menu {
                        ForEach(expenseCategories, id: \.self) { option in
                            Button(option) { category = option }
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
                Text("Payment Method")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                PaymentModeSelector(modes: paymentModes, selectedId: $paymentMethodId)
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

                Button(isNew ? "Add Transaction" : "Save") {
                    guard let amount = parsedAmount else { return }
                    let cleanedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
                    let entry = FinanceEntry(
                        id: existingId ?? UUID(),
                        kind: .expense,
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        amount: amount,
                        category: cleanedCategory.isEmpty ? "Other" : cleanedCategory,
                        paymentMethodId: paymentMethodId,
                        date: DateKey(date: date),
                        subscriptionId: existingSubscriptionId,
                        sipId: existingSipId,
                        instalmentId: existingInstalmentId,
                        createdAt: existingCreatedAt
                    )
                    onSave(entry)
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
        .frame(width: 430)
        .background(Theme.surface)
    }

    static func formatEditableAmount(_ value: Double) -> String {
        if abs(value.truncatingRemainder(dividingBy: 1)) < 0.005 {
            return String(Int(value.rounded()))
        }
        return String(format: "%.2f", value)
    }
}

struct IncomeEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCreatedAt: Date
    private let currency: FinanceCurrency
    private let incomeCategories: [String]
    private let incomeModes: [PaymentModeItem]

    @State private var title: String
    @State private var amountText: String
    @State private var category: String
    @State private var destinationId: String
    @State private var date: Date

    let onSave: (FinanceEntry) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        entry: FinanceEntry? = nil,
        settings: FinanceSettings,
        onSave: @escaping (FinanceEntry) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (entry == nil)
        self.existingId = entry?.id
        self.existingCreatedAt = entry?.createdAt ?? Date()
        self.currency = settings.currency
        self.incomeCategories = settings.incomeCategories
        self.incomeModes = settings.incomeModes

        let defaultCategory = settings.incomeCategories.first ?? "Other"
        let defaultDestId = settings.incomeModes.first(where: { $0.id == "bank" })?.id
            ?? settings.incomeModes.first?.id
            ?? "cash"

        self._title = State(initialValue: entry?.title ?? "")
        self._amountText = State(initialValue: entry.map { TransactionEditorSheet.formatEditableAmount($0.amount) } ?? "")
        self._category = State(initialValue: entry?.category ?? defaultCategory)
        self._destinationId = State(initialValue: entry?.paymentMethodId ?? defaultDestId)
        self._date = State(initialValue: entry?.date.toDate() ?? Date())
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var parsedAmount: Double? {
        guard let value = FinanceFormatter.parseSignedAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add Income" : "Edit Income")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Source")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Monthly Salary, Freelance Project", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Amount (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                            .font(Theme.font(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("0", text: $amountText)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13.5))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Date Received")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Category")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    TextField("Category", text: $category)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                    Menu {
                        ForEach(incomeCategories, id: \.self) { option in
                            Button(option) { category = option }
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
                Text("Credited To")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                PaymentModeSelector(modes: incomeModes, selectedId: $destinationId)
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

                Button(isNew ? "Add Income" : "Save") {
                    guard let amount = parsedAmount else { return }
                    let cleanedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
                    let entry = FinanceEntry(
                        id: existingId ?? UUID(),
                        kind: .income,
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        amount: amount,
                        category: cleanedCategory.isEmpty ? "Other" : cleanedCategory,
                        paymentMethodId: destinationId,
                        date: DateKey(date: date),
                        createdAt: existingCreatedAt
                    )
                    onSave(entry)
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
        .frame(width: 430)
        .background(Theme.surface)
    }
}

struct SubscriptionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let startMonth: MonthKey
    private let existingCreatedAt: Date
    private let currency: FinanceCurrency
    private let paymentModes: [PaymentModeItem]

    @State private var name: String
    @State private var amountText: String
    @State private var category: String
    @State private var paymentMethodId: String
    @State private var dueDay: Int

    let onSave: (SubscriptionItem) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        subscription: SubscriptionItem? = nil,
        defaultStartMonth: MonthKey,
        settings: FinanceSettings,
        onSave: @escaping (SubscriptionItem) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (subscription == nil)
        self.existingId = subscription?.id
        self.startMonth = subscription?.startMonth ?? defaultStartMonth
        self.existingCreatedAt = subscription?.createdAt ?? Date()
        self.currency = settings.currency
        self.paymentModes = settings.paymentModes

        let defaultModeId = settings.paymentModes.first(where: { $0.id == "creditCard" })?.id
            ?? settings.paymentModes.first?.id
            ?? "cash"

        self._name = State(initialValue: subscription?.name ?? "")
        self._amountText = State(initialValue: subscription.map { TransactionEditorSheet.formatEditableAmount($0.amount) } ?? "")
        self._category = State(initialValue: subscription?.category ?? "Subscriptions")
        self._paymentMethodId = State(initialValue: subscription?.paymentMethodId ?? defaultModeId)
        self._dueDay = State(initialValue: subscription?.dueDay ?? Calendar.current.component(.day, from: Date()))
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var parsedAmount: Double? {
        guard let value = FinanceFormatter.parseSignedAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(isNew ? "Add Subscription" : "Edit Subscription")
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("Automatically added every month from \(startMonth.displayTitle) onward.")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. iCloud+, Netflix, Gym", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Amount (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                            .font(Theme.font(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("0", text: $amountText)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13.5))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Due Day of Month")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Stepper(value: $dueDay, in: 1...31) {
                        Text("Day \(dueDay)")
                            .font(Theme.font(size: 13, weight: .medium))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Payment Method")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                PaymentModeSelector(modes: paymentModes, selectedId: $paymentMethodId)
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

                Button(isNew ? "Add Subscription" : "Save") {
                    guard let amount = parsedAmount else { return }
                    let sub = SubscriptionItem(
                        id: existingId ?? UUID(),
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        amount: amount,
                        paymentMethodId: paymentMethodId,
                        category: category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Subscriptions" : category,
                        dueDay: dueDay,
                        startMonth: startMonth,
                        createdAt: existingCreatedAt
                    )
                    onSave(sub)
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
        .frame(width: 430)
        .background(Theme.surface)
    }
}

struct SIPEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let startMonth: MonthKey
    private let viewingMonth: MonthKey
    private let existingEndMonth: MonthKey?
    private let existingCreatedAt: Date
    private let currency: FinanceCurrency
    private let paymentModes: [PaymentModeItem]

    @State private var name: String
    @State private var amountText: String
    @State private var paymentMethodId: String
    @State private var dueDay: Int

    let onSave: (SIPItem) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        sip: SIPItem? = nil,
        viewingMonth: MonthKey,
        settings: FinanceSettings,
        onSave: @escaping (SIPItem) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (sip == nil)
        self.existingId = sip?.id
        self.startMonth = sip?.startMonth ?? viewingMonth
        self.viewingMonth = viewingMonth
        self.existingEndMonth = sip?.endMonth
        self.existingCreatedAt = sip?.createdAt ?? Date()
        self.currency = settings.currency
        self.paymentModes = settings.paymentModes

        let defaultModeId = settings.paymentModes.first(where: { $0.id == "bank" })?.id
            ?? settings.paymentModes.first?.id
            ?? "bank"

        self._name = State(initialValue: sip?.name ?? "")
        self._amountText = State(initialValue: sip.map { TransactionEditorSheet.formatEditableAmount($0.amount) } ?? "")
        self._paymentMethodId = State(initialValue: sip?.paymentMethodId ?? defaultModeId)
        self._dueDay = State(initialValue: sip?.dueDay ?? Calendar.current.component(.day, from: Date()))
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var parsedAmount: Double? {
        guard let value = FinanceFormatter.parseSignedAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    private var isEditingFromLaterMonth: Bool {
        !isNew && viewingMonth > startMonth
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(isNew ? "Add Systematic Investment" : "Edit Systematic Investment")
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(
                    isEditingFromLaterMonth
                        ? "Saving here updates \(viewingMonth.displayTitle) and stops future monthly recurrence."
                        : "Automatically added every month as \"Investments\" until modified or deleted from another month."
                )
                .font(Theme.font(size: 12))
                .foregroundStyle(Theme.secondaryInk)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Investment Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Nifty 50 Index Fund, PPF, Gold ETF", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Amount (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                            .font(Theme.font(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("0", text: $amountText)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13.5))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Investment Day")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Stepper(value: $dueDay, in: 1...31) {
                        Text("Day \(dueDay)")
                            .font(Theme.font(size: 13, weight: .medium))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Payment Method")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                PaymentModeSelector(modes: paymentModes, selectedId: $paymentMethodId)
            }

            HStack(spacing: 6) {
                Image(systemName: "tag")
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.accent)
                Text("Category is automatically set to Investments.")
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Divider().opacity(0.45)

            HStack {
                if let onDelete {
                    Button(isEditingFromLaterMonth ? "Stop & Remove" : "Delete", role: .destructive) {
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

                Button(isNew ? "Add SIP" : (isEditingFromLaterMonth ? "Save & Stop Future" : "Save")) {
                    guard let amount = parsedAmount else { return }
                    let sip = SIPItem(
                        id: existingId ?? UUID(),
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        amount: amount,
                        paymentMethodId: paymentMethodId,
                        dueDay: dueDay,
                        startMonth: startMonth,
                        endMonth: existingEndMonth,
                        createdAt: existingCreatedAt
                    )
                    onSave(sip)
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

struct InstalmentEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCreatedAt: Date
    private let currency: FinanceCurrency
    private let numberSystem: FinanceNumberSystem
    private let expenseCategories: [String]
    private let paymentModes: [PaymentModeItem]

    @State private var name: String
    @State private var amountText: String
    @State private var category: String
    @State private var paymentMethodId: String
    @State private var dueDay: Int
    @State private var startMonthIndex: Int
    @State private var startYear: Int
    @State private var endMonthIndex: Int
    @State private var endYear: Int

    let onSave: (InstalmentItem) -> Void
    var onDelete: (() -> Void)? = nil

    private static let monthNames = Calendar.current.monthSymbols

    init(
        instalment: InstalmentItem? = nil,
        viewingMonth: MonthKey,
        settings: FinanceSettings,
        onSave: @escaping (InstalmentItem) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (instalment == nil)
        self.existingId = instalment?.id
        self.existingCreatedAt = instalment?.createdAt ?? Date()
        self.currency = settings.currency
        self.numberSystem = settings.numberSystem
        self.expenseCategories = settings.expenseCategories
        self.paymentModes = settings.paymentModes

        let defaultCategory = settings.expenseCategories.first(where: { $0 == "Shopping" })
            ?? settings.expenseCategories.first
            ?? "Other"
        let defaultModeId = settings.paymentModes.first(where: { $0.id == "creditCard" })?.id
            ?? settings.paymentModes.first?.id
            ?? "cash"

        let initialStart = instalment?.startMonth ?? viewingMonth
        let initialEnd = instalment?.endMonth ?? initialStart.adding(months: 5)

        self._name = State(initialValue: instalment?.name ?? "")
        self._amountText = State(initialValue: instalment.map { TransactionEditorSheet.formatEditableAmount($0.amount) } ?? "")
        self._category = State(initialValue: instalment?.category ?? defaultCategory)
        self._paymentMethodId = State(initialValue: instalment?.paymentMethodId ?? defaultModeId)
        self._dueDay = State(initialValue: instalment?.dueDay ?? Calendar.current.component(.day, from: Date()))
        self._startMonthIndex = State(initialValue: initialStart.month)
        self._startYear = State(initialValue: initialStart.year)
        self._endMonthIndex = State(initialValue: initialEnd.month)
        self._endYear = State(initialValue: initialEnd.year)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var startMonthKey: MonthKey {
        MonthKey(year: startYear, month: startMonthIndex)
    }

    private var endMonthKey: MonthKey {
        max(MonthKey(year: endYear, month: endMonthIndex), startMonthKey)
    }

    private var parsedAmount: Double? {
        guard let value = FinanceFormatter.parseSignedAmount(amountText), value > 0 else { return nil }
        return value
    }

    private var totalPayments: Int {
        let startIdx = startMonthKey.year * 12 + (startMonthKey.month - 1)
        let endIdx = endMonthKey.year * 12 + (endMonthKey.month - 1)
        return max(1, endIdx - startIdx + 1)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil
    }

    private func clampEndToStartIfNeeded() {
        if MonthKey(year: endYear, month: endMonthIndex) < startMonthKey {
            endYear = startYear
            endMonthIndex = startMonthIndex
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(isNew ? "Add Instalment" : "Edit Instalment")
                    .font(Theme.font(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("Automatically added each month through the final month you choose.")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Laptop EMI, Furniture, Appliance", text: $name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Monthly Amount (\(currency.symbol.trimmingCharacters(in: .whitespaces)))")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    HStack(spacing: 6) {
                        Text(currency.symbol.trimmingCharacters(in: .whitespaces))
                            .font(Theme.font(size: 13.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        TextField("0", text: $amountText)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 13.5))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Payment Day")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Stepper(value: $dueDay, in: 1...31) {
                        Text("Day \(dueDay)")
                            .font(Theme.font(size: 13, weight: .medium))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
            }

            HStack(spacing: 12) {
                monthYearPicker(label: "Starts", month: $startMonthIndex, year: $startYear)
                    .onChange(of: startMonthIndex) { _, _ in clampEndToStartIfNeeded() }
                    .onChange(of: startYear) { _, _ in clampEndToStartIfNeeded() }

                monthYearPicker(label: "Finishes (Inclusive)", month: $endMonthIndex, year: $endYear)
                    .onChange(of: endMonthIndex) { _, _ in clampEndToStartIfNeeded() }
                    .onChange(of: endYear) { _, _ in clampEndToStartIfNeeded() }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Category")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    TextField("Category", text: $category)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))

                    Menu {
                        ForEach(expenseCategories, id: \.self) { option in
                            Button(option) { category = option }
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
                Text("Payment Method")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                PaymentModeSelector(modes: paymentModes, selectedId: $paymentMethodId)
            }

            if let amount = parsedAmount {
                let total = amount * Double(totalPayments)
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.color(for: .amber))
                    Text("\(totalPayments) monthly \(totalPayments == 1 ? "payment" : "payments")  |  \(FinanceFormatter.format(total, currency: currency, numberSystem: numberSystem)) total")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.secondaryInk)
                        .monospacedDigit()
                }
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

                Button(isNew ? "Add Instalment" : "Save") {
                    guard let amount = parsedAmount else { return }
                    let cleanedCategory = category.trimmingCharacters(in: .whitespacesAndNewlines)
                    let item = InstalmentItem(
                        id: existingId ?? UUID(),
                        name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                        amount: amount,
                        category: cleanedCategory.isEmpty ? "Other" : cleanedCategory,
                        paymentMethodId: paymentMethodId,
                        dueDay: dueDay,
                        startMonth: startMonthKey,
                        endMonth: endMonthKey,
                        createdAt: existingCreatedAt
                    )
                    onSave(item)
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
        .frame(width: 470)
        .background(Theme.surface)
    }

    private func monthYearPicker(label: String, month: Binding<Int>, year: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(Theme.font(size: 11.5, weight: .medium))
                .foregroundStyle(Theme.secondaryInk)

            HStack(spacing: 6) {
                Menu {
                    ForEach(1...12, id: \.self) { m in
                        Button {
                            month.wrappedValue = m
                        } label: {
                            if month.wrappedValue == m {
                                Label(Self.monthNames[m - 1], systemImage: "checkmark")
                            } else {
                                Text(Self.monthNames[m - 1])
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(String(Self.monthNames[max(0, min(11, month.wrappedValue - 1))].prefix(3)))
                            .font(Theme.font(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
                .menuStyle(.borderlessButton)

                Stepper(value: year, in: 2020...2060) {
                    Text(String(year.wrappedValue))
                        .font(Theme.font(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }
        }
    }
}

/// Adapts gracefully whether the user has 2, 3, or 5+ custom payment modes.
private struct PaymentModeSelector: View {
    let modes: [PaymentModeItem]
    @Binding var selectedId: String

    var body: some View {
        if modes.count <= 4 {
            Picker("Payment Method", selection: $selectedId) {
                ForEach(modes) { mode in
                    Text(mode.name).tag(mode.id)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        } else {
            Menu {
                ForEach(modes) { mode in
                    Button {
                        selectedId = mode.id
                    } label: {
                        if mode.id == selectedId {
                            Label(mode.name, systemImage: "checkmark")
                        } else {
                            Label(mode.name, systemImage: mode.systemImage)
                        }
                    }
                }
            } label: {
                let current = modes.first(where: { $0.id == selectedId })
                HStack(spacing: 8) {
                    if let current {
                        Image(systemName: current.systemImage)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.accent)
                        Text(current.name)
                            .font(Theme.font(size: 13))
                            .foregroundStyle(Theme.ink)
                    } else {
                        Text("Select mode")
                            .font(Theme.font(size: 13))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }
            .menuStyle(.borderlessButton)
        }
    }
}
