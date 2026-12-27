import SwiftUI

struct ContentView: View {
    @Bindable var store: PlannerStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            if store.needsOnboarding {
                OnboardingView(store: store)
            } else {
                mainWorkspace
            }
        }
        .font(Theme.font(size: 13))
        .frame(minWidth: 940, minHeight: 620)
        .background(Theme.canvas)
    }

    private var mainWorkspace: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().opacity(0.65)
            ZStack(alignment: .bottomTrailing) {
                detailView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let toast = store.statusToast {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.accent)
                        Text(toast)
                            .font(Theme.font(size: 12, weight: .medium))
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(Theme.surface)
                            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    )
                    .overlay(Capsule().strokeBorder(Theme.hairline))
                    .padding(18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.2), value: store.statusToast)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            // App wordmark
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .fill(Theme.accent)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .fill(.white.opacity(0.92))
                            .frame(width: 7.5, height: 7.5)
                    )
                Text("Daymark")
                    .font(Theme.font(size: 15.5, weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 24)

            // Primary navigation
            VStack(spacing: 5) {
                ForEach(SidebarSection.allCases.filter { store.config.uiPreferences.isSectionVisible($0) }) { section in
                    let selected = store.selectedSection == section
                    Button {
                        store.selectedSection = section
                    } label: {
                        HStack(spacing: 11) {
                            Image(
                                systemName: section == .finances
                                    ? store.financeSettings.currency.sidebarSystemImage
                                    : section.systemImage
                            )
                                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Theme.accent : Theme.secondaryInk)
                                .frame(width: 19)
                            Text(section.title)
                                .font(Theme.font(size: 13.5, weight: selected ? .medium : .regular))
                                .foregroundStyle(selected ? Theme.ink : Theme.secondaryInk)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(selected ? Theme.accentSoft : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)

            if store.config.uiPreferences.showSidebarCalendar {
                Divider()
                    .opacity(0.35)
                    .padding(.horizontal, 18)

                // Sidebar calendar (defaults to full month, switchable to week)
                SidebarCalendarView(store: store)
            }

            Spacer()

            // Quiet profile & save footer
            VStack(alignment: .leading, spacing: 10) {
                if !store.profile.name.isEmpty {
                    Button {
                        openSettingsWindow()
                    } label: {
                        HStack(spacing: 9) {
                            profileAvatarView
                            VStack(alignment: .leading, spacing: 1) {
                                Text(store.profile.name)
                                    .font(Theme.font(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text("Offline Profile")
                                    .font(Theme.font(size: 10))
                                    .foregroundStyle(Theme.tertiaryInk)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                if store.lastErrorMessage != nil {
                    Button {
                        openSettingsWindow()
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(.red).frame(width: 6, height: 6)
                            Text("Couldn't save changes")
                                .font(Theme.font(size: 11))
                                .foregroundStyle(.red)
                        }
                    }
                    .buttonStyle(.plain)
                } else if let saved = store.lastSavedAt {
                    Button {
                        openSettingsWindow()
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Theme.accent.opacity(0.8))
                                .frame(width: 5.5, height: 5.5)
                            Text("Saved \(saved.formatted(date: .omitted, time: .shortened))")
                                .font(Theme.font(size: 10.5))
                                .foregroundStyle(Theme.tertiaryInk)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 20)
        }
        .frame(width: 232)
        .background(Theme.sidebar)
    }

    @ViewBuilder
    private var profileAvatarView: some View {
        if let url = store.profileAvatarURL, let img = NSImage(contentsOf: url) {
            Image(nsImage: img)
                .resizable()
                .scaledToFill()
                .frame(width: 28, height: 28)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.8))
        } else {
            Circle()
                .fill(Theme.accentSoft)
                .frame(width: 28, height: 28)
                .overlay(
                    Text(store.profile.initials)
                        .font(Theme.font(size: 10.5, weight: .bold))
                        .foregroundStyle(Theme.accent)
                )
        }
    }

    @ViewBuilder
    private var detailView: some View {
        let active = store.config.uiPreferences.isSectionVisible(store.selectedSection)
            ? store.selectedSection
            : .daily
        switch active {
        case .daily:
            DailyView(store: store)
        case .goals:
            QuarterlyGoalsView(store: store)
        case .habits:
            HabitsRoutinesView(store: store)
        case .finances:
            FinancesView(store: store)
        case .reading:
            ReadingListView(store: store)
        case .study:
            StudyPlannerView(store: store)
        case .social:
            SocialMediaView(store: store)
        case .notes:
            NotesView(store: store)
        case .reminders:
            RemindersView(store: store)
        }
    }

    private func openSettingsWindow() {
        openWindow(id: "settings")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
