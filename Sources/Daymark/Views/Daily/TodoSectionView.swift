import SwiftUI

struct TodoSectionView: View {
    @Bindable var store: PlannerStore
    @State private var newTodoTitle = ""
    @State private var newTodoIsFocus = false
    @State private var selectedGoalId: UUID? = nil
    @State private var editingTodoId: UUID? = nil
    @State private var editingTitle = ""
    @State private var hoveredTodoId: UUID? = nil
    @FocusState private var isAddFocused: Bool

    private var dateKey: DateKey { store.selectedDate }
    private var record: DailyRecord { store.dailyRecords[dateKey] ?? DailyRecord(date: dateKey) }
    private var quarterGoals: [QuarterlyGoal] { store.activeGoals(for: dateKey.quarterKey()) }

    private var sortedTodos: [TodoItem] {
        record.todos.sorted { a, b in
            if a.isCompleted != b.isCompleted { return !a.isCompleted }
            if a.isFocus != b.isFocus { return a.isFocus }
            return a.createdAt < b.createdAt
        }
    }

    private var completedCount: Int {
        record.todos.filter(\.isCompleted).count
    }

    private var carryOverCandidate: (date: DateKey, items: [TodoItem])? {
        guard store.config.uiPreferences.showTodoCarryOver else { return nil }
        guard let candidate = store.unfinishedTodosFromPreviousDay(before: dateKey) else { return nil }
        let existingTitles = Set(record.todos.map { $0.title.lowercased() })
        let remaining = candidate.items.filter { !existingTitles.contains($0.title.lowercased()) }
        guard !remaining.isEmpty else { return nil }
        return (candidate.date, remaining)
    }

    var body: some View {
        PlannerCard(padding: 24) {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader(
                    title: "To-Do",
                    systemImage: "circle.inset.filled",
                    trailing: record.todos.isEmpty ? nil : "\(completedCount)/\(record.todos.count)"
                )

                // Quick add input row
                HStack(spacing: 10) {
                    Button {
                        newTodoIsFocus.toggle()
                    } label: {
                        Image(systemName: newTodoIsFocus ? "star.fill" : "plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(newTodoIsFocus ? Theme.color(for: .amber) : Theme.accent)
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .help(newTodoIsFocus ? "Marked as priority focus" : "Toggle priority focus")

                    TextField("Add a task…", text: $newTodoTitle)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13.5))
                        .focused($isAddFocused)
                        .onSubmit(submitNewTodo)

                    if !quarterGoals.isEmpty {
                        Menu {
                            Button("No goal link") {
                                selectedGoalId = nil
                            }
                            Divider()
                            ForEach(quarterGoals) { goal in
                                Button {
                                    selectedGoalId = goal.id
                                } label: {
                                    Label(goal.title, systemImage: selectedGoalId == goal.id ? "checkmark" : "target")
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "target")
                                    .font(.system(size: 10.5))
                                if let id = selectedGoalId,
                                   let goal = quarterGoals.first(where: { $0.id == id }) {
                                    Text(goal.title)
                                        .lineLimit(1)
                                        .frame(maxWidth: 110, alignment: .leading)
                                }
                            }
                            .font(Theme.font(size: 11))
                            .foregroundStyle(selectedGoalId == nil ? Theme.tertiaryInk : Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(selectedGoalId == nil ? Color.clear : Theme.accentSoft)
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                        .help("Link task to a quarterly goal")
                    }

                    if !newTodoTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button("Add", action: submitNewTodo)
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Theme.subtleFill)
                )

                // Subtle carry-over strip if previous day has unfinished items
                if dateKey >= .today(), let carry = carryOverCandidate {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.uturn.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.secondaryInk)
                        Text("\(carry.items.count) unfinished from \(carry.date.relativeLabel() ?? carry.date.formattedLong())")
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.secondaryInk)
                        Spacer()
                        Button("Bring over") {
                            store.carryOverUnfinishedTodos(from: carry.date, to: dateKey)
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.accentSoft.opacity(0.65))
                    )
                }

                // Task rows
                if sortedTodos.isEmpty {
                    Text("No tasks yet. Keep the list short and meaningful.")
                        .font(Theme.font(size: 12.5))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(sortedTodos.enumerated()), id: \.element.id) { idx, item in
                            todoRow(item)
                            if idx < sortedTodos.count - 1 {
                                Divider()
                                    .opacity(0.45)
                                    .padding(.leading, 26)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func todoRow(_ item: TodoItem) -> some View {
        let linkedGoal = store.goal(withId: item.linkedGoalId)
        let isHovered = hoveredTodoId == item.id

        HStack(alignment: .center, spacing: 10) {
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    store.toggleTodo(item.id, on: dateKey)
                }
            } label: {
                CheckCircle(
                    isCompleted: item.isCompleted,
                    tint: item.isFocus ? Theme.color(for: .amber) : Theme.accent,
                    size: 16
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                if editingTodoId == item.id {
                    TextField("Task", text: $editingTitle)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13.5))
                        .onSubmit {
                            store.updateTodoTitle(item.id, title: editingTitle, on: dateKey)
                            editingTodoId = nil
                        }
                } else {
                    Text(item.title)
                        .font(Theme.font(size: 13.5))
                        .foregroundStyle(item.isCompleted ? Theme.tertiaryInk : Theme.ink)
                        .strikethrough(item.isCompleted, color: Theme.tertiaryInk)
                        .onTapGesture(count: 2) {
                            editingTodoId = item.id
                            editingTitle = item.title
                        }
                }

                if let goal = linkedGoal {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Theme.color(for: goal.color))
                            .frame(width: 5, height: 5)
                        Text(goal.title)
                            .font(Theme.font(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            if item.isFocus && !item.isCompleted {
                Image(systemName: "star.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.color(for: .amber).opacity(0.9))
            }

            if isHovered {
                HStack(spacing: 6) {
                    Button {
                        store.toggleTodoFocus(item.id, on: dateKey)
                    } label: {
                        Image(systemName: item.isFocus ? "star.fill" : "star")
                            .font(.system(size: 11))
                            .foregroundStyle(item.isFocus ? Theme.color(for: .amber) : Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Toggle priority")

                    Button {
                        editingTodoId = item.id
                        editingTitle = item.title
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Rename task")

                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            store.deleteTodo(item.id, on: dateKey)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Delete task")
                }
                .transition(.opacity)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredTodoId = inside ? item.id : (hoveredTodoId == item.id ? nil : hoveredTodoId)
        }
    }

    private func submitNewTodo() {
        let title = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        store.addTodo(title: title, isFocus: newTodoIsFocus, linkedGoalId: selectedGoalId, on: dateKey)
        newTodoTitle = ""
        newTodoIsFocus = false
        selectedGoalId = nil
        isAddFocused = true
    }
}
