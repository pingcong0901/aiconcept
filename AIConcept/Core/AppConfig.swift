import Foundation

enum AppConfig {
    static let brandName = "AIConcept"
    /// Business WhatsApp number in international format without "+".
    static let whatsappNumber = "60123456789"
    static let supportEmail = "hello@aiconcept.my"
    static let listingFee = 30

    /// Seller details printed on invoices (Malaysian e-invoice fields). Replace with the real company records.
    enum Company {
        static let name = "AI Concept Auto Sdn. Bhd."
        static let registrationNumber = "202601001234"
        static let tin = "C1234567890"
        /// Leave nil when not SST-registered; tax is then 0.
        static let sstNumber: String? = nil
        static let sstRate = 0.0
        static let address = "Business Address, Malaysia"
        static let phone = "+60 12-345 6789"
        static let email = "company@email.com"
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    /// wa.me link. Malaysian local numbers ("012…") are converted to "6012…".
    static func whatsappURL(phone: String = whatsappNumber, message: String = "") -> URL? {
        var digits = phone.digitsOnly
        if digits.hasPrefix("0") { digits = "6" + digits }
        var components = URLComponents(string: "https://wa.me/\(digits)")
        if !message.isEmpty {
            components?.queryItems = [URLQueryItem(name: "text", value: message)]
        }
        return components?.url
    }

    static func phoneURL(_ phone: String) -> URL? {
        URL(string: "tel://\(phone.digitsOnly)")
    }

    static func mailURL(_ email: String) -> URL? {
        URL(string: "mailto:\(email)")
    }
}
