import Foundation

/// The platform's legal documents, bundled in three languages (legal-en/zh/ms.json),
/// converted from the operator's compendium without omissions.
enum LegalDoc: String, CaseIterable, Identifiable, Hashable {
    case notes, terms, privacy, cookies, account, marketplace, buyer, seller, consign, auction, wallet, refund,
         deposit, agent, prize, keep, prohibited, complaints, risk, suspension, consent,
         appendixA, appendixB, appendixC, appendixD

    var id: String { rawValue }

    /// The numbered policies (1–20); the rest are notes and appendices.
    var isPolicy: Bool { ![.notes, .appendixA, .appendixB, .appendixC, .appendixD].contains(self) }

    /// Version of the bundled text; consents are recorded against it.
    static let version = "2026-12-11"
}

struct LegalBlock: Decodable, Hashable {
    /// h: sub-heading, p: paragraph, li: bullet, table
    let t: String
    let x: String?
    /// Text runs: [text, isBold]
    let s: [[LegalRun]]?
    let rows: [[String]]?

    enum LegalRun: Decodable, Hashable {
        case text(String), bold(Bool)
        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let value = try? container.decode(Bool.self) { self = .bold(value) } else { self = .text(try container.decode(String.self)) }
        }
    }

    /// (text, bold) pairs.
    var runs: [(String, Bool)] {
        (s ?? []).compactMap { pair in
            guard case let .text(text)? = pair.first else { return nil }
            if case let .bold(bold)? = pair.last { return (text, bold) }
            return (text, false)
        }
    }
}

struct LegalDocument: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let blocks: [LegalBlock]

    /// "1. Platform Terms and Conditions" → "Platform Terms and Conditions"
    var shortTitle: String {
        guard let range = title.range(of: #"^\d+\.\s*"#, options: .regularExpression) else { return title }
        return String(title[range.upperBound...])
    }
}

enum LegalLibrary {
    private struct File: Decodable { let documents: [LegalDocument] }
    private static var cache: [String: [String: LegalDocument]] = [:]

    /// zh / ms / en from the app's locale.
    static func languageCode(for locale: Locale) -> String {
        switch locale.language.languageCode?.identifier {
        case "zh": "zh"
        case "ms": "ms"
        default: "en"
        }
    }

    @MainActor
    static func document(_ doc: LegalDoc, locale: Locale) -> LegalDocument? {
        documents(locale: locale)[doc.rawValue]
    }

    @MainActor
    static func documents(locale: Locale) -> [String: LegalDocument] {
        let code = languageCode(for: locale)
        if let cached = cache[code] { return cached }
        guard let url = Bundle.main.url(forResource: "legal-\(code)", withExtension: "json")
                ?? Bundle.main.url(forResource: "legal-\(code)", withExtension: "json", subdirectory: "Resources/Legal"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data)
        else { return [:] }
        let map = Dictionary(file.documents.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        cache[code] = map
        return map
    }
}

/// One tick box: the documents it covers.
struct ConsentGroup: Identifiable, Hashable {
    let documents: [LegalDoc]
    var id: String { documents.map(\.rawValue).joined(separator: ",") }

    // Account-level consents (registration / first sign-in). Privacy is kept separate (policy 20.2).
    static let terms = ConsentGroup(documents: [.terms, .account, .prohibited, .complaints, .risk, .suspension, .consent])
    static let privacy = ConsentGroup(documents: [.privacy, .cookies])
    static let agentRules = ConsentGroup(documents: [.agent])
    static let operatorBoundaries = ConsentGroup(documents: [.appendixB])

    // Per feature.
    static let auction = ConsentGroup(documents: [.auction, .deposit])
    static let wallet = ConsentGroup(documents: [.wallet, .refund])
    static let refund = ConsentGroup(documents: [.refund])
    static let prize = ConsentGroup(documents: [.prize])
    static let buyer = ConsentGroup(documents: [.buyer, .marketplace])
    static let seller = ConsentGroup(documents: [.seller, .marketplace])
    static let consign = ConsentGroup(documents: [.consign, .marketplace])
    static let keep = ConsentGroup(documents: [.keep])

    static func account(for role: UserRole) -> [ConsentGroup] {
        switch role {
        case .customer: [.terms, .privacy]
        case .agent: [.terms, .privacy, .agentRules]
        case .admin: [.terms, .privacy, .operatorBoundaries]
        }
    }

    static func form(_ kind: ApplicationKind) -> ConsentGroup {
        switch kind {
        case .sell: .seller
        case .consign: .consign
        case .keep: .keep
        case .buy: .buyer
        case .agent: .agentRules
        }
    }
}

/// Something waiting for the user to agree first.
struct ConsentRequest: Identifiable {
    let id = UUID()
    let groups: [ConsentGroup]
    let action: () -> Void
}
