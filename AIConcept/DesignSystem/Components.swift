import SwiftUI

// MARK: - Surfaces

extension View {
    /// Rounded card on the secondary background (light grey on white, dark grey on black).
    func card(padding: CGFloat = 16, radius: CGFloat = 22) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// Plain white / black screen background.
    func screenBackground() -> some View {
        background(Color(.systemBackground).ignoresSafeArea())
    }

    /// Lists & forms on the plain background with card-coloured rows.
    func premiumList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Color(.systemBackground).ignoresSafeArea())
    }

    /// Row background matching `card()`; apply to a `Section`.
    func premiumRows() -> some View {
        listRowBackground(Color(.secondarySystemBackground))
    }

    /// Bottom action bar for detail screens.
    /// On iOS 26 this uses `safeAreaBar`, so the system scroll-edge effect sits behind
    /// the button instead of washing it out.
    @ViewBuilder
    func bottomBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .bottom, spacing: 0) {
                content()
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                content()
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(.bar)
            }
        }
    }
}

// MARK: - Small pieces

struct StatusPill: View {
    let title: LocalizedStringKey
    let tint: Color

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(tint)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

struct SectionHeader: View {
    let title: LocalizedStringKey
    var actionTitle: LocalizedStringKey = "See All"
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
            Spacer()
            if let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold))
                    }
                }
                .buttonStyle(.capsule(.secondary, fullWidth: false, compact: true))
            }
        }
    }
}

struct StatTile: View {
    let title: LocalizedStringKey
    let value: String
    let symbol: String
    var footnote: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 34, height: 34)
                .background(Color(.systemBackground), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: value)
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                Text(title)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let footnote {
                    Text(footnote).font(.caption2).foregroundStyle(.tertiary)
                }
            }
        }
        .card()
    }
}

struct AvatarView: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        Text(verbatim: name.initials)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(Color(.systemBackground))
            .frame(width: size, height: size)
            .background(Color.primary, in: Circle())
    }
}

/// Icon in a circle, used in list rows.
struct SymbolCircle: View {
    let symbol: String
    var size: CGFloat = 40
    var tint: Color = .primary

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Color(.tertiarySystemFill), in: Circle())
    }
}

struct InfoRow: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(verbatim: value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }
}

/// Shown where an action needs an account.
struct SignInPrompt: View {
    @Environment(AppStore.self) private var store
    var message: LocalizedStringKey = "Sign in to bid on plates and track your applications."

    var body: some View {
        ContentUnavailableView {
            Label("Not Signed In", systemImage: "person.crop.circle")
        } description: {
            Text(message)
        } actions: {
            Button("Sign In") { store.isShowingSignIn = true }
                .buttonStyle(.capsule(fullWidth: false))
        }
    }
}

/// Capsule-shaped text field.
struct CapsuleField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var symbol: String
    var isSecure = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: 20)
            Group {
                if isSecure {
                    SecureField(title, text: $text)
                } else {
                    TextField(title, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }
}
