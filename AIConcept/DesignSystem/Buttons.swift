import SwiftUI

/// Capsule button. Primary = black on light / white on dark (inverted label).
struct CapsuleButtonStyle: ButtonStyle {
    enum Prominence {
        case primary, secondary, destructive
        /// Green, for approve.
        case success
        /// Blue, for Done.
        case accent
        /// For use on top of an inverted (`Color.primary`) surface.
        case inverted
    }

    var prominence: Prominence = .primary
    var fullWidth = true
    var compact = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(compact ? .subheadline.weight(.semibold) : .body.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, compact ? 14 : 22)
            .padding(.vertical, compact ? 8 : 15)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch prominence {
        case .primary: Color(.systemBackground)
        case .secondary: .primary
        case .destructive: .red
        case .success, .accent: .white
        case .inverted: .primary
        }
    }

    private var background: Color {
        switch prominence {
        case .primary: .primary
        case .secondary: Color(.tertiarySystemFill)
        case .destructive: Color.red.opacity(0.12)
        case .success: .green
        case .accent: .blue
        case .inverted: Color(.systemBackground)
        }
    }
}

extension ButtonStyle where Self == CapsuleButtonStyle {
    static var capsulePrimary: CapsuleButtonStyle { CapsuleButtonStyle() }
    static var capsuleSecondary: CapsuleButtonStyle { CapsuleButtonStyle(prominence: .secondary) }

    static func capsule(_ prominence: CapsuleButtonStyle.Prominence = .primary,
                        fullWidth: Bool = true, compact: Bool = false) -> CapsuleButtonStyle {
        CapsuleButtonStyle(prominence: prominence, fullWidth: fullWidth, compact: compact)
    }
}

/// Circular icon button.
struct CircleButtonStyle: ButtonStyle {
    var size: CGFloat = 40
    var prominent = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size * 0.4, weight: .semibold))
            .frame(width: size, height: size)
            .foregroundStyle(prominent ? Color(.systemBackground) : Color.primary)
            .background(prominent ? Color.primary : Color(.tertiarySystemFill), in: Circle())
            .contentShape(Circle())
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == CircleButtonStyle {
    static func circle(size: CGFloat = 40, prominent: Bool = false) -> CircleButtonStyle {
        CircleButtonStyle(size: size, prominent: prominent)
    }
}

/// Capsule filter chip (selected = filled).
struct ChipButton: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
                .background(isSelected ? Color.primary : Color(.tertiarySystemFill), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}

/// Round icon with caption underneath, used for quick actions.
struct QuickActionButton: View {
    let title: LocalizedStringKey
    let symbol: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 58, height: 58)
                    .foregroundStyle(prominent ? Color(.systemBackground) : Color.primary)
                    .background(prominent ? Color.primary : Color(.secondarySystemBackground), in: Circle())
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Subtle press feedback for custom tappable content.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
