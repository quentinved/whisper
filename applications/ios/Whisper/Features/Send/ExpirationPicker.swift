import SwiftUI
import WhisperCore

/// How long a secret lives, as a row of picture tiles instead of a menu, so
/// the choice reads at a glance: a timer, a clock, a day, a week, or a date of
/// your own. The chosen tile wears the brand gradient, like `ModeSwitch`.
struct ExpirationPicker: View {
    @Binding var selection: SecretExpiration
    let customDate: Date

    @Namespace private var highlight

    private var options: [SecretExpiration] { SecretExpiration.presets + [.custom(customDate)] }

    var body: some View {
        HStack(spacing: Theme.Spacing.tight) {
            ForEach(options, id: \.self) { tile($0) }
        }
    }

    private func isSelected(_ option: SecretExpiration) -> Bool {
        if case .custom = option, case .custom = selection { return true }
        return option == selection
    }

    private func tile(_ option: SecretExpiration) -> some View {
        let selected = isSelected(option)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)

        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selection = option }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: option.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(selected ? Theme.onBrand : Theme.accent)
                    // Symbols differ in height; a fixed box keeps the labels on one line.
                    .frame(height: 24)
                Text(option.tileTitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(selected ? Theme.onBrand : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background {
                if selected {
                    shape
                        .fill(Theme.brandGradient)
                        .shadow(color: Theme.violet.opacity(0.35), radius: 8)
                        .matchedGeometryEffect(id: "tile", in: highlight)
                } else {
                    shape.fill(Theme.input.opacity(0.6))
                }
            }
            .overlay(shape.stroke(Theme.border, lineWidth: selected ? 0 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.accessibilityTitle)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension SecretExpiration {
    fileprivate var tileTitle: String {
        switch self {
        case .fiveMinutes: return "5 min"
        case .oneHour: return "1 hour"
        case .oneDay: return "1 day"
        case .sevenDays: return "1 week"
        case .custom: return "Custom"
        }
    }

    fileprivate var symbol: String {
        switch self {
        case .fiveMinutes: return "timer"
        case .oneHour: return "clock"
        case .oneDay: return "sun.max"
        case .sevenDays: return "calendar"
        case .custom: return "calendar.badge.plus"
        }
    }

    fileprivate var accessibilityTitle: String {
        if case .custom = self { return "Pick a date" }
        return label
    }
}
