import SwiftUI

struct DailyHeaderView: View {
    @Bindable var store: PlannerStore
    @State private var showDatePicker = false

    private var dateKey: DateKey { store.selectedDate }
    private var isToday: Bool { dateKey == .today() }
    private var currentQuarter: QuarterKey { dateKey.quarterKey() }
    private var activeGoalCount: Int { store.activeGoals(for: currentQuarter).count }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(dateKey.formattedLong())
                        .font(Theme.font(size: 30, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Theme.ink)

                    if let relative = dateKey.relativeLabel() {
                        Text(relative.uppercased())
                            .font(Theme.font(size: 9.5, weight: .medium))
                            .tracking(0.9)
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        store.selectedQuarter = currentQuarter
                        store.selectedSection = .goals
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "target")
                                .font(.system(size: 10, weight: .medium))
                            Text(currentQuarter.displayTitle)
                                .font(Theme.font(size: 12, weight: .medium))
                            Divider()
                                .frame(height: 10)
                                .opacity(0.6)
                            Text("\(activeGoalCount) active \(activeGoalCount == 1 ? "goal" : "goals")")
                                .font(Theme.font(size: 12))
                        }
                        .foregroundStyle(Theme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                    .help("Open \(currentQuarter.displayTitle) goals")
                }
            }

            Spacer()

            // Minimal date navigation control
            HStack(spacing: 2) {
                Button {
                    store.shiftDay(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Previous day (⌘[)")

                Button {
                    store.goToToday()
                } label: {
                    Text("Today")
                        .font(Theme.font(size: 12, weight: .medium))
                        .foregroundStyle(isToday ? Theme.tertiaryInk : Theme.ink)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isToday)
                .help("Jump to today (⌘T)")

                Button {
                    store.shiftDay(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Next day (⌘])")

                Divider()
                    .frame(height: 14)
                    .padding(.horizontal, 3)

                Button {
                    showDatePicker.toggle()
                } label: {
                    Image(systemName: "calendar")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondaryInk)
                .help("Pick a date")
                .popover(isPresented: $showDatePicker, arrowEdge: .bottom) {
                    CalendarPopoverView(store: store) { picked in
                        store.selectDate(picked)
                        showDatePicker = false
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
        }
    }
}
