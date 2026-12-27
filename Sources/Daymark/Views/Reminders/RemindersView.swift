import SwiftUI
import UserNotifications

private enum ReminderFilterOption: String, CaseIterable, Identifiable {
    case all
    case active
    case paused

    var id: String { rawValue }

    var label: String {
        rawValue.capitalized
    }
}

struct RemindersView: View {
    @Bindable var store: PlannerStore

    @State private var filterOption: ReminderFilterOption = .all
    @State private var showingAddReminder = false
    @State private var editingReminder: CustomReminder? = nil
    @State private var hoveredReminderId: UUID? = nil

    private var notifications: NotificationManager { NotificationManager.shared }

    private var activeCount: Int {
        store.reminders.filter(\.isEnabled).count
    }

    private var pausedCount: Int {
        store.reminders.filter { !$0.isEnabled }.count
    }

    private var filteredReminders: [CustomReminder] {
        let base: [CustomReminder]
        switch filterOption {
        case .all:
            base = store.reminders
        case .active:
            base = store.reminders.filter(\.isEnabled)
        case .paused:
            base = store.reminders.filter { !$0.isEnabled }
        }
        return base.sorted { ($0.hour, $0.minute, $0.title) < ($1.hour, $1.minute, $1.title) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header
                notificationStatusCard
                summaryRow
                remindersListCard
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1020, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .onAppear {
            notifications.refreshAuthorizationStatus()
        }
        .sheet(isPresented: $showingAddReminder) {
            ReminderEditorSheet(reminder: nil) { created in
                store.addReminder(created)
            }
        }
        .sheet(item: $editingReminder) { reminder in
            ReminderEditorSheet(reminder: reminder) { updated in
                store.updateReminder(updated)
            } onDelete: {
                store.deleteReminder(reminder.id)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Reminders")
                    .font(Theme.font(size: 30, weight: .bold))
                    .tracking(-0.6)
                    .foregroundStyle(Theme.ink)
                Text("Schedule recurring notifications for habits, check-ins, bills, and daily actions.")
                    .font(Theme.font(size: 13))
                    .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            Button {
                showingAddReminder = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("New Reminder")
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

    private var notificationStatusCard: some View {
        PlannerCard(padding: 18) {
            HStack(spacing: 14) {
                statusIcon

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle)
                        .font(Theme.font(size: 13.5, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(notifications.statusNote ?? statusSubtitle)
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        notifications.sendTestNotification()
                        store.showToast("Test alert triggered")
                    } label: {
                        Text("Send Test")
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    if notifications.authorizationStatus == .denied {
                        Button {
                            notifications.openSystemNotificationSettings()
                        } label: {
                            Text("System Settings")
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                    } else if notifications.authorizationStatus == .notDetermined {
                        Button {
                            notifications.requestPermission { granted in
                                if granted {
                                    notifications.syncAll(reminders: store.reminders)
                                    store.showToast("Notifications enabled")
                                }
                            }
                        } label: {
                            Text("Enable System Alerts")
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.accent))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 20) {
            summaryCard(label: "Active", value: "\(activeCount)", tint: Theme.accent, icon: "bell.badge")
            summaryCard(label: "Paused", value: "\(pausedCount)", tint: Theme.secondaryInk, icon: "bell.slash")
            summaryCard(label: "Total", value: "\(store.reminders.count)", tint: Theme.ink, icon: "list.bullet")
        }
    }

    private func summaryCard(label: String, value: String, tint: Color, icon: String) -> some View {
        PlannerCard(padding: 18) {
            VStack(alignment: .leading, spacing: 6) {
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
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }
        }
    }

    private var remindersListCard: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Recurring Reminders")
                        .font(Theme.font(size: 17, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)

                    Text("\(filteredReminders.count)")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()

                    Spacer()

                    HStack(spacing: 2) {
                        ForEach(ReminderFilterOption.allCases) { option in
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
                }

                if filteredReminders.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "bell")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(Theme.tertiaryInk)
                        Text(store.reminders.isEmpty ? "No recurring reminders yet" : "No \(filterOption.label.lowercased()) reminders")
                            .font(Theme.font(size: 14, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        if store.reminders.isEmpty {
                            Text("Set a gentle nudge for reviewing priorities, evening journaling, bills, or walks.")
                                .font(Theme.font(size: 12.5))
                                .foregroundStyle(Theme.secondaryInk)
                                .multilineTextAlignment(.center)
                            Button("Create your first reminder") {
                                showingAddReminder = true
                            }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12.5, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 4)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredReminders.enumerated()), id: \.element.id) { index, reminder in
                            reminderRow(reminder)
                            if index < filteredReminders.count - 1 {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }
            }
        }
    }

    private func reminderRow(_ reminder: CustomReminder) -> some View {
        let isHovered = hoveredReminderId == reminder.id

        return HStack(spacing: 14) {
            Toggle(
                "",
                isOn: Binding(
                    get: { reminder.isEnabled },
                    set: { _ in store.toggleReminderEnabled(reminder.id) }
                )
            )
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(Theme.accent)

            VStack(alignment: .leading, spacing: 3) {
                Text(reminder.title)
                    .font(Theme.font(size: 14, weight: .medium))
                    .foregroundStyle(reminder.isEnabled ? Theme.ink : Theme.tertiaryInk)

                if !reminder.notes.isEmpty {
                    Text(reminder.notes)
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.secondaryInk)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Image(systemName: "clock")
                    .font(.system(size: 10))
                Text(reminder.scheduleDescription)
                    .font(Theme.font(size: 11.5, weight: .medium))
            }
            .foregroundStyle(reminder.isEnabled ? Theme.accent : Theme.tertiaryInk)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(reminder.isEnabled ? Theme.accentSoft : Theme.subtleFill))

            HStack(spacing: 8) {
                Button {
                    editingReminder = reminder
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Edit reminder")

                Button {
                    store.deleteReminder(reminder.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .help("Delete reminder")
            }
            .opacity(isHovered ? 1 : 0)
            .animation(.easeOut(duration: 0.14), value: isHovered)
            .frame(width: 40, alignment: .trailing)
        }
        .padding(.vertical, 15)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredReminderId = inside ? reminder.id : (hoveredReminderId == reminder.id ? nil : hoveredReminderId)
        }
    }

    private var statusIcon: some View {
        let (symbol, color): (String, Color) = {
            switch notifications.authorizationStatus {
            case .authorized, .provisional:
                return ("bell.badge.fill", Theme.accent)
            case .denied:
                return ("bell.slash.fill", Theme.color(for: .rose))
            default:
                return ("bell.fill", Theme.secondaryInk)
            }
        }()

        return Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(color)
            .frame(width: 34, height: 34)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color.opacity(0.14)))
    }

    private var statusTitle: String {
        switch notifications.authorizationStatus {
        case .authorized, .provisional:
            return "System Notifications Enabled"
        case .denied:
            return "In-App Alerts Active (System Off)"
        default:
            return "In-App Alerts Active"
        }
    }

    private var statusSubtitle: String {
        switch notifications.authorizationStatus {
        case .authorized, .provisional:
            return "Scheduled reminders arrive as banners with sound, even while Daymark is open or in the menu bar."
        case .denied:
            return "Reminders appear as floating banners while Daymark is running. Enable Daymark in System Settings to also receive alerts when closed."
        default:
            return "Reminders appear as floating banners while Daymark is running. Click Enable System Alerts to receive system notifications."
        }
    }
}

private struct ReminderEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let existingId: UUID?
    private let existingCreatedAt: Date

    @State private var title: String
    @State private var notes: String
    @State private var time: Date
    @State private var repeatRule: ReminderRepeat
    @State private var weekday: WeekdayOption
    @State private var dayOfMonth: Int
    @State private var isEnabled: Bool

    let onSave: (CustomReminder) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        reminder: CustomReminder?,
        onSave: @escaping (CustomReminder) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (reminder == nil)
        self.existingId = reminder?.id
        self.existingCreatedAt = reminder?.createdAt ?? Date()
        self._title = State(initialValue: reminder?.title ?? "")
        self._notes = State(initialValue: reminder?.notes ?? "")
        var comps = DateComponents()
        comps.hour = reminder?.hour ?? 9
        comps.minute = reminder?.minute ?? 0
        self._time = State(initialValue: Calendar.current.date(from: comps) ?? Date())
        self._repeatRule = State(initialValue: reminder?.repeatRule ?? .daily)
        self._weekday = State(initialValue: WeekdayOption(rawValue: reminder?.weekday ?? 1) ?? .sunday)
        self._dayOfMonth = State(initialValue: reminder?.dayOfMonth ?? 1)
        self._isEnabled = State(initialValue: reminder?.isEnabled ?? true)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "New Recurring Reminder" : "Edit Reminder")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Action")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Review today's priorities, Take a walk", text: $title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Message (optional)")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Short note shown in the notification", text: $notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Time")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Repeat")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Menu {
                        ForEach(ReminderRepeat.allCases) { rule in
                            Button {
                                repeatRule = rule
                            } label: {
                                if repeatRule == rule {
                                    Label(rule.label, systemImage: "checkmark")
                                } else {
                                    Text(rule.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(repeatRule.label)
                                .font(Theme.font(size: 13, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                    }
                    .menuStyle(.borderlessButton)
                }
            }

            if repeatRule == .weekly {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Day of Week")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Picker("Day", selection: $weekday) {
                        ForEach(WeekdayOption.allCases) { day in
                            Text(String(day.title.prefix(3))).tag(day)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            } else if repeatRule == .monthly {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Day of Month")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Stepper(value: $dayOfMonth, in: 1...31) {
                        Text("Day \(dayOfMonth)")
                            .font(Theme.font(size: 13, weight: .medium))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }
            }

            Toggle("Enabled", isOn: $isEnabled)
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.ink)
                .tint(Theme.accent)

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

                Button(isNew ? "Create Reminder" : "Save") {
                    let comps = Calendar.current.dateComponents([.hour, .minute], from: time)
                    let reminder = CustomReminder(
                        id: existingId ?? UUID(),
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                        hour: comps.hour ?? 9,
                        minute: comps.minute ?? 0,
                        repeatRule: repeatRule,
                        weekday: weekday.rawValue,
                        dayOfMonth: dayOfMonth,
                        isEnabled: isEnabled,
                        createdAt: existingCreatedAt
                    )
                    onSave(reminder)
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
