import SwiftUI

struct RoutinesSectionView: View {
    @Bindable var store: PlannerStore

    private var dateKey: DateKey { store.selectedDate }

    var body: some View {
        VStack(spacing: 18) {
            routineCard(for: .morning)
            routineCard(for: .night)
        }
    }

    @ViewBuilder
    private func routineCard(for period: RoutinePeriod) -> some View {
        let items = store.routineItems(for: period, on: dateKey)
        let doneCount = items.filter(\.isCompleted).count
        let progress = items.isEmpty ? 0.0 : Double(doneCount) / Double(items.count)

        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    SectionHeader(
                        title: period.title,
                        systemImage: period.systemImage,
                        trailing: items.isEmpty ? nil : "\(doneCount)/\(items.count)",
                        tint: period == .morning ? Theme.color(for: .amber) : Theme.color(for: .slate)
                    )

                    Button {
                        store.selectedSection = .habits
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Customize routine checklist")
                }

                if !items.isEmpty {
                    HairlineProgressBar(
                        value: progress,
                        tint: period == .morning ? Theme.color(for: .amber) : Theme.color(for: .slate),
                        height: 3
                    )
                }

                if items.isEmpty {
                    Text("No routine steps yet.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                } else {
                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    store.toggleRoutineCheck(item.id, on: dateKey)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    CheckCircle(
                                        isCompleted: item.isCompleted,
                                        tint: period == .morning ? Theme.color(for: .amber) : Theme.color(for: .slate),
                                        size: 14.5
                                    )
                                    Text(item.title)
                                        .font(Theme.font(size: 12.5))
                                        .foregroundStyle(item.isCompleted ? Theme.tertiaryInk : Theme.ink)
                                        .strikethrough(item.isCompleted, color: Theme.tertiaryInk)
                                        .multilineTextAlignment(.leading)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }
}
