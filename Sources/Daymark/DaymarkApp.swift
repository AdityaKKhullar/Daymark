import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.registerFonts()
        NotificationManager.shared.configure()
        let savedAppearance = UserDefaults.standard.string(forKey: "Daymark.appearance") ?? "system"
        Theme.applyAppearance(mode: savedAppearance)
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct DaymarkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = PlannerStore()
    @AppStorage("Daymark.appearance") private var appearanceMode: String = "system"

    init() {
        Theme.registerFonts()
    }

    private var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup("Daymark", id: "main") {
            ContentView(store: store)
                .preferredColorScheme(preferredColorScheme)
                .onAppear {
                    Theme.applyAppearance(mode: appearanceMode)
                    let activeStore = store
                    appDelegate.onTerminate = {
                        MainActor.assumeIsolated {
                            activeStore.flushPendingJournalSave()
                        }
                    }
                }
                .onChange(of: appearanceMode) { _, newMode in
                    Theme.applyAppearance(mode: newMode)
                }
        }
        .defaultSize(width: 1220, height: 820)
        .windowResizability(.contentMinSize)
        .commands {
            AboutMenuCommands()

            CommandGroup(replacing: .newItem) {}

            CommandMenu("Navigate") {
                Button("Today") {
                    store.selectedSection = .daily
                }
                .keyboardShortcut("1", modifiers: .command)

                if store.config.uiPreferences.isSectionVisible(.goals) {
                    Button("Quarterly Goals") {
                        store.selectedSection = .goals
                    }
                    .keyboardShortcut("2", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.habits) {
                    Button("Habits & Routines") {
                        store.selectedSection = .habits
                    }
                    .keyboardShortcut("3", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.finances) {
                    Button("Finances") {
                        store.selectedSection = .finances
                    }
                    .keyboardShortcut("4", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.reading) {
                    Button("Reading List") {
                        store.selectedSection = .reading
                    }
                    .keyboardShortcut("5", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.study) {
                    Button("Study Planner") {
                        store.selectedSection = .study
                    }
                    .keyboardShortcut("6", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.social) {
                    Button("Social Media") {
                        store.selectedSection = .social
                    }
                    .keyboardShortcut("7", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.notes) {
                    Button("Notes") {
                        store.selectedSection = .notes
                    }
                    .keyboardShortcut("8", modifiers: .command)
                }

                if store.config.uiPreferences.isSectionVisible(.reminders) {
                    Button("Reminders") {
                        store.selectedSection = .reminders
                    }
                    .keyboardShortcut("9", modifiers: .command)
                }

                Divider()

                Button("Previous Day") {
                    store.shiftDay(by: -1)
                    store.selectedSection = .daily
                }
                .keyboardShortcut("[", modifiers: .command)

                Button("Next Day") {
                    store.shiftDay(by: 1)
                    store.selectedSection = .daily
                }
                .keyboardShortcut("]", modifiers: .command)

                Button("Jump to Today") {
                    store.goToToday()
                    store.selectedSection = .daily
                }
                .keyboardShortcut("t", modifiers: .command)

                Divider()

                Button("Insert Journal Timestamp") {
                    store.selectedSection = .daily
                    store.insertTimestampInJournal(for: store.selectedDate)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Divider()

                Button("Refresh") {
                    store.reloadFromDisk()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }

        Window("Settings", id: "settings") {
            SettingsView(store: store)
                .preferredColorScheme(preferredColorScheme)
                .font(Theme.font(size: 13))
                .frame(minWidth: 780, idealWidth: 940, minHeight: 560, idealHeight: 700)
        }
        .defaultSize(width: 940, height: 700)

        Window("About Daymark", id: "about") {
            AboutView()
                .preferredColorScheme(preferredColorScheme)
        }
        .windowResizability(.contentSize)

        Window("End User License Agreement", id: "eula") {
            EULAWindowView()
                .preferredColorScheme(preferredColorScheme)
        }
        .defaultSize(width: 660, height: 580)

        MenuBarExtra("Daymark", systemImage: "checklist") {
            MenuBarView(store: store)
                .preferredColorScheme(preferredColorScheme)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct AboutMenuCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Daymark") {
                openWindow(id: "about")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
        }

        CommandGroup(replacing: .appSettings) {
            Button("Settings…") {
                openWindow(id: "settings")
                NSApplication.shared.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",", modifiers: .command)
        }
    }
}
