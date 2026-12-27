import SwiftUI

struct RoutineTemplateCard: View {
    @Bindable var store: PlannerStore
    let period: RoutinePeriod

    @State private var newItemText = ""
    @State private var editingId: UUID? = nil
    @State private var editingTitle = ""
    @State private var hoveredId: UUID? = nil

    private var items: [RoutineTemplateItem] {
        store.config.routineItems.filter { $0.period == period }
    }

    private var tint: Color {
        period == .morning ? Theme.color(for: .amber) : Theme.color(for: .slate)
    }

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: period.systemImage)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tint)
                    Text(period.title)
                        .font(Theme.font(size: 16.5, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(items.count) \(items.count == 1 ? "step" : "steps")")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()
                }

                Text("Added automatically to every new daily page.")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, -6)

                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        let isEditing = editingId == item.id
                        let showActions = isEditing || hoveredId == item.id

                        HStack(spacing: 10) {
                            Circle()
                                .fill(tint.opacity(0.8))
                                .frame(width: 5.5, height: 5.5)

                            if isEditing {
                                TextField("Step title", text: $editingTitle)
                                    .textFieldStyle(.plain)
                                    .font(Theme.font(size: 13.5))
                                    .onSubmit { commitEdit(item) }
                            } else {
                                Text(item.title)
                                    .font(Theme.font(size: 13.5))
                                    .foregroundStyle(Theme.ink)
                                    .onTapGesture(count: 2) {
                                        editingId = item.id
                                        editingTitle = item.title
                                    }
                            }

                            Spacer(minLength: 8)

                            HStack(spacing: 7) {
                                if isEditing {
                                    Button("Save") { commitEdit(item) }
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 11.5, weight: .medium))
                                        .foregroundStyle(Theme.accent)

                                    Button("Cancel") { editingId = nil }
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 11.5))
                                        .foregroundStyle(Theme.tertiaryInk)
                                } else {
                                    Button {
                                        editingId = item.id
                                        editingTitle = item.title
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Rename step")

                                    Button {
                                        guard index > 0 else { return }
                                        store.moveRoutineTemplate(period: period, from: IndexSet(integer: index), to: index - 1)
                                    } label: {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 10))
                                            .foregroundStyle(index == 0 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == 0)

                                    Button {
                                        guard index < items.count - 1 else { return }
                                        store.moveRoutineTemplate(period: period, from: IndexSet(integer: index), to: index + 2)
                                    } label: {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 10))
                                            .foregroundStyle(index == items.count - 1 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == items.count - 1)

                                    Button {
                                        store.deleteRoutineTemplate(item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .opacity(showActions ? 1 : 0)
                            .animation(.easeOut(duration: 0.14), value: showActions)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            hoveredId = inside ? item.id : (hoveredId == item.id ? nil : hoveredId)
                        }

                        if index < items.count - 1 {
                            Divider().opacity(0.4)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 8) {
                    TextField("Add \(period.shortTitle.lowercased()) step…", text: $newItemText)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .onSubmit(addItem)

                    Button("Add", action: addItem)
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(newItemText.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.tertiaryInk : Theme.accent)
                        .disabled(newItemText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func addItem() {
        let trimmed = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addRoutineTemplate(title: trimmed, period: period)
        newItemText = ""
    }

    private func commitEdit(_ item: RoutineTemplateItem) {
        let trimmed = editingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            var updated = item
            updated.title = trimmed
            store.updateRoutineTemplate(updated)
        }
        editingId = nil
    }
}

struct WeeklyMaintenanceTemplateCard: View {
    @Bindable var store: PlannerStore

    @State private var newItemText = ""
    @State private var editingId: UUID? = nil
    @State private var editingTitle = ""
    @State private var hoveredId: UUID? = nil

    private var items: [WeeklyMaintenanceItem] {
        store.config.weeklyMaintenanceItems
    }

    private var selectedDay: WeekdayOption {
        store.weeklyMaintenanceWeekday
    }

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    Text("Weekly Maintenance Plan")
                        .font(Theme.font(size: 16.5, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)

                    Spacer()

                    Text("\(items.count) \(items.count == 1 ? "step" : "steps")")
                        .font(Theme.font(size: 11.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()

                    Menu {
                        ForEach(WeekdayOption.allCases) { day in
                            Button {
                                store.setWeeklyMaintenanceDay(day)
                            } label: {
                                if day == selectedDay {
                                    Label(day.title, systemImage: "checkmark")
                                } else {
                                    Text(day.title)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(selectedDay.title)
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Theme.subtleFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Theme.hairline, lineWidth: 1)
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Choose which day the weekly plan appears")
                }

                Text("Appears alongside your daily page every \(selectedDay.title).")
                    .font(Theme.font(size: 12))
                    .foregroundStyle(Theme.secondaryInk)
                    .padding(.top, -6)

                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        let isEditing = editingId == item.id
                        let showActions = isEditing || hoveredId == item.id

                        HStack(spacing: 10) {
                            Circle()
                                .fill(Theme.accent.opacity(0.85))
                                .frame(width: 5.5, height: 5.5)

                            if isEditing {
                                TextField("Step title", text: $editingTitle)
                                    .textFieldStyle(.plain)
                                    .font(Theme.font(size: 13.5))
                                    .onSubmit { commitEdit(item) }
                            } else {
                                Text(item.title)
                                    .font(Theme.font(size: 13.5))
                                    .foregroundStyle(Theme.ink)
                                    .onTapGesture(count: 2) {
                                        editingId = item.id
                                        editingTitle = item.title
                                    }
                            }

                            Spacer(minLength: 8)

                            HStack(spacing: 7) {
                                if isEditing {
                                    Button("Save") { commitEdit(item) }
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 11.5, weight: .medium))
                                        .foregroundStyle(Theme.accent)

                                    Button("Cancel") { editingId = nil }
                                        .buttonStyle(.plain)
                                        .font(Theme.font(size: 11.5))
                                        .foregroundStyle(Theme.tertiaryInk)
                                } else {
                                    Button {
                                        editingId = item.id
                                        editingTitle = item.title
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Rename step")

                                    Button {
                                        guard index > 0 else { return }
                                        store.moveWeeklyMaintenanceTemplate(from: IndexSet(integer: index), to: index - 1)
                                    } label: {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 10))
                                            .foregroundStyle(index == 0 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == 0)

                                    Button {
                                        guard index < items.count - 1 else { return }
                                        store.moveWeeklyMaintenanceTemplate(from: IndexSet(integer: index), to: index + 2)
                                    } label: {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 10))
                                            .foregroundStyle(index == items.count - 1 ? Theme.hairline : Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(index == items.count - 1)

                                    Button {
                                        store.deleteWeeklyMaintenanceTemplate(item.id)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(Theme.secondaryInk)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .opacity(showActions ? 1 : 0)
                            .animation(.easeOut(duration: 0.14), value: showActions)
                        }
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            hoveredId = inside ? item.id : (hoveredId == item.id ? nil : hoveredId)
                        }

                        if index < items.count - 1 {
                            Divider().opacity(0.4)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("Add weekly step…", text: $newItemText)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .onSubmit(addItem)

                    Button("Add", action: addItem)
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(newItemText.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.tertiaryInk : Theme.accent)
                        .disabled(newItemText.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.subtleFill))
            }
        }
    }

    private func addItem() {
        let trimmed = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addWeeklyMaintenanceTemplate(title: trimmed)
        newItemText = ""
    }

    private func commitEdit(_ item: WeeklyMaintenanceItem) {
        let trimmed = editingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            var updated = item
            updated.title = trimmed
            store.updateWeeklyMaintenanceTemplate(updated)
        }
        editingId = nil
    }
}
