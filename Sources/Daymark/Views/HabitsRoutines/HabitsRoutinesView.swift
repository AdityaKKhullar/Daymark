import SwiftUI

struct HabitsRoutinesView: View {
    @Bindable var store: PlannerStore
    @State private var newHabitName = ""
    @State private var newHabitColor: AccentTag = .sage
    @State private var newHabitSchedule: HabitSchedule = .daily
    @State private var showArchived = false
    @State private var editingHabit: HabitDefinition? = nil
    @State private var hoveredHabitId: UUID? = nil

    private var last30Days: [DateKey] { DateKey.today().trailingDays(count: 30) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Habits & Routines")
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                    Text("Define your daily checklists, weekly reset, and habits.")
                        .font(Theme.font(size: 13.5))
                        .foregroundStyle(Theme.secondaryInk)
                }

                // Morning & Night Routine templates side-by-side
                HStack(alignment: .top, spacing: 22) {
                    RoutineTemplateCard(store: store, period: .morning)
                    RoutineTemplateCard(store: store, period: .night)
                }
                .fixedSize(horizontal: false, vertical: true)

                // Weekly Maintenance Plan template
                WeeklyMaintenanceTemplateCard(store: store)

                // Custom Habit Tracker management + 30-day matrix
                habitsCard
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1080, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(item: $editingHabit) { habit in
            HabitEditorSheet(habit: habit) { updated in
                store.updateHabit(updated)
            } onDelete: {
                store.deleteHabit(habit.id)
            }
        }
    }

    private var habitsCard: some View {
        let displayedHabits = showArchived ? store.config.habits : store.activeHabits
        let archivedCount = store.config.habits.filter(\.isArchived).count

        return PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Habit Tracker")
                        .font(Theme.font(size: 17, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(Theme.ink)

                    Text("\(displayedHabits.count)")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(Theme.tertiaryInk)
                        .monospacedDigit()

                    Spacer()

                    Text("Last 30 days")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.tertiaryInk)

                    if archivedCount > 0 {
                        Toggle("Show archived (\(archivedCount))", isOn: $showArchived)
                            .toggleStyle(.checkbox)
                            .font(Theme.font(size: 11))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                }

                // Inline add new habit bar
                HStack(spacing: 12) {
                    TextField("New habit name (e.g. Meditate 10 min)…", text: $newHabitName)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .onSubmit(submitHabit)

                    // Custom dropdown pill matching the rest of Daymark
                    Menu {
                        ForEach(HabitSchedule.allCases) { schedule in
                            Button {
                                newHabitSchedule = schedule
                            } label: {
                                if newHabitSchedule == schedule {
                                    Label(schedule.label, systemImage: "checkmark")
                                } else {
                                    Text(schedule.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(newHabitSchedule.label)
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    HStack(spacing: 6) {
                        ForEach(AccentTag.allCases) { tag in
                            Button {
                                newHabitColor = tag
                            } label: {
                                Circle()
                                    .fill(Theme.color(for: tag))
                                    .frame(width: 13, height: 13)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.primary.opacity(newHabitColor == tag ? 0.75 : 0), lineWidth: 1.5)
                                            .padding(-2.5)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button(action: submitHabit) {
                        PrimaryButtonLabel(
                            title: "Add Habit",
                            isEnabled: !newHabitName.trimmingCharacters(in: .whitespaces).isEmpty,
                            compact: true
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(newHabitName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleFill))

                if displayedHabits.isEmpty {
                    Text("No habits yet. Add one above to start tracking daily.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(displayedHabits.enumerated()), id: \.element.id) { idx, habit in
                            habitMatrixRow(habit)
                            if idx < displayedHabits.count - 1 {
                                Divider().opacity(0.45)
                            }
                        }
                    }
                }
            }
        }
    }

    private func habitMatrixRow(_ habit: HabitDefinition) -> some View {
        let tint = Theme.color(for: habit.color)
        let streak = store.habitStreak(for: habit, endingOn: .today())
        let rate = Int((store.habitCompletionRate(for: habit, endingOn: .today(), days: 30) * 100).rounded())

        return HStack(spacing: 12) {
            HStack(spacing: 9) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 1) {
                    Text(habit.name)
                        .font(Theme.font(size: 13, weight: .medium))
                        .foregroundStyle(habit.isArchived ? Theme.tertiaryInk : Theme.ink)
                    Text(habit.isArchived ? "Archived" : habit.schedule.label)
                        .font(Theme.font(size: 10.5))
                        .foregroundStyle(Theme.tertiaryInk)
                }
            }
            .frame(width: 190, alignment: .leading)

            // 30-day interactive matrix
            HStack(spacing: 3) {
                ForEach(last30Days, id: \.self) { day in
                    let completed = store.isHabitCompleted(habit.id, on: day)
                    let scheduled = habit.schedule.isScheduled(on: day)
                    Button {
                        store.toggleHabit(habit.id, on: day)
                    } label: {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(completed ? tint : (scheduled ? Theme.hairline : Theme.subtleFill))
                            .frame(width: 11, height: 11)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                    .strokeBorder(day == .today() ? tint.opacity(0.8) : Color.clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("\(day.formattedLong()): \(completed ? "Done" : "Not done")")
                }
            }

            Spacer(minLength: 6)

            HStack(spacing: 10) {
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(rate)%")
                        .font(Theme.font(size: 11.5, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(streak > 0 ? "\(streak)d streak" : "no streak")
                        .font(Theme.font(size: 9.5))
                        .foregroundStyle(Theme.tertiaryInk)
                }
                .frame(width: 60, alignment: .trailing)

                Button {
                    editingHabit = habit
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.secondaryInk)
                }
                .buttonStyle(.plain)
                .opacity(hoveredHabitId == habit.id ? 1 : 0)
                .animation(.easeOut(duration: 0.14), value: hoveredHabitId == habit.id)
                .help("Edit habit")
            }
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredHabitId = inside ? habit.id : (hoveredHabitId == habit.id ? nil : hoveredHabitId)
        }
    }

    private func submitHabit() {
        let trimmed = newHabitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addHabit(name: trimmed, color: newHabitColor, schedule: newHabitSchedule)
        newHabitName = ""
    }
}

private struct HabitEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State var habit: HabitDefinition
    let onSave: (HabitDefinition) -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit Habit")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Name")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Habit name", text: $habit.name)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Schedule")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                Picker("Schedule", selection: $habit.schedule) {
                    ForEach(HabitSchedule.allCases) { schedule in
                        Text(schedule.label).tag(schedule)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Color")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    ForEach(AccentTag.allCases) { tag in
                        Button {
                            habit.color = tag
                        } label: {
                            Circle()
                                .fill(Theme.color(for: tag))
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(habit.color == tag ? 0.7 : 0), lineWidth: 2)
                                        .padding(-3)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle("Archived (hidden from Daily Page)", isOn: $habit.isArchived)
                .font(Theme.font(size: 12.5))

            HStack {
                Button("Delete", role: .destructive) {
                    onDelete()
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                Spacer()
                Button("Cancel") { dismiss() }
                Button {
                    onSave(habit)
                    dismiss()
                } label: {
                    PrimaryButtonLabel(
                        title: "Save",
                        isEnabled: !habit.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        compact: true
                    )
                }
                .buttonStyle(.plain)
                .disabled(habit.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 340)
    }
}
