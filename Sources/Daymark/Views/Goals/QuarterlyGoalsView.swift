import SwiftUI

struct QuarterlyGoalsView: View {
    @Bindable var store: PlannerStore
    @State private var newGoalTargetQuarter: QuarterKey? = nil
    @State private var editingTarget: EditingGoalTarget? = nil

    private var displayedYear: Int { store.selectedQuarter.year }
    private var currentQuarter: QuarterKey { QuarterKey() }
    private var isCurrentYear: Bool { displayedYear == currentQuarter.year }

    private var yearQuarters: [QuarterKey] {
        (1...4).map { QuarterKey(year: displayedYear, quarter: $0) }
    }

    private var totalYearGoals: Int {
        yearQuarters.reduce(0) { $0 + store.goals(for: $1).count }
    }

    private var completedYearGoals: Int {
        yearQuarters.reduce(0) { total, q in
            total + store.goals(for: q).filter { $0.status == .completed }.count
        }
    }

    private var defaultNewGoalQuarter: QuarterKey {
        isCurrentYear ? currentQuarter : QuarterKey(year: displayedYear, quarter: 1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header

                // Crisp 2×2 grid of Q1–Q4 with balanced row heights
                VStack(spacing: 24) {
                    HStack(alignment: .top, spacing: 24) {
                        QuarterGridCard(
                            store: store,
                            quarter: QuarterKey(year: displayedYear, quarter: 1),
                            onAddGoal: { newGoalTargetQuarter = $0 },
                            onEditGoal: { goal, q in editingTarget = EditingGoalTarget(goal: goal, quarter: q) }
                        )
                        QuarterGridCard(
                            store: store,
                            quarter: QuarterKey(year: displayedYear, quarter: 2),
                            onAddGoal: { newGoalTargetQuarter = $0 },
                            onEditGoal: { goal, q in editingTarget = EditingGoalTarget(goal: goal, quarter: q) }
                        )
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    HStack(alignment: .top, spacing: 24) {
                        QuarterGridCard(
                            store: store,
                            quarter: QuarterKey(year: displayedYear, quarter: 3),
                            onAddGoal: { newGoalTargetQuarter = $0 },
                            onEditGoal: { goal, q in editingTarget = EditingGoalTarget(goal: goal, quarter: q) }
                        )
                        QuarterGridCard(
                            store: store,
                            quarter: QuarterKey(year: displayedYear, quarter: 4),
                            onAddGoal: { newGoalTargetQuarter = $0 },
                            onEditGoal: { goal, q in editingTarget = EditingGoalTarget(goal: goal, quarter: q) }
                        )
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
        .sheet(item: $newGoalTargetQuarter) { targetQuarter in
            GoalEditorSheet(goal: nil, initialQuarter: targetQuarter) { created, chosenQuarter in
                store.addGoal(created, to: chosenQuarter)
            }
        }
        .sheet(item: $editingTarget) { target in
            GoalEditorSheet(goal: target.goal, initialQuarter: target.quarter) { updated, chosenQuarter in
                if chosenQuarter == target.quarter {
                    store.updateGoal(updated, in: target.quarter)
                } else {
                    store.deleteGoal(target.goal.id, from: target.quarter)
                    store.addGoal(updated, to: chosenQuarter)
                }
            } onDelete: {
                store.deleteGoal(target.goal.id, from: target.quarter)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(displayedYear))
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)
                        .monospacedDigit()

                    if isCurrentYear {
                        Text("THIS YEAR")
                            .font(Theme.font(size: 9.5, weight: .medium))
                            .tracking(0.9)
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                }

                Text(
                    totalYearGoals == 0
                        ? "Quarterly Goals"
                        : "Quarterly Goals  |  \(completedYearGoals) of \(totalYearGoals) completed"
                )
                .font(Theme.font(size: 12.5))
                .foregroundStyle(Theme.secondaryInk)
            }

            Spacer()

            // Year switcher arrows
            HStack(spacing: 2) {
                Button {
                    shiftYear(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Previous year")

                Button {
                    store.selectedQuarter = currentQuarter
                } label: {
                    Text("Current")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(isCurrentYear ? Theme.tertiaryInk : Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isCurrentYear)
                .help("Jump to current year")

                Button {
                    shiftYear(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Next year")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))

            Button {
                newGoalTargetQuarter = defaultNewGoalQuarter
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("New Goal")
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

    private func shiftYear(by delta: Int) {
        let nextYear = displayedYear + delta
        let q = isCurrentYear ? currentQuarter.quarter : store.selectedQuarter.quarter
        store.selectedQuarter = QuarterKey(year: nextYear, quarter: q)
    }
}

extension QuarterKey: Identifiable {
    public var id: String { rawValue }
}

private struct EditingGoalTarget: Identifiable {
    let goal: QuarterlyGoal
    let quarter: QuarterKey
    var id: UUID { goal.id }
}

private struct QuarterGridCard: View {
    @Bindable var store: PlannerStore
    let quarter: QuarterKey
    let onAddGoal: (QuarterKey) -> Void
    let onEditGoal: (QuarterlyGoal, QuarterKey) -> Void

    @State private var isEditingTheme = false
    @State private var themeDraft = ""
    @State private var hoveredGoalId: UUID? = nil

    private var doc: QuarterDocument {
        store.quarters[quarter] ?? QuarterDocument(quarter: quarter)
    }

    private var isCurrent: Bool { quarter == QuarterKey() }

    private var averageProgress: Double {
        let active = doc.goals.filter { $0.status != .deferred }
        guard !active.isEmpty else { return 0 }
        return active.map(\.progress).reduce(0, +) / Double(active.count)
    }

    private var completedCount: Int {
        doc.goals.filter { $0.status == .completed }.count
    }

    var body: some View {
        PlannerCard(padding: 26) {
            VStack(alignment: .leading, spacing: 18) {
                // Quarter card header
                HStack(alignment: .center, spacing: 8) {
                    Text("Q\(quarter.quarter)")
                        .font(Theme.font(size: 19, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(Theme.ink)

                    Text(quarter.dateRangeLabel.uppercased())
                        .font(Theme.font(size: 9.5, weight: .medium))
                        .tracking(0.9)
                        .foregroundStyle(Theme.tertiaryInk)

                    if isCurrent {
                        Text("CURRENT")
                            .font(Theme.font(size: 8.5, weight: .medium))
                            .tracking(0.8)
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Theme.accentSoft))
                    }

                    Spacer()

                    if !doc.goals.isEmpty {
                        Text("\(completedCount)/\(doc.goals.count)")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.tertiaryInk)
                            .monospacedDigit()
                    }

                    Button {
                        onAddGoal(quarter)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Theme.secondaryInk)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Theme.subtleFill))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Add goal to Q\(quarter.quarter) \(quarter.year)")
                }

                // Editable theme row
                if isEditingTheme {
                    HStack(spacing: 6) {
                        TextField("Quarter theme…", text: $themeDraft)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 12))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.subtleFill))
                            .onSubmit {
                                store.updateQuarterTheme(themeDraft.trimmingCharacters(in: .whitespacesAndNewlines), for: quarter)
                                isEditingTheme = false
                            }

                        Button("Save") {
                            store.updateQuarterTheme(themeDraft.trimmingCharacters(in: .whitespacesAndNewlines), for: quarter)
                            isEditingTheme = false
                        }
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 11, weight: .medium))
                        .foregroundStyle(Theme.accent)

                        Button("Cancel") { isEditingTheme = false }
                            .buttonStyle(.plain)
                            .font(Theme.font(size: 11))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                } else {
                    Button {
                        themeDraft = doc.focusTheme
                        isEditingTheme = true
                    } label: {
                        HStack(spacing: 5) {
                            Text(doc.focusTheme.isEmpty ? "Add a theme…" : doc.focusTheme)
                                .font(Theme.font(size: 12))
                                .foregroundStyle(doc.focusTheme.isEmpty ? Theme.tertiaryInk : Theme.secondaryInk)
                                .lineLimit(1)
                            Image(systemName: "pencil")
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.tertiaryInk.opacity(0.75))
                        }
                    }
                    .buttonStyle(.plain)
                }

                // Compact progress bar
                VStack(alignment: .leading, spacing: 5) {
                    HairlineProgressBar(
                        value: doc.goals.isEmpty ? 0 : averageProgress,
                        tint: isCurrent ? Theme.accent : Theme.accent.opacity(0.7),
                        height: 3.5
                    )
                    HStack {
                        Text(doc.goals.isEmpty ? "No progress yet" : "\(Int((averageProgress * 100).rounded()))% complete")
                            .font(Theme.font(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                            .monospacedDigit()
                        Spacer()
                        if isCurrent, let remaining = quarter.daysRemaining() {
                            Text("\(remaining) \(remaining == 1 ? "day" : "days") left")
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.tertiaryInk)
                                .monospacedDigit()
                        }
                    }
                }

                Divider().opacity(0.4)

                // Goals list inside quarter card
                if doc.goals.isEmpty {
                    VStack(spacing: 8) {
                        Text("No goals for Q\(quarter.quarter) yet")
                            .font(Theme.font(size: 12.5))
                            .foregroundStyle(Theme.tertiaryInk)
                        Button {
                            onAddGoal(quarter)
                        } label: {
                            Text("Add a goal")
                                .font(Theme.font(size: 12, weight: .medium))
                                .foregroundStyle(Theme.accent)
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, minHeight: 116, alignment: .center)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(doc.goals.enumerated()), id: \.element.id) { index, goal in
                            compactGoalRow(goal)
                            if index < doc.goals.count - 1 {
                                Divider()
                                    .opacity(0.32)
                                    .padding(.vertical, 12)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .top)
                }

                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isCurrent ? Theme.accent.opacity(0.4) : Color.clear, lineWidth: 1)
                .allowsHitTesting(false)
        )
    }

    @ViewBuilder
    private func compactGoalRow(_ goal: QuarterlyGoal) -> some View {
        let tint = Theme.color(for: goal.color)
        let isDone = goal.status == .completed
        let isHovered = hoveredGoalId == goal.id

        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top, spacing: 9) {
                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        store.toggleGoalCompleted(goal.id, in: quarter)
                    }
                } label: {
                    CheckCircle(isCompleted: isDone, tint: tint, size: 15.5)
                }
                .buttonStyle(.plain)
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.title)
                        .font(Theme.font(size: 13.5, weight: .medium))
                        .foregroundStyle(isDone ? Theme.tertiaryInk : Theme.ink)
                        .strikethrough(isDone, color: Theme.tertiaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        if !goal.category.isEmpty {
                            Text(goal.category.uppercased())
                                .font(Theme.font(size: 8.5, weight: .medium))
                                .tracking(0.6)
                                .foregroundStyle(tint)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(tint.opacity(0.12)))
                        }
                        if goal.status == .deferred {
                            Text("DEFERRED")
                                .font(Theme.font(size: 8.5, weight: .medium))
                                .tracking(0.6)
                                .foregroundStyle(Theme.tertiaryInk)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Theme.subtleFill))
                        }
                        if !goal.notes.isEmpty {
                            Text(goal.notes)
                                .font(Theme.font(size: 11))
                                .foregroundStyle(Theme.tertiaryInk)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Text("\(goal.progressPercent)%")
                        .font(Theme.font(size: 11, weight: .medium))
                        .foregroundStyle(tint)
                        .monospacedDigit()

                    Button {
                        onEditGoal(goal, quarter)
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .opacity(isHovered ? 1 : 0)
                    .help("Edit goal")
                }
            }

