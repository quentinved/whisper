import SwiftUI

extension EnvironmentValues {
    /// Whether the tab holding this view is the one on screen. A tab once
    /// visited stays alive behind the others, still hearing `scenePhase`.
    @Entry var isSelectedTab = true
}

struct RootView: View {
    enum Tab: Hashable {
        case send
        case sent
        case receive
        case settings
    }

    @State private var settings = AppSettings()
    @State private var sent = SentStore()
    @State private var receiveModel = ReceiveViewModel()
    @State private var ads = AdsConsent()
    @State private var tab: Tab = .send
    @Environment(OpenedAlerts.self) private var alerts
    @AppStorage(OnboardingView.pendingKey) private var onboardingPending = true
    /// Still on screen, its closing animation included.
    @State private var tourShowing = false

    /// Google's form waits for the tour to be gone, so it never lands on
    /// someone's first look at the app, and never covers a secret being opened.
    private var mayAskAdConsent: Bool { !onboardingPending && !tourShowing && tab != .receive }

    var body: some View {
        TabView(selection: $tab) {
            SendView()
                .environment(\.isSelectedTab, tab == .send)
                .tabItem { Label("Send", systemImage: "paperplane.fill") }
                .tag(Tab.send)

            SentView()
                .environment(\.isSelectedTab, tab == .sent)
                .tabItem { Label("Sent", systemImage: "tray.full.fill") }
                .tag(Tab.sent)

            ReceiveView(model: receiveModel)
                .tabItem { Label("Open", systemImage: "envelope.open.fill") }
                .tag(Tab.receive)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(Tab.settings)
        }
        .tint(Theme.accent)
        .background(KeyboardDismissal())
        .environment(settings)
        .environment(sent)
        .environment(ads)
        .fullScreenCover(isPresented: $onboardingPending, onDismiss: { tourShowing = false }) {
            OnboardingView { onboardingPending = false }
                .onAppear { tourShowing = true }
        }
        .task(id: mayAskAdConsent) {
            if mayAskAdConsent { await ads.gather() }
        }
        // A tap on "Your secret was opened" lands where the sender can see it.
        // `initial`: a tap that launched the app is recorded before this view exists.
        .onChange(of: alerts.tappedNotification, initial: true) { _, tapped in
            guard tapped else { return }
            alerts.tappedNotification = false
            onboardingPending = false
            tab = .sent
        }
        .onOpenURL { url in
            // A link opened from Messages, Mail or a QR code lands here. It is
            // only inspected — never consumed — so an accidental tap cannot
            // burn a one-time secret. Someone arriving with a link came for
            // that secret, so the tour steps aside.
            onboardingPending = false
            tab = .receive
            receiveModel.pasted = url.absoluteString
            Task { await receiveModel.inspect(url.absoluteString, using: settings) }
        }
    }
}
