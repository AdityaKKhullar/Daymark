import SwiftUI

struct WeeklyMaintenanceSectionView: View {
    @Bindable var store: PlannerStore

    private var dateKey: DateKey { store.selectedDate }
    private var items: [WeeklyCheckItem] { store.weeklyMaintenanceItems(on: dateKey) }
    private var doneCount: Int { items.filter(\.isCompleted).count }
    private var progress: Double {
        items.isEmpty ? 0.0 : Double(doneCount) / Double(items.count)
    }

    var body: some View {
        PlannerCard(padding: 22) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    SectionHeader(
                        title: "Weekly Maintenance",
                        systemImage: "arrow.triangle.2.circlepath",
                        trailing: items.isEmpty ? nil : "\(doneCount)/\(items.count)",
                        tint: Theme.accent
                    )

                    Button {
                        store.selectedSection = .habits
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Customize weekly maintenance checklist")
                }

                if !items.isEmpty {
                    HairlineProgressBar(
                        value: progress,
                        tint: Theme.accent,
                        height: 3
                    )
                }

                if items.isEmpty {
                    Text("No weekly steps set yet.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                } else {
                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    store.toggleWeeklyMaintenanceCheck(item.id, on: dateKey)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    CheckCircle(
                                        isCompleted: item.isCompleted,
                                        tint: Theme.accent,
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
