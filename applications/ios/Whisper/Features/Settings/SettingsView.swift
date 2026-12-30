import SwiftUI

struct SettingsView: View {
    static let repository = URL(string: "https://github.com/quentinved/whisper")!
    /// Ours whatever server is set: it covers the app and its ads.
    private static let privacyPolicy = AppSettings.defaultServer.appendingPathComponent("privacy")

    @Environment(AppSettings.self) private var settings
    @AppStorage(OnboardingView.pendingKey) private var onboardingPending = true
    @Environment(AdsConsent.self) private var ads
    @Environment(OpenedAlerts.self) private var alerts
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var settings = settings

        NavigationStack {
            Form {
                Section {
                    Toggle("Ask for Face ID to open a secret", isOn: $settings.requireBiometrics)
                        .tint(Theme.accent)
                        .accessibilityIdentifier("biometrics-toggle")
                } header: {
                    Text("Privacy")
                } footer: {
                    Text(
                        BiometricGate.isAvailable
                            ? "Asks for Face ID or your passcode before showing a secret."
                            : "No Face ID or passcode is set up on this iPhone, so this does nothing."
                    )
                }

                Section {
                    Toggle(
                        "Tell me when a secret is opened",
                        isOn: Binding(
                            get: { alerts.isOn },
                            set: { on in
                                if on { Task { await alerts.turnOn() } } else { alerts.turnOff() }
                            })
                    )
                    .tint(Theme.accent)
                    .disabled(alerts.permission == .denied)
                    .accessibilityIdentifier("opened-alerts-toggle")
                    if alerts.permission == .denied {
                        Button("Allow notifications in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        .tint(Theme.accent)
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text(
                        alerts.permission == .denied
                            ? "Notifications are turned off for Whisper on this iPhone."
                            : "Whisper checks in the background now and then, so the alert can come a little after the secret was opened."
                    )
                }
                .task(id: scenePhase) {
                    if scenePhase == .active { await alerts.refreshPermission() }
                }

                // Only where the law requires a way back to the consent choices.
                if ads.offersPrivacyChoices {
                    Section {
                        Button {
                            Task { await ads.presentPrivacyChoices() }
                        } label: {
                            Label("Ad privacy choices", systemImage: "slider.horizontal.3")
                        }
                        .tint(Theme.accent)
                    } header: {
                        Text("Ads")
                    }
                }

                Section {
                    Link(destination: Self.repository) {
                        Label("View the code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    Link(destination: Self.repository.appendingPathComponent("issues")) {
                        Label("Report a bug or request a feature", systemImage: "ladybug")
                    }
                } header: {
                    Text("Open source")
                } footer: {
                    Text("Read exactly how your secrets are encrypted, or give the repo a ⭐️.")
                }
                .tint(Theme.accent)

                Section {
                    Button {
                        onboardingPending = true
                    } label: {
                        Label("Show the tutorial", systemImage: "questionmark.circle")
                    }
                    .tint(Theme.accent)
                    .accessibilityIdentifier("show-tutorial")
                    Link(destination: Self.privacyPolicy) {
                        Label("Privacy policy", systemImage: "hand.raised")
                    }
                    .tint(Theme.accent)
                    .accessibilityIdentifier("privacy-policy")
                    LabeledContent("Encryption", value: "AES-256-GCM")
                    LabeledContent("Key location", value: "The link, never the server")
                    LabeledContent("Version", value: Bundle.main.shortVersion)
                } header: {
                    Text("About")
                } footer: {
                    Text("Secrets are encrypted on this iPhone. The server only stores data it can't read. Links work across the app, the website, the CLI and Slack.\n\nA couple of small ads keep Whisper free. They never see your secrets, and there are never ads where a secret is opened.")
                }

                // Self-hosting is for the few, so it sits last instead of greeting everyone.
                Section {
                    TextField("https://whisper.example.com", text: $settings.serverURLString)
                        .font(.system(size: 15, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.done)
                        .accessibilityIdentifier("server-field")
                    if !settings.serverIsValid {
                        Text("Not a valid URL — falling back to the default server.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.error)
                    }
                    Button("Reset to default") {
                        settings.serverURLString = AppSettings.defaultServer.absoluteString
                    }
                    .foregroundStyle(Theme.textSecondary)
                } header: {
                    Text("Advanced · Server")
                } footer: {
                    Text("Only change this if you run your own Whisper server. Links you open always use the server they came from.")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background(AuroraBackground())
            .navigationTitle("Settings")
        }
    }
}

extension Bundle {
    var shortVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}
