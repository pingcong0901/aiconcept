import Foundation
import Security

/// Supabase project the app talks to. Only the publishable (anon) key belongs in the app.
enum SupabaseConfig {
    static let url = URL(string: "https://iindfuevwdfgnowsjose.supabase.co")!
    static let publishableKey = "sb_publishable_8Egd0IbRmN9W2Kf0Rj5IbQ_ord72RkL"
}

/// Error from Supabase: `message` is the raw server text (our RPCs raise codes like "tooLow:1500").
struct SupabaseError: Error, LocalizedError {
    var status: Int
    var message: String
    var code: String? = nil

    var errorDescription: String? { message }

    /// "tooLow:1500" → ("tooLow", 1500)
    var raised: (name: String, value: Int?) {
        let parts = message.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        return (parts.first ?? message, parts.count > 1 ? Int(parts[1]) : nil)
    }
}

struct AuthSession: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userID: UUID
}

/// Minimal REST client for Supabase Auth (GoTrue), PostgREST and Storage. No third-party packages.
final class SupabaseClient: @unchecked Sendable {
    static let shared = SupabaseClient()

    private let base = SupabaseConfig.url
    private let key = SupabaseConfig.publishableKey
    private let urlSession: URLSession
    private let keychainAccount = "supabase.session"
    private(set) var session: AuthSession?

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        urlSession = URLSession(configuration: configuration)
        session = Keychain.read(keychainAccount).flatMap { try? JSONDecoder().decode(AuthSession.self, from: $0) }
    }

    // MARK: JSON

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = parseDate(text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
        }
        return decoder
    }()

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(formatDate(date))
        }
        return encoder
    }()

    private static func makeFormatter(_ fractional: Bool) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fractional ? [.withInternetDateTime, .withFractionalSeconds] : [.withInternetDateTime]
        return formatter
    }
    private static let fractionalFormatter = makeFormatter(true)
    private static let plainFormatter = makeFormatter(false)

    static func formatDate(_ date: Date) -> String { fractionalFormatter.string(from: date) }

    /// Postgres gives "2026-12-11T08:00:00.123456+00:00"; ISO8601DateFormatter wants at most 3 fraction digits.
    static func parseDate(_ text: String) -> Date? {
        if let date = fractionalFormatter.date(from: text) ?? plainFormatter.date(from: text) { return date }
        guard let dot = text.firstIndex(of: ".") else { return nil }
        let tail = text[text.index(after: dot)...]
        let digits = tail.prefix { $0.isNumber }
        let zone = tail.dropFirst(digits.count)
        let trimmed = String(text[..<dot]) + "." + String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0) + zone
        return fractionalFormatter.date(from: trimmed)
    }

    // MARK: Auth

    private struct TokenResponse: Decodable {
        struct User: Decodable { var id: UUID }
        var accessToken: String
        var refreshToken: String
        var expiresIn: Double
        var user: User
    }

    var isSignedIn: Bool { session != nil }

    func signIn(email: String, password: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["email": email, "password": password])
        let data = try await send("auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "password")],
                                  method: "POST", body: body, authorized: false)
        try store(data)
    }

    /// Creates the account; with "Confirm email" off the response already holds a session.
    func signUp(email: String, password: String, metadata: [String: String]) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["email": email, "password": password, "data": metadata])
        let data = try await send("auth/v1/signup", method: "POST", body: body, authorized: false)
        if (try? store(data)) == nil {
            // Email confirmation still on: sign in right away (fails with a clear message if confirmation is required).
            try await signIn(email: email, password: password)
        }
    }

    func updatePassword(_ password: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["password": password])
        _ = try await send("auth/v1/user", method: "PUT", body: body)
    }

    func sendPasswordReset(email: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["email": email])
        _ = try await send("auth/v1/recover", method: "POST", body: body, authorized: false)
    }

    /// Fire-and-forget RPC with the current token (used right before signing out).
    func rpcDetached(_ name: String, _ params: [String: Any]) {
        guard let token = session?.accessToken, let body = try? JSONSerialization.data(withJSONObject: params) else { return }
        var request = URLRequest(url: base.appendingPathComponent("rest/v1/rpc/\(name)"))
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        urlSession.dataTask(with: request).resume()
    }

    func signOut() {
        if let token = session?.accessToken {
            var request = URLRequest(url: base.appendingPathComponent("auth/v1/logout"))
            request.httpMethod = "POST"
            request.setValue(key, forHTTPHeaderField: "apikey")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            urlSession.dataTask(with: request).resume()
        }
        session = nil
        Keychain.delete(keychainAccount)
    }

    private func store(_ data: Data) throws {
        let token = try Self.decoder.decode(TokenResponse.self, from: data)
        let session = AuthSession(accessToken: token.accessToken, refreshToken: token.refreshToken,
                                  expiresAt: Date().addingTimeInterval(token.expiresIn), userID: token.user.id)
        self.session = session
        if let encoded = try? JSONEncoder().encode(session) { Keychain.save(encoded, account: keychainAccount) }
    }

    private var refreshTask: Task<Void, Error>?

    /// Refreshes the access token when it is about to expire.
    private func validToken() async throws -> String? {
        guard let current = session else { return nil }
        if current.expiresAt.timeIntervalSinceNow > 60 { return current.accessToken }
        if let refreshTask {
            try await refreshTask.value
        } else {
            let task = Task {
                let body = try JSONSerialization.data(withJSONObject: ["refresh_token": current.refreshToken])
                let data = try await self.send("auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")],
                                               method: "POST", body: body, authorized: false)
                try self.store(data)
            }
            refreshTask = task
            defer { refreshTask = nil }
            do {
                try await task.value
            } catch let error as SupabaseError where (400..<500).contains(error.status) {
                signOut()
                throw error
            }
        }
        return session?.accessToken
    }

    // MARK: PostgREST

    /// GET /rest/v1/<table>?select=*&…
    func select<T: Decodable>(_ table: String, _ type: T.Type, query: [String: String] = [:]) async throws -> [T] {
        var items = [URLQueryItem(name: "select", value: query["select"] ?? "*")]
        items += query.filter { $0.key != "select" }.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        let data = try await send("rest/v1/\(table)", query: items)
        return try Self.decoder.decode([T].self, from: data)
    }

    func insert<T: Encodable>(_ table: String, _ value: T) async throws {
        _ = try await send("rest/v1/\(table)", method: "POST", body: try Self.encoder.encode(value),
                           headers: ["Prefer": "return=minimal"])
    }

    /// INSERT … RETURNING the row.
    func insertReturning<T: Encodable, R: Decodable>(_ table: String, _ value: T, as type: R.Type) async throws -> R {
        let data = try await send("rest/v1/\(table)", method: "POST", body: try Self.encoder.encode(value),
                                  headers: ["Prefer": "return=representation"])
        guard let row = try Self.decoder.decode([R].self, from: data).first else {
            throw SupabaseError(status: 0, message: "notAllowed")
        }
        return row
    }

    func upsert<T: Encodable>(_ table: String, _ value: T, ignoreDuplicates: Bool = false) async throws {
        let resolution = ignoreDuplicates ? "ignore-duplicates" : "merge-duplicates"
        _ = try await send("rest/v1/\(table)", method: "POST", body: try Self.encoder.encode(value),
                           headers: ["Prefer": "resolution=\(resolution),return=minimal"])
    }

    /// PATCH rows matching `filter`, e.g. ["id": "eq.<uuid>"].
    func update<T: Encodable>(_ table: String, _ value: T, filter: [String: String]) async throws {
        _ = try await send("rest/v1/\(table)", query: filter.map { URLQueryItem(name: $0.key, value: $0.value) },
                           method: "PATCH", body: try Self.encoder.encode(value), headers: ["Prefer": "return=minimal"])
    }

    func delete(_ table: String, filter: [String: String]) async throws {
        _ = try await send("rest/v1/\(table)", query: filter.map { URLQueryItem(name: $0.key, value: $0.value) },
                           method: "DELETE", headers: ["Prefer": "return=minimal"])
    }

    /// POST /rest/v1/rpc/<name>
    @discardableResult
    func rpc(_ name: String, _ params: [String: Any] = [:], authorized: Bool = true) async throws -> Data {
        let body = try JSONSerialization.data(withJSONObject: params)
        return try await send("rest/v1/rpc/\(name)", method: "POST", body: body, authorized: authorized)
    }

    func rpc<R: Decodable>(_ name: String, _ params: [String: Any] = [:], as type: R.Type, authorized: Bool = true) async throws -> R {
        try Self.decoder.decode(R.self, from: try await rpc(name, params, authorized: authorized))
    }

    // MARK: Storage

    func upload(bucket: String, path: String, data: Data, contentType: String) async throws {
        _ = try await send("storage/v1/object/\(bucket)/\(path)", method: "POST", body: data,
                           headers: ["Content-Type": contentType, "x-upsert": "true"])
    }

    func remove(bucket: String, paths: [String]) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["prefixes": paths])
        _ = try await send("storage/v1/object/\(bucket)", method: "DELETE", body: body)
    }

    func download(bucket: String, path: String) async throws -> Data {
        try await send("storage/v1/object/authenticated/\(bucket)/\(path)")
    }

    func publicURL(bucket: String, path: String) -> URL {
        // String join keeps a "?v=" cache-buster in the path intact.
        URL(string: base.absoluteString + "/storage/v1/object/public/\(bucket)/\(path)") ?? base
    }

    // MARK: Transport

    private struct ErrorBody: Decodable {
        var message: String?
        var msg: String?
        var errorDescription: String?
        var error: String?
        var code: String?
        var errorCode: String?
    }

    private func send(_ path: String, query: [URLQueryItem] = [], method: String = "GET", body: Data? = nil,
                      headers: [String: String] = [:], authorized: Bool = true) async throws -> Data {
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.httpBody = body
        request.setValue(key, forHTTPHeaderField: "apikey")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if authorized, let token = try await validToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await urlSession.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let parsed = try? JSONDecoder().decode(ErrorBody.self, from: data)
            let candidates: [String?] = [parsed?.message, parsed?.msg, parsed?.errorDescription, parsed?.error,
                                         String(data: data, encoding: .utf8)]
            let message: String = candidates.compactMap { $0 }.first ?? "HTTP \(status)"
            throw SupabaseError(status: status, message: message, code: parsed?.errorCode ?? parsed?.code)
        }
        return data
    }
}

/// Generic-password Keychain items for the auth session.
enum Keychain {
    private static let service = "com.aiconcept.app"

    static func save(_ data: Data, account: String) {
        delete(account)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecValueData as String: data,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func read(_ account: String) -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account, kSecReturnData as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitOne]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess ? result as? Data : nil
    }

    static func delete(_ account: String) {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                    kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
    }
}