            if !goal.milestones.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(goal.milestones) { milestone in
                        Button {
                            withAnimation(.easeOut(duration: 0.12)) {
                                store.toggleGoalMilestone(goalId: goal.id, milestoneId: milestone.id, in: quarter)
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: milestone.isCompleted ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(milestone.isCompleted ? tint : Theme.tertiaryInk)
                                Text(milestone.title)
                                    .font(Theme.font(size: 12))
                                    .foregroundStyle(milestone.isCompleted ? Theme.tertiaryInk : Theme.secondaryInk)
                                    .strikethrough(milestone.isCompleted, color: Theme.tertiaryInk)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 24)
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            hoveredGoalId = inside ? goal.id : (hoveredGoalId == goal.id ? nil : hoveredGoalId)
        }
    }
}

private struct GoalEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let isNew: Bool
    private let year: Int
    @State private var selectedQuarterNumber: Int
    @State private var goal: QuarterlyGoal
    @State private var newMilestoneTitle = ""
    let onSave: (QuarterlyGoal, QuarterKey) -> Void
    var onDelete: (() -> Void)? = nil

    init(
        goal: QuarterlyGoal?,
        initialQuarter: QuarterKey,
        onSave: @escaping (QuarterlyGoal, QuarterKey) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.isNew = (goal == nil)
        self.year = initialQuarter.year
        self._selectedQuarterNumber = State(initialValue: initialQuarter.quarter)
        self._goal = State(initialValue: goal ?? QuarterlyGoal(title: ""))
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isNew ? "New Quarterly Goal" : "Edit Goal")
                .font(Theme.font(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)

            VStack(alignment: .leading, spacing: 5) {
                Text("Quarter (\(String(year)))")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                Picker("Quarter", selection: $selectedQuarterNumber) {
                    ForEach(1...4, id: \.self) { q in
                        Text("Q\(q)").tag(q)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Goal")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("e.g. Launch my personal project", text: $goal.title)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13.5))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Category (optional)")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    TextField("Work, Health, Craft…", text: $goal.category)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 13))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Status")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Menu {
                        ForEach(GoalStatus.allCases) { status in
                            Button {
                                goal.status = status
                            } label: {
                                if goal.status == status {
                                    Label(status.label, systemImage: "checkmark")
                                } else {
                                    Text(status.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(goal.status.label)
                                .font(Theme.font(size: 12.5, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .frame(width: 124, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.subtleFill))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .menuStyle(.borderlessButton)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Accent")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                HStack(spacing: 8) {
                    ForEach(AccentTag.allCases) { tag in
                        Button {
                            goal.color = tag
                        } label: {
                            Circle()
                                .fill(Theme.color(for: tag))
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(goal.color == tag ? 0.7 : 0), lineWidth: 2)
                                        .padding(-3)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(tag.label)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Why it matters / notes")
                    .font(Theme.font(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.secondaryInk)
                TextField("Short context or success criteria", text: $goal.notes)
                    .textFieldStyle(.plain)
                    .font(Theme.font(size: 13))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.subtleFill))
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Milestones")
                        .font(Theme.font(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Spacer()
                    if goal.milestones.isEmpty {
                        Text("Or drag manual progress below")
                            .font(Theme.font(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                }

                ForEach($goal.milestones) { $milestone in
                    HStack(spacing: 8) {
                        Button {
                            milestone.isCompleted.toggle()
                        } label: {
                            Image(systemName: milestone.isCompleted ? "checkmark.square.fill" : "square")
                                .foregroundStyle(milestone.isCompleted ? Theme.color(for: goal.color) : Theme.tertiaryInk)
                        }
                        .buttonStyle(.plain)

                        TextField("Milestone", text: $milestone.title)
                            .textFieldStyle(.plain)
                            .font(Theme.font(size: 12.5))

                        Button {
                            goal.milestones.removeAll { $0.id == milestone.id }
                        } label: {
                            Image(systemName: "minus.circle")
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Theme.subtleFill))
                }

                HStack(spacing: 8) {
                    TextField("Add a milestone…", text: $newMilestoneTitle)
                        .textFieldStyle(.plain)
                        .font(Theme.font(size: 12.5))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.subtleFill))
                        .onSubmit(addMilestone)
                    Button("Add", action: addMilestone)
                        .buttonStyle(.plain)
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(newMilestoneTitle.trimmingCharacters(in: .whitespaces).isEmpty ? Theme.tertiaryInk : Theme.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 7).fill(Theme.accentSoft))
                        .disabled(newMilestoneTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            if goal.milestones.isEmpty && goal.status != .completed {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Progress")
                            .font(Theme.font(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.secondaryInk)
                        Spacer()
                        Text("\(Int((goal.manualProgress * 100).rounded()))%")
                            .font(Theme.font(size: 11.5))
                            .foregroundStyle(Theme.secondaryInk)
                            .monospacedDigit()
                    }
                    Slider(value: $goal.manualProgress, in: 0...1, step: 0.05)
                        .tint(Theme.color(for: goal.color))
                }
            }

            Divider()

            HStack {
                if let onDelete {
                    Button("Delete", role: .destructive) {
                        onDelete()
                        dismiss()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancel") { dismiss() }
                Button {
                    goal.title = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    let target = QuarterKey(year: year, quarter: selectedQuarterNumber)
                    onSave(goal, target)
                    dismiss()
                } label: {
                    PrimaryButtonLabel(
                        title: isNew ? "Create Goal" : "Save Changes",
                        isEnabled: !goal.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
                .buttonStyle(.plain)
                .disabled(goal.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 440)
        .background(Theme.surface)
    }

    private func addMilestone() {
        let trimmed = newMilestoneTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        goal.milestones.append(GoalMilestone(title: trimmed))
        newMilestoneTitle = ""
    }
}
