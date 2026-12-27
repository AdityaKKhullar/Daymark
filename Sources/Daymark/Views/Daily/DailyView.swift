import SwiftUI

struct DailyView: View {
    @Bindable var store: PlannerStore

    private var prefs: UIPreferences { store.config.uiPreferences }

    private var hasLeftColumn: Bool {
        prefs.showDailyTodos || prefs.showDailyJournal
    }

    private var hasRightColumn: Bool {
        prefs.showDailyEvents
            || (prefs.showDailyWeeklyMaintenance && store.shouldShowWeeklyMaintenance(on: store.selectedDate))
            || prefs.showDailyRoutines
            || prefs.showDailyHabits
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                DailyHeaderView(store: store)

                if !hasLeftColumn && !hasRightColumn {
                    PlannerCard(padding: 36) {
                        VStack(spacing: 8) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 24, weight: .light))
                                .foregroundStyle(Theme.tertiaryInk)
                            Text("All sections on Today are hidden")
                                .font(Theme.font(size: 14, weight: .medium))
                                .foregroundStyle(Theme.ink)
                            Text("Turn panels back on in Settings under Customize.")
                                .font(Theme.font(size: 12.5))
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    HStack(alignment: .top, spacing: 24) {
                        // Left primary column: To-Do List + Logging Journal
                        if hasLeftColumn {
                            VStack(spacing: 22) {
                                if prefs.showDailyTodos {
                                    TodoSectionView(store: store)
                                }
                                if prefs.showDailyJournal {
                                    JournalSectionView(store: store)
                                }
                            }
                            .frame(minWidth: 380, maxWidth: .infinity)
                        }

                        // Right secondary column: Events + Weekly Maintenance (on scheduled day) + Routines + Habits
                        if hasRightColumn {
                            VStack(spacing: 22) {
                                if prefs.showDailyEvents {
                                    EventsSectionView(store: store)
                                }
                                if prefs.showDailyWeeklyMaintenance && store.shouldShowWeeklyMaintenance(on: store.selectedDate) {
                                    WeeklyMaintenanceSectionView(store: store)
                                }
                                if prefs.showDailyRoutines {
                                    RoutinesSectionView(store: store)
                                }
                                if prefs.showDailyHabits {
                                    HabitsSectionView(store: store)
                                }
                            }
                            .frame(width: hasLeftColumn ? 340 : nil)
                            .frame(maxWidth: hasLeftColumn ? 340 : .infinity)
                        }
                    }
                }
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 34)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(Theme.canvas)
    }
}
