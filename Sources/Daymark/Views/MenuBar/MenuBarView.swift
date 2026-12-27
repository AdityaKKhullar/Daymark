import AppKit
import SwiftUI

struct MenuBarView: View {
    @Bindable var store: PlannerStore
    @Environment(\.openWindow) private var openWindow

    private var today: DateKey { .today() }
    private var todayRecord: DailyRecord {
        store.dailyRecords[today] ?? DailyRecord(date: today)
    }

    private var latestTodos: [TodoItem] {
        Array(
            todayRecord.todos
                .sorted { $0.createdAt > $1.createdAt }
                .prefix(store.config.uiPreferences.menuBarTaskLimit)
        )
    }

    private var upcomingEvents: [ImportantEvent] {
        Array(
            todayRecord.events
                .sorted { $0.sortKey < $1.sortKey }
                .prefix(store.config.uiPreferences.menuBarEventLimit)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(alignment: .firstTextBaseline) {
                Text(today.formattedLong())
                    .font(Theme.font(size: 14.5, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("TODAY")
                    .font(Theme.font(size: 9.5, weight: .medium))
                    .tracking(0.9)
                    .foregroundStyle(Theme.accent)
            }

            Divider().opacity(0.5)

            // Latest 3 To-Do tasks
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "circle.inset.filled")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Text("Latest Tasks")
                        .font(Theme.font(size: 11.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }

                if latestTodos.isEmpty {
                    Text("No tasks for today yet.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 2)
                } else {
                    VStack(spacing: 6) {
                        ForEach(latestTodos) { item in
                            Button {
                                withAnimation(.easeOut(duration: 0.14)) {
                                    store.toggleTodo(item.id, on: today)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    CheckCircle(
                                        isCompleted: item.isCompleted,
                                        tint: item.isFocus ? Theme.color(for: .amber) : Theme.accent,
                                        size: 14
                                    )
                                    Text(item.title)
                                        .font(Theme.font(size: 12.5))
                                        .foregroundStyle(item.isCompleted ? Theme.tertiaryInk : Theme.ink)
                                        .strikethrough(item.isCompleted, color: Theme.tertiaryInk)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    if item.isFocus && !item.isCompleted {
                                        Image(systemName: "star.fill")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(Theme.color(for: .amber).opacity(0.9))
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Divider().opacity(0.4)

            // Up to 3 Important Events
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.secondaryInk)
                    Text("Important Events")
                        .font(Theme.font(size: 11.5, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }

                if upcomingEvents.isEmpty {
                    Text("No events scheduled.")
                        .font(Theme.font(size: 12))
                        .foregroundStyle(Theme.tertiaryInk)
                        .padding(.vertical, 2)
                } else {
                    VStack(spacing: 6) {
                        ForEach(upcomingEvents) { event in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(event.time.isEmpty ? "ALL DAY" : event.time)
                                    .font(Theme.font(size: event.time.isEmpty ? 9 : 11, weight: .medium))
                                    .foregroundStyle(event.time.isEmpty ? Theme.tertiaryInk : Theme.accent)
                                    .frame(width: 46, alignment: .leading)
                                Text(event.title)
                                    .font(Theme.font(size: 12.5))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }

            Divider().opacity(0.5)

            // Open Daymark + subtle Quit
            HStack(spacing: 12) {
                Button {
                    openFullDay()
                } label: {
                    HStack(spacing: 6) {
                        Text("Open Daymark")
                            .font(Theme.font(size: 12.5, weight: .medium))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.accent)
                    )
                }
                .buttonStyle(.plain)

                Button("Quit") {
                    store.flushPendingJournalSave()
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(Theme.font(size: 12))
                .foregroundStyle(Theme.secondaryInk)
                .fixedSize()
            }
        }
        .padding(16)
        .frame(width: 296)
        .background(Theme.canvas)
    }

    private func openFullDay() {
        store.goToToday()
        store.selectedSection = .daily
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
