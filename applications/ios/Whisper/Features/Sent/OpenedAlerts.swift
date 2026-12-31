import BackgroundTasks
import Foundation
import OSLog
import UIKit
import UserNotifications
import WhisperCore

private let log = Logger(subsystem: "com.quentinvedrenne.whisper", category: "OpenedAlerts")

/// "Tell me when it's opened."
///
/// While "Your link is ready" is on screen, that screen watches the status
/// itself. Once the app is in the background, iOS wakes it now and then (at
/// a time iOS picks) to ask about the secrets still waiting, and a local
/// notification goes up for each one that was opened. No push server is
/// involved: the app only reads the same status endpoint the Sent tab reads.
@MainActor
@Observable
final class OpenedAlerts {
    /// Listed under `BGTaskSchedulerPermittedIdentifiers` in Info.plist.
    static let taskIdentifier = "com.quentinvedrenne.whisper.delivery-check"
    private static let wantedKey = "notify_when_opened"

    enum Permission: Equatable {
        case notAsked
        case allowed
        case denied
    }

    /// The sender asked for these alerts.
    private(set) var wanted: Bool
    private(set) var permission: Permission = .notAsked
    /// Set when someone taps one of these notifications: the app opens on Sent.
    var tappedNotification = false

    /// Wanted, and iOS still lets them through.
    var isOn: Bool { wanted && permission != .denied }

    private let defaults: UserDefaults
    private let router = NotificationRouter()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        wanted = defaults.bool(forKey: Self.wantedKey)
        router.onTap = { [weak self] in self?.tappedNotification = true }
        // Set before launch finishes, so a tap that launched the app still lands.
        UNUserNotificationCenter.current().delegate = router
    }

    /// Asks iOS the first time; afterwards iOS answers on its own.
    func turnOn() async {
        let granted =
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        await refreshPermission()
        wanted = granted
        defaults.set(granted, forKey: Self.wantedKey)
        if granted { Self.scheduleCheckIfNeeded(defaults: defaults) }
    }

    func turnOff() {
        wanted = false
        defaults.set(false, forKey: Self.wantedKey)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.taskIdentifier)
    }

    /// Notifications can be switched off in the Settings app at any time.
    func refreshPermission() async {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: permission = .allowed
        case .denied: permission = .denied
        case .notDetermined: permission = .notAsked
        @unknown default: permission = .notAsked
        }
    }

    // MARK: Background

    /// Asks iOS for a wake-up, but only when there is something to check.
    static func scheduleCheckIfNeeded(defaults: UserDefaults = .standard) {
        guard defaults.bool(forKey: wantedKey), !SentStore(defaults: defaults).awaitingOutcome().isEmpty else {
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        // iOS decides when it really runs, usually later than this.
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            log.error("Background check not scheduled: \(String(describing: error), privacy: .public)")
        }
    }

    /// One background pass: each secret still waiting is asked about once, and
    /// each one opened since gets its notification. Returning ends the task.
    static func checkInBackground(
        defaults: UserDefaults = .standard, dependencies: Dependencies = .live
    ) async {
        guard defaults.bool(forKey: wantedKey) else { return }
        let store = SentStore(defaults: defaults, dependencies: dependencies)
        // All at once: iOS gives this about 30 seconds, and one server that
        // doesn't answer must not hold up the others.
        await withTaskGroup(of: Void.self) { group in
            for entry in store.awaitingOutcome() {
                group.addTask { @MainActor in
                    await store.refresh(entry)
                    if case .known(let status) = store.statuses[entry.token], status.state == .opened {
                        await announce(entry)
                    }
                }
            }
        }
        scheduleCheckIfNeeded(defaults: defaults)
    }

    private static func announce(_ entry: SentSecret) async {
        let content = UNMutableNotificationContent()
        content.title = entry.name.map { "“\($0)” was opened" } ?? "Your secret was opened"
        content.body =
            entry.selfDestruct
            ? "It's been read and deleted. Nobody else can open it now."
            : "It's been read. The link keeps working until it expires."
        content.sound = .default
        content.threadIdentifier = "opened"
        let request = UNNotificationRequest(identifier: entry.token.rawValue, content: content, trigger: nil)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            log.error("Notification not posted: \(String(describing: error), privacy: .public)")
        }
    }
}

/// Shows these notifications even while Whisper is open, and sends a tap to
/// the Sent tab. Held strongly by `OpenedAlerts`, because the notification
/// center keeps only a weak reference to its delegate.
private final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    var onTap: @MainActor () -> Void = {}

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    /// Not the `async` form: that one answers UIKit from a background thread,
    /// which crashes the app on the tap.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async { [onTap] in
            onTap()
            completionHandler()
        }
    }
}
