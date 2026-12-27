import SwiftUI

struct HabitsSectionView: View {
    @Bindable var store: PlannerStore

    private var dateKey: DateKey { store.selectedDate }
    private var habits: [HabitDefinition] { store.activeHabits }
    private var trailingWeek: [DateKey] { dateKey.trailingDays(count: 7) }

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    SectionHeader(
                        title: "Habits",
                        systemImage: "sparkles"
                    )
                    Button {
                        store.selectedSection = .habits
                    } label: {
                        Text("Manage")
                            .font(Theme.font(size: 11, weight: .medium))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }

                if habits.isEmpty {
                    Text("No active habits yet. Add one in Habits & Routines.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                } else {
                    // Subtle weekday header aligned with the 7-day dot strip
                    HStack {
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(trailingWeek, id: \.self) { day in
                                Text(day.formattedWeekdayShort())
                                    .font(Theme.font(size: 9, weight: day == dateKey ? .bold : .medium))
                                    .foregroundStyle(day == dateKey ? Theme.ink : Theme.tertiaryInk)
                                    .frame(width: 9)
                            }
                        }
                        .padding(.trailing, 32)
                    }

                    VStack(spacing: 11) {
                        ForEach(habits) { habit in
                            habitRow(habit)
                        }
                    }
                }
            }
        }
    }

    private func habitRow(_ habit: HabitDefinition) -> some View {
        let isDone = store.isHabitCompleted(habit.id, on: dateKey)
        let isScheduled = habit.schedule.isScheduled(on: dateKey)
        let tint = Theme.color(for: habit.color)
        let streak = store.habitStreak(for: habit, endingOn: dateKey)

        return HStack(spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.14)) {
                    store.toggleHabit(habit.id, on: dateKey)
                }
            } label: {
                HStack(spacing: 8) {
                    CheckCircle(isCompleted: isDone, tint: tint, size: 15)
                    Text(habit.name)
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(isScheduled || isDone ? Theme.ink : Theme.tertiaryInk)
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            // 7-day rolling consistency dots
            HStack(spacing: 5) {
                ForEach(trailingWeek, id: \.self) { day in
                    let done = store.isHabitCompleted(habit.id, on: day)
                    let scheduled = habit.schedule.isScheduled(on: day)
                    Circle()
                        .fill(
                            done ? tint : (scheduled ? Theme.hairline : Color.clear)
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    day == dateKey ? tint.opacity(0.6) : (scheduled ? Color.clear : Theme.hairline.opacity(0.6)),
                                    lineWidth: day == dateKey ? 1 : 0.7
                                )
                        )
                        .frame(width: 9, height: 9)
                }
            }

            // Current streak
            Text(streak > 0 ? "\(streak)d" : "—")
                .font(Theme.font(size: 10.5, weight: .medium))
                .foregroundStyle(streak > 0 ? tint : Theme.tertiaryInk)
                .frame(width: 26, alignment: .trailing)
        }
    }
}
