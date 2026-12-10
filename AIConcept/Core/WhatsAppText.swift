import Foundation

/// Pre-filled WhatsApp messages, in the language the app is showing.
enum WhatsAppText {
    private enum Language { case chinese, english, malay }

    private static var language: Language {
        let stored = UserDefaults.standard.string(forKey: AppLanguage.storageKey) ?? AppLanguage.chinese.rawValue
        let code = stored == AppLanguage.system.rawValue ? (Locale.preferredLanguages.first ?? "en") : stored
        if code.hasPrefix("zh") { return .chinese }
        if code.hasPrefix("ms") { return .malay }
        return .english
    }

    /// 我想了解"BFC 1"
    static func inquire(plate: String) -> String {
        switch language {
        case .chinese: "我想了解\"\(plate)\""
        case .english: "I'd like to know about \"\(plate)\""
        case .malay: "Saya ingin tahu tentang \"\(plate)\""
        }
    }

    /// Sell / consign / keep requests with the expected price.
    static func request(_ kind: ApplicationKind, plate: String, price: Int) -> String {
        let amount = price.ringgit
        switch (kind, language) {
        case (.sell, .chinese): return "我想出售\"\(plate)\"预期价格\"\(amount)\""
        case (.sell, .english): return "I want to sell \"\(plate)\", expected price \"\(amount)\""
        case (.sell, .malay): return "Saya ingin menjual \"\(plate)\", harga dijangka \"\(amount)\""
        case (.consign, .chinese): return "我想寄卖\"\(plate)\"预期价格\"\(amount)\""
        case (.consign, .english): return "I want to consign \"\(plate)\", expected price \"\(amount)\""
        case (.consign, .malay): return "Saya ingin konsain \"\(plate)\", harga dijangka \"\(amount)\""
        case (.keep, .chinese): return "我想了解保管\"\(plate)\" 预期价格\"\(amount)\""
        case (.keep, .english): return "I'd like to know about keeping \"\(plate)\", expected price \"\(amount)\""
        case (.keep, .malay): return "Saya ingin tahu tentang simpan plat \"\(plate)\", harga dijangka \"\(amount)\""
        default: return inquire(plate: plate)
        }
    }
}
