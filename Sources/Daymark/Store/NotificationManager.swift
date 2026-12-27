import AppKit
import Foundation
import Observation
import SwiftUI
@preconcurrency import UserNotifications

@MainActor
@Observable
public final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    public static let shared = NotificationManager()

    nonisolated private static let identifierPrefix = "daymark.reminder."

    public var soundEnabled: Bool = true
    public var authorizationStatus: UNAuthorizationStatus = .notDetermined
    public var statusNote: String?

    private var cachedReminders: [CustomReminder] = []
    private var fallbackTimer: Timer?
    private var firedKeys: Set<String> = []
    private var activeBannerPanel: NSPanel?
    private var bannerDismissTask: Task<Void, Never>?

    /// Avoid calling `UNUserNotificationCenter.current()` in unit-test or bare CLI processes
    /// that don't run inside a proper `.app` bundle (which throws an ObjC exception).
    public var isSupportedEnvironment: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    private override init() {
        super.init()
    }

    public func configure() {
        guard isSupportedEnvironment else { return }
        UNUserNotificationCenter.current().delegate = self
        refreshAuthorizationStatus()
        startFallbackScheduler()
    }

    public func refreshAuthorizationStatus() {
        guard isSupportedEnvironment else { return }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let status = settings.authorizationStatus
            Task { @MainActor in
                self?.authorizationStatus = status
            }
        }
    }

    public func requestPermission(onComplete: (@MainActor (Bool) -> Void)? = nil) {
        guard isSupportedEnvironment else {
            onComplete?(false)
            return
        }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, error in
            Task { @MainActor in
                self?.refreshAuthorizationStatus()
                if let error {
                    self?.statusNote = "System notifications are currently unavailable. Daymark will show in-app reminder banners while it's open."
                    let _ = error
                } else {
                    self?.statusNote = granted ? nil : "System notifications are off. You can turn them on in System Settings or rely on Daymark's in-app banners while it's open."
                }
                onComplete?(granted)
            }
        }
    }

    public func syncAll(reminders: [CustomReminder], soundEnabled: Bool? = nil) {
        if let soundEnabled {
            self.soundEnabled = soundEnabled
        }
        let playSound = self.soundEnabled
        cachedReminders = reminders
        guard isSupportedEnvironment else { return }
        let center = UNUserNotificationCenter.current()
        let prefix = Self.identifierPrefix

        center.getPendingNotificationRequests { [weak self] requests in
            let toRemove = requests
                .map(\.identifier)
                .filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: toRemove)

            for reminder in reminders where reminder.isEnabled {
                let triggers = reminder.triggerDateComponents()
                for (index, dateComponents) in triggers.enumerated() {
                    let content = UNMutableNotificationContent()
                    content.title = reminder.title
                    let trimmedNotes = reminder.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                    content.body = trimmedNotes.isEmpty ? "Daymark Reminder" : trimmedNotes
                    content.sound = playSound ? .default : nil

                    let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
                    let identifier = "\(prefix)\(reminder.id.uuidString).\(index)"
                    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                    center.add(request) { error in
                        if let error {
                            let _ = error
                            Task { @MainActor in
                                self?.statusNote = "Couldn't schedule a system alert right now. In-app banners remain active."
                            }
                        }
                    }
                }
            }
        }
    }

    public func sendTestNotification() {
        guard isSupportedEnvironment else { return }

        if authorizationStatus == .authorized || authorizationStatus == .provisional {
            let content = UNMutableNotificationContent()
            content.title = "Daymark Reminder"
            content.body = "Recurring notifications are working."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.5, repeats: false)
            let req = UNNotificationRequest(
                identifier: "daymark.test.\(UUID().uuidString)",
                content: content,
                trigger: trigger
            )
            UNUserNotificationCenter.current().add(req) { [weak self] error in
                if let error {
                    Task { @MainActor in
                        self?.statusNote = "System alert failed (\(error.localizedDescription)). Showing in-app banner instead."
                        self?.showInAppBanner(
                            title: "Daymark Reminder",
                            body: "In-app reminder alerts are working while Daymark runs."
                        )
                    }
                }
            }
        } else {
            if authorizationStatus == .notDetermined {
                requestPermission { [weak self] granted in
                    if granted {
                        self?.sendTestNotification()
                    } else {
                        self?.showInAppBanner(
                            title: "Daymark Reminder",
                            body: "In-app reminder alerts are active while Daymark runs in the menu bar."
                        )
                    }
                }
            } else {
                showInAppBanner(
                    title: "Daymark Reminder",
                    body: "In-app reminder alerts are active while Daymark runs in the menu bar."
                )
            }
        }
    }

    public func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - In-App Fallback Scheduler (ensures reminders ALWAYS fire while running)

    private func startFallbackScheduler() {
        fallbackTimer?.invalidate()
        fallbackTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkFallbackReminders()
            }
        }
    }

    private func checkFallbackReminders() {
        // When native macOS notifications are authorized, UNUserNotificationCenter handles delivery.
        guard authorizationStatus != .authorized && authorizationStatus != .provisional else { return }

        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: now)
        guard let y = comps.year, let mo = comps.month, let d = comps.day,
              let h = comps.hour, let mi = comps.minute, let wd = comps.weekday else { return }

        for reminder in cachedReminders where reminder.isEnabled {
            guard reminder.hour == h && reminder.minute == mi else { continue }
            guard matchesRepeatRule(reminder, weekday: wd, dayOfMonth: d) else { continue }

            let fireKey = "\(reminder.id.uuidString)-\(y)-\(mo)-\(d)-\(h)-\(mi)"
            guard !firedKeys.contains(fireKey) else { continue }
            firedKeys.insert(fireKey)

            let body = reminder.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            showInAppBanner(
                title: reminder.title,
                body: body.isEmpty ? "Scheduled for \(reminder.formattedTime)" : body
            )
        }
    }

    private func matchesRepeatRule(_ reminder: CustomReminder, weekday: Int, dayOfMonth: Int) -> Bool {
        switch reminder.repeatRule {
        case .daily:
            return true
        case .weekdays:
            return (2...6).contains(weekday)
        case .weekends:
            return weekday == 1 || weekday == 7
        case .weekly:
            return reminder.weekday == weekday
        case .monthly:
            return reminder.dayOfMonth == dayOfMonth
        }
    }

    // MARK: - Crisp Floating Top-Right In-App Banner

    public func showInAppBanner(title: String, body: String) {
        bannerDismissTask?.cancel()
        activeBannerPanel?.close()

        if soundEnabled {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }

        let bannerView = InAppReminderBannerView(title: title, bodyText: body) { [weak self] in
            self?.activeBannerPanel?.close()
            self?.activeBannerPanel = nil
        }

        let hosting = NSHostingController(rootView: bannerView)
        let size = NSSize(width: 340, height: 84)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.contentViewController = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            let x = visible.maxX - size.width - 18
            let y = visible.maxY - size.height - 18
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        panel.orderFrontRegardless()
        activeBannerPanel = panel

        bannerDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(7))
            guard !Task.isCancelled else { return }
            self?.activeBannerPanel?.close()
            self?.activeBannerPanel = nil
        }
    }

    // Show crisp banner + sound even while Daymark is the active foreground app
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}

private struct InAppReminderBannerView: View {
    let title: String
    let bodyText: String
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.accentSoft)
                    .frame(width: 34, height: 34)
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(size: 13.5, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(bodyText)
                    .font(Theme.font(size: 11.5))
                    .foregroundStyle(Theme.secondaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryInk)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 340)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }
}
