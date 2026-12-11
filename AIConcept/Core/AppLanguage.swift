import SwiftUI

/// In-app language override. `.system` follows the device language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case chinese = "zh-Hans"
    case malay = "ms"

    static let storageKey = "appLanguage"

    var id: String { rawValue }

    /// `nil` means: do not override, let iOS pick the best localization.
    var locale: Locale? {
        self == .system ? nil : Locale(identifier: rawValue)
    }

    /// Language names are shown in their own language, like iOS Settings.
    @ViewBuilder var label: some View {
        switch self {
        case .system: Text("Follow System")
        case .english: Text(verbatim: "English")
        case .chinese: Text(verbatim: "中文")
        case .malay: Text(verbatim: "Bahasa Melayu")
        }
    }
}

private struct AppLocaleModifier: ViewModifier {
    let language: AppLanguage

    func body(content: Content) -> some View {
        if let locale = language.locale {
            content.environment(\.locale, locale)
        } else {
            content
        }
    }
}

extension View {
    func appLanguage(_ language: AppLanguage) -> some View {
        modifier(AppLocaleModifier(language: language))
    }
}

extension AppLanguage {
    /// The language chosen in the app (Chinese by default).
    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .chinese
    }

    /// Looks up a String Catalog key in the app's language, for text that leaves the UI (e.g. WhatsApp messages).
    static func localized(_ key: String) -> String {
        let language = current
        guard language != .system,
              let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else { return Bundle.main.localizedString(forKey: key, value: nil, table: nil) }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}
