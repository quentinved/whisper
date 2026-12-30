import CoreImage.CIFilterBuiltins
import SwiftUI
import WhisperCore

/// Shown once a link exists. The link is the only copy of the key, so this
/// screen's job is to get it somewhere safe — without throwing a wall of
/// base64 at the user. The URL is there, one line, for anyone who wants it.
struct LinkResultView: View {
    let link: WhisperLink
    let expiration: SecretExpiration
    let selfDestruct: Bool
    /// Present when the server tracks delivery for this link.
    let sentSecret: SentSecret?
    let onCreateAnother: () -> Void

    @Environment(SentStore.self) private var sent
    @Environment(OpenedAlerts.self) private var alerts
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isSelectedTab) private var isSelectedTab
    /// Seen waiting on this screen, so an open is news even after a failed check in between.
    @State private var sawWaiting = false
    @Environment(\.openURL) private var openURL
    /// Lights the delivery card for a moment when the secret gets opened.
    @State private var justOpened = false
    @State private var didCopy = false
    @State private var showingQR = false
    @State private var sealScale: CGFloat = 0.6
    @State private var renaming: SentSecret?

    var body: some View {
        VStack(spacing: Theme.Spacing.loose) {
            VStack(spacing: Theme.Spacing.snug) {
                seal

                Text("Your link is ready")
                    .font(.system(size: 26, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: Theme.Spacing.tight) {
                    Chip(text: expiration.label, systemImage: "timer")
                    if selfDestruct {
                        Chip(text: "Opens once", systemImage: "flame.fill", tint: Theme.warning)
                    } else {
                        Chip(text: "Reusable", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
            }

            VStack(spacing: Theme.Spacing.snug) {
                linkLine

                Button {
                    Clipboard.copy(link.url.absoluteString)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    withAnimation(.spring(response: 0.3)) { didCopy = true }
                } label: {
                    Label(
                        didCopy ? "Copied" : "Copy link",
                        systemImage: didCopy ? "checkmark" : "doc.on.doc"
                    )
                    .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PrimaryButtonStyle())

                HStack(spacing: Theme.Spacing.snug) {
                    ShareLink(item: link.url) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Button {
                        showingQR = true
                    } label: {
                        Label("QR code", systemImage: "qrcode")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }

            deliveryCard

            Button(action: onCreateAnother) {
                Label("New secret", systemImage: "plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("new-secret")

            AdBanner(unit: AdUnits.linkReady)
        }
        .sheet(isPresented: $showingQR) {
            QRCodeSheet(url: link.url)
                .presentationDetents([.medium])
                .presentationBackground(.ultraThinMaterial)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { sealScale = 1 }
        }
    }

    private var seal: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 32, weight: .bold))
            .foregroundStyle(Theme.onBrand)
            .frame(width: 56, height: 56)
            .background(Theme.brandGradient, in: Circle())
            .shadow(color: Theme.violet.opacity(0.3), radius: 12)
            .scaleEffect(sealScale)
            .padding(.top, Theme.Spacing.tight)
    }

    /// The link itself, one quiet line above the buttons that send it: the key
    /// is in there, but no one needs to read it.
    private var linkLine: some View {
        HStack(spacing: Theme.Spacing.tight) {
            Image(systemName: "link")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text(link.url.absoluteString)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Theme.textMuted)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .accessibilityIdentifier("share-link")
        }
        .padding(.horizontal, Theme.Spacing.normal)
        .frame(maxWidth: .infinity, minHeight: 40)
        .glassPanel(cornerRadius: Theme.Radius.medium)
    }
}

extension LinkResultView {
    /// Watched live while this screen is up, and asked again whenever the app
    /// comes back to the foreground: typically right after the sender pasted
    /// the link somewhere.
    @ViewBuilder
    fileprivate var deliveryCard: some View {
        if let entry = sentSecret {
            // Live from the store, so naming it here shows up right away.
            let name = sent.entry(for: entry.token)?.name
            VStack(alignment: .leading, spacing: Theme.Spacing.snug) {
                HStack(spacing: Theme.Spacing.tight) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let name {
                            Text(name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                        }
                        DeliveryStatusLabel(status: sent.statuses[entry.token], selfDestruct: entry.selfDestruct)
                    }
                    Spacer(minLength: 0)
                    Button(name == nil ? "Add a name" : "Rename") {
                        renaming = sent.entry(for: entry.token) ?? entry
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHint("Only you see the name, on this iPhone")
                    .accessibilityIdentifier("rename-button")
                }
                if isWaiting(entry) {
                    alertRow
                }
            }
            .renameSentSecret($renaming)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground(padding: Theme.Spacing.snug)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                    .strokeBorder(Theme.mint.opacity(justOpened ? 0.9 : 0), lineWidth: 1.5)
            )
            .task(id: isSelectedTab && scenePhase == .active) {
                guard isSelectedTab, scenePhase == .active else { return }
                // Back from the Settings app, notifications may just have been allowed.
                await alerts.refreshPermission()
                await watch(entry)
            }
            .onChange(of: sent.statuses[entry.token]) { _, new in
                guard case .known(let status)? = new else { return }
                if status.state == .opened, sawWaiting { celebrateOpened() }
                sawWaiting = status.state == .waiting
            }
        }
    }

    /// One tap to be told later; nothing left to tap once it's on.
    @ViewBuilder
    fileprivate var alertRow: some View {
        if alerts.permission == .denied {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Label("Notifications are off. Turn them on in Settings", systemImage: "bell.slash")
            }
            .font(.system(size: 14, weight: .medium))
            .tint(Theme.accent)
        } else if alerts.isOn {
            Label("We'll let you know when it's opened", systemImage: "bell.fill")
                .font(.system(size: 14))
                .foregroundStyle(Theme.textMuted)
        } else {
            Button {
                Task { await alerts.turnOn() }
            } label: {
                Label("Tell me when it's opened", systemImage: "bell.badge")
            }
            .font(.system(size: 14, weight: .semibold))
            .tint(Theme.accent)
            .accessibilityIdentifier("notify-when-opened")
        }
    }

    fileprivate func isWaiting(_ entry: SentSecret) -> Bool {
        if case .known(let status)? = sent.statuses[entry.token] { return status.state == .waiting }
        return false
    }

    /// Every 10 seconds while this screen is in front, for up to 15 minutes:
    /// long enough to watch a friend open it, short of polling forever.
    fileprivate func watch(_ entry: SentSecret) async {
        for _ in 0..<90 {
            await sent.refresh(entry)
            switch sent.statuses[entry.token] {
            case .none: return
            case .known(let status) where status.state != .waiting: return
            default: break
            }
            do { try await Task.sleep(for: .seconds(10)) } catch { return }
        }
    }

    fileprivate func celebrateOpened() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        AccessibilityNotification.Announcement("Your secret was just opened").post()
        withAnimation(.easeOut(duration: 0.3)) { justOpened = true }
        withAnimation(.easeIn(duration: 1.2).delay(1.8)) { justOpened = false }
    }
}

/// The link as a QR code, for handing a secret to someone in the room.
private struct QRCodeSheet: View {
    let url: URL

    var body: some View {
        VStack(spacing: Theme.Spacing.normal) {
            Text("Scan to open")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.textPrimary)

            if let image = Self.qrCode(for: url.absoluteString) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 220, height: 220)
                    .padding(Theme.Spacing.normal)
                    .background(.white, in: RoundedRectangle(cornerRadius: Theme.Radius.large))
                    .accessibilityLabel("QR code of the secret link")
            }

            Text("Only scan it where you trust who's looking.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(Theme.Spacing.loose)
    }

    static func qrCode(for text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
            let cgImage = CIContext().createCGImage(output, from: output.extent)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
