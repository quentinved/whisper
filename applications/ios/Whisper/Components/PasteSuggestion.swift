import SwiftUI
import UIKit

/// A full-size Paste button shown under a field while the clipboard holds text,
/// as Messages and Notes suggest. It is the system `PasteButton`, so tapping it
/// pastes without the "Allow Paste" prompt; checking `hasStrings` never reads
/// the clipboard, so nothing triggers that prompt either.
struct PasteSuggestion: View {
    let onPaste: (String) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var available = UIPasteboard.general.hasStrings

    var body: some View {
        ZStack {
            if available {
                PasteButton(payloadType: String.self) { strings in
                    guard let text = strings.first else { return }
                    DispatchQueue.main.async { onPaste(text) }
                }
                .buttonBorderShape(.roundedRectangle(radius: Theme.Radius.medium))
                .controlSize(.large)
                .labelStyle(.titleAndIcon)
                .tint(Theme.accent)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIPasteboard.changedNotification)) { _ in
            refresh()
        }
    }

    private func refresh() {
        withAnimation(.easeOut(duration: 0.2)) { available = UIPasteboard.general.hasStrings }
    }
}
