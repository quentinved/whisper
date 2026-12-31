import SwiftUI

@main
struct WhisperApp: App {
    /// Created with the app, so the notification delegate is in place before
    /// a tap that launched the app is delivered.
    @State private var alerts = OpenedAlerts()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(alerts)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { OpenedAlerts.scheduleCheckIfNeeded() }
        }
        .backgroundTask(.appRefresh(OpenedAlerts.taskIdentifier)) {
            await OpenedAlerts.checkInBackground()
        }
    }
}
