import SwiftUI
import WhisperCore

struct SendView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(SentStore.self) private var sent
    @State private var model = SendViewModel()
    @FocusState private var editorFocused: Bool
    @State private var keyboardUp = false

    var body: some View {
        Screen {
            VStack(spacing: Theme.Spacing.loose) {
                switch model.phase {
                case .created(let link):
                    LinkResultView(
                        link: link,
                        expiration: model.expiration,
                        selfDestruct: model.selfDestruct,
                        sentSecret: model.lastSent,
                        onCreateAnother: { withAnimation(.spring(response: 0.4)) { model.reset() } }
                    )
                    .transition(
                        .asymmetric(
                            insertion: .scale(scale: 0.94).combined(with: .opacity),
                            removal: .opacity
                        ))
                case .composing, .sealing:
                    composer
                        .transition(.opacity)
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: model.phase)
        // "Your link is ready" has its own buttons and banner, so the bar steps aside there;
        // while typing it hides too, so it never stacks on the keyboard's Done.
        // Invisible rather than removed, or the ad would reload each time the keyboard closes.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !model.phase.isCreated {
                bottomBar
                    .opacity(keyboardUp ? 0 : 1)
                    .allowsHitTesting(!keyboardUp)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
    }

    // MARK: - Composer

    private var composer: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.loose) {
            header

            VStack(alignment: .leading, spacing: Theme.Spacing.snug) {
                ModeSwitch(
                    options: SendViewModel.Mode.allCases, selection: $model.mode, title: \.rawValue)
                switch model.mode {
                case .freeForm:
                    secretEditor
                    if model.secret.isEmpty {
                        PasteSuggestion { model.secret = $0 }
                    }
                case .multipleValues: MultipleValuesEditor(model: model)
                }
                if model.isOverLimit {
                    Text("\(model.byteCount.formatted()) bytes — the limit is 64 KB")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.error)
                }
            }

            optionsCard
        }
    }

    /// The Create button, pinned above the tab bar so it never needs a scroll,
    /// with the ad strip under it, a clear gap apart.
    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.normal) {
            // Next to the button that failed: in the scroll view it could sit out of sight.
            if let message = model.errorMessage {
                Banner(kind: .error, message: message)
                    .padding(.horizontal, Theme.Spacing.normal)
            }
            // Hidden one by one: hiding the bar as a whole merges it with the button.
            createButton
                .accessibilityHidden(keyboardUp)
                .padding(.horizontal, Theme.Spacing.normal)
            AdBanner(unit: AdUnits.sendTab)
                .accessibilityHidden(keyboardUp)
        }
        .padding(.top, Theme.Spacing.snug)
        // Flush against the tab bar, iOS stretches the button's VoiceOver area over the tabs.
        .padding(.bottom, Theme.Spacing.tight)
        .background(.ultraThinMaterial)
    }

    private var header: some View {
        VStack(spacing: Theme.Spacing.tight) {
            GlassBadge(size: 60) {
                BrandMark(size: 34)
            }
            .accessibilityHidden(true)
            Text("Whisper")
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.5)
                .foregroundStyle(Theme.textPrimary)
            Text("Built to Disappear.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.textMuted)
        }
        .frame(maxWidth: .infinity)
    }

    private var secretEditor: some View {
        ZStack(alignment: .topLeading) {
            if model.secret.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("What do you want to share?")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Text("A password, a Wi-Fi code, a private note…")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textMuted)
                }
                .padding(.horizontal, Theme.Spacing.normal)
                .padding(.vertical, Theme.Spacing.normal + 2)
                .allowsHitTesting(false)
            }

            TextEditor(text: $model.secret)
                .font(.system(size: 17))
                .foregroundStyle(Theme.textPrimary)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, Theme.Spacing.snug)
                .padding(.vertical, Theme.Spacing.snug)
                .frame(minHeight: 128)
                .focused($editorFocused)
                .accessibilityIdentifier("secret-editor")
        }
        .background(Theme.input.opacity(0.85))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(
                    model.isOverLimit
                        ? Theme.error
                        : (editorFocused ? Theme.borderFocus : Theme.border),
                    lineWidth: editorFocused || model.isOverLimit ? 2 : 1
                )
        )
        .shadow(color: Theme.violet.opacity(editorFocused ? 0.25 : 0), radius: 12)
        .animation(.easeOut(duration: 0.15), value: editorFocused)
    }

    private var optionsCard: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Spacing.snug) {
                optionLabel("Disappears after", symbol: "hourglass")
                ExpirationPicker(selection: $model.expiration, customDate: model.customDate)

                if model.isCustomExpiration {
                    DatePicker(
                        "Delete on",
                        selection: $model.customDate,
                        in: Date().addingTimeInterval(60)...Date().addingTimeInterval(SecretExpiration.maximum),
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.textPrimary)
                    .tint(Theme.accent)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(Theme.Spacing.normal)

            Divider().overlay(Theme.border)

            Toggle(isOn: $model.selfDestruct) {
                optionLabel("Opens only once", symbol: "flame.fill", tint: Theme.warning)
            }
            .tint(Theme.accent)
            .padding(Theme.Spacing.normal)
        }
        .glassPanel()
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: model.isCustomExpiration)
    }

    /// An option's title, led by a small tinted icon so each row says what it
    /// does at a glance.
    private func optionLabel(_ title: String, symbol: String, tint: Color = Theme.accent) -> some View {
        HStack(spacing: Theme.Spacing.snug) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(
                    tint.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                )
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
        }
    }

    private var createButton: some View {
        Button {
            dismissKeyboard()
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            Task { await model.create(using: settings, sent: sent) }
        } label: {
            if model.phase == .sealing {
                HStack(spacing: Theme.Spacing.tight) {
                    ProgressView().tint(Theme.onBrand)
                    Text("Encrypting…")
                }
            } else {
                Label("Create secret link", systemImage: "link")
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!model.canCreate)
        .accessibilityIdentifier("create-button")
    }
}

/// The app icon's ribbon, in its violet-to-mint gradient with a soft glow.
struct BrandMark: View {
    var size: CGFloat

    var body: some View {
        Image("Mark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(Theme.markGradient)
            .shadow(color: Theme.violet.opacity(0.35), radius: size / 6)
    }
}
