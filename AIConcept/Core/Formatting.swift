import Foundation

extension Int {
    /// Malaysian Ringgit, e.g. "RM 498,000".
    var ringgit: String {
        "RM " + formatted(.number.locale(Locale(identifier: "en_MY")))
    }
}

extension String {
    /// Up to two initials for avatars.
    var initials: String {
        let parts = split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    /// "Ahmad Faiz" → "A***z" for public bid history.
    var masked: String {
        guard count > 2, let first = first, let last = last else { return self }
        return "\(first)***\(last)"
    }

    /// Digits only, for phone links.
    var digitsOnly: String { filter(\.isNumber) }
}

enum Countdown {
    /// "2d 03:12:45" or "03:12:45".
    static func string(from now: Date, to end: Date) -> String {
        let total = max(0, Int(end.timeIntervalSince(now)))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        let clock = String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        return days > 0 ? "\(days)d \(clock)" : clock
    }
}
