import SwiftUI
import WhisperCore

/// The deliberate pause before a one-time secret is consumed.
///
/// On a phone this matters more than on the web: link previews, prefetching and
/// share-sheet handoff can all open a URL that the user only meant to look at.
/// Nothing here touches the consuming endpoint until the button is pressed.
struct ConfirmRevealView: View {
    let metadata: SecretMetadata?
    let isWorking: Bool
    let onReveal: () -> Void
    let onCancel: () -> Void

    /// `nil` when the server is too old to tell us, in which case the copy
    /// hedges rather than promising the secret will survive.
    private var burnsOnRead: Bool? { metadata?.selfDestruct }

    var body: some View {
        if isWorking {
            OpeningSpinner()
        } else {
            confirm
        }
    }

    private var confirm: some View {
        VStack(spacing: Theme.Spacing.loose) {
            envelope

            VStack(spacing: Theme.Spacing.snug) {
                Text("You've got a secret")
                    .font(.system(size: 28, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(Theme.textPrimary)

                // Only the one-time case needs saying; a reusable secret has nothing to warn about.
                if burnsOnRead != false {
                    Chip(
                        text: burnsOnRead == true ? "Deleted once you open it" : "May be deleted once opened",
                        systemImage: "flame.fill", tint: Theme.warning)
                }
            }

            VStack(spacing: Theme.Spacing.snug) {
                Button(action: onReveal) {
                    Label(
                        "Open secret",
                        systemImage: BiometricGate.isAvailable ? "faceid" : "lock.open.fill"
                    )
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("reveal-button")

                Button("Not now", action: onCancel)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.top, Theme.Spacing.tight)
            }
        }
    }

    private var envelope: some View {
        GlassBadge(size: 96) {
            Image(systemName: "envelope.fill")
                .font(.system(size: 38, weight: .medium))
                .foregroundStyle(Theme.markGradient)
                .shadow(color: Theme.violet.opacity(0.35), radius: 8)
        }
        .padding(.top, Theme.Spacing.loose)
    }
}

/// Shown while the secret comes back from the server and is decrypted: a
/// brand-coloured ring circling the opening envelope.
private struct OpeningSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Theme.Spacing.loose) {
            ZStack {
                TimelineView(.animation(paused: reduceMotion)) { context in
                    let turn = context.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: 1) * 360
                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(
                            AngularGradient(
                                colors: [Theme.violet.opacity(0), Theme.violet, Theme.indigo, Theme.mint],
                                center: .center, startAngle: .degrees(0), endAngle: .degrees(260)),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(turn))
                }
                .frame(width: 124, height: 124)

                GlassBadge(size: 96) {
                    Image(systemName: "envelope.open.fill")
                        .font(.system(size: 38, weight: .medium))
                        .foregroundStyle(Theme.markGradient)
                        .shadow(color: Theme.violet.opacity(0.35), radius: 8)
                }
            }
            .padding(.top, Theme.Spacing.loose)

            Text("Opening your secret…")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("opening-spinner")
    }
}
