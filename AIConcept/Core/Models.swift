import SwiftUI

// MARK: - Roles & users

enum UserRole: String, CaseIterable, Identifiable, Codable {
    case customer, agent, admin

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .customer: "Customer"
        case .agent: "Agent"
        case .admin: "Admin"
        }
    }

    var symbol: String {
        switch self {
        case .customer: "person.fill"
        case .agent: "person.badge.key.fill"
        case .admin: "shield.lefthalf.filled"
        }
    }
}

struct AppUser: Identifiable, Hashable {
    let id: UUID
    var name: String
    var username: String
    var password: String
    var phone: String
    var email: String
    var role: UserRole
    var agentCode: String?
    var referrerCode: String?
    var state: String
    var joinedAt: Date
    var isActive: Bool = true
}

// MARK: - Plates

enum PlateStatus: String, CaseIterable, Identifiable, Codable {
    case available, reserved, sold

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .available: "Available"
        case .reserved: "Reserved"
        case .sold: "Sold"
        }
    }

    var tint: Color {
        switch self {
        case .available: .green
        case .reserved: .orange
        case .sold: .secondary
        }
    }
}

struct Plate: Identifiable, Hashable {
    let id: UUID
    var number: String
    var price: Int
    var status: PlateStatus
    var isFeatured: Bool
    var listedAt: Date
    var views: Int
    var note: String

    /// Count of digits in the plate number, e.g. "BFC 1" → 1.
    var digits: Int { number.filter(\.isNumber).count }

    /// Leading letters, e.g. "VJQ3" → "VJQ".
    var prefix: String { String(number.uppercased().prefix { $0.isLetter }) }
}

enum PlateSort: String, CaseIterable, Identifiable {
    case newest, priceLow, priceHigh, number

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .newest: "Newest"
        case .priceLow: "Price: Low to High"
        case .priceHigh: "Price: High to Low"
        case .number: "Plate Number"
        }
    }
}

// MARK: - Auctions

struct Bid: Identifiable, Hashable {
    let id: UUID
    var userID: UUID?
    var bidderName: String
    var amount: Int
    var placedAt: Date
}

enum AuctionStatus: String, CaseIterable, Identifiable {
    case live, upcoming, ended

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .live: "Live"
        case .upcoming: "Upcoming"
        case .ended: "Ended"
        }
    }

    var tint: Color {
        switch self {
        case .live: .red
        case .upcoming: .blue
        case .ended: .secondary
        }
    }
}

struct Auction: Identifiable, Hashable {
    let id: UUID
    var plateNumber: String
    var startingPrice: Int
    var increment: Int
    var startsAt: Date
    var endsAt: Date
    /// Newest first.
    var bids: [Bid]
    var closedManually = false

    func status(at now: Date = .now) -> AuctionStatus {
        if closedManually || now >= endsAt { return .ended }
        if now < startsAt { return .upcoming }
        return .live
    }

    var currentPrice: Int { bids.first?.amount ?? startingPrice }
    var minimumNextBid: Int { bids.isEmpty ? startingPrice : currentPrice + increment }
    var leader: Bid? { bids.first }
}

/// An auction the signed-in user bid on, with their highest bid.
struct MyBid: Identifiable {
    var auction: Auction
    var bestBid: Bid
    var id: UUID { auction.id }
}

enum BidError: Error, Equatable {
    case notLive, tooLow(minimum: Int), signedOut, notAllowed

    var message: LocalizedStringKey {
        switch self {
        case .notLive: "This auction is not live."
        case .tooLow(let minimum): "Minimum bid is \(minimum.ringgit)."
        case .signedOut: "Please sign in to place a bid."
        case .notAllowed: "Admins cannot place bids."
        }
    }
}

// MARK: - Applications (sell / keep / buy / agent)

enum ApplicationKind: String, CaseIterable, Identifiable, Codable {
    case sell, keep, buy, agent

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .sell: "Sell My Plate"
        case .keep: "Keep Plate"
        case .buy: "I Want to Buy"
        case .agent: "Become an Agent"
        }
    }

    var shortTitle: LocalizedStringKey {
        switch self {
        case .sell: "Sell"
        case .keep: "Keep"
        case .buy: "Buy"
        case .agent: "Agent"
        }
    }

    var symbol: String {
        switch self {
        case .sell: "tag.fill"
        case .keep: "lock.shield.fill"
        case .buy: "cart.fill"
        case .agent: "person.2.fill"
        }
    }

    var explainer: LocalizedStringKey {
        switch self {
        case .sell: "Fill in your plate details. Our team will contact you on WhatsApp to confirm the listing price and the RM30 listing fee."
        case .keep: "Leave your plate with us and receive cash. Return the same amount within the agreed period to take it back anytime. Monthly interest applies."
        case .buy: "Leave your details and our team will contact you shortly."
        case .agent: "Interested in selling plates with us? Submit your details and our team will contact you."
        }
    }

    var amountLabel: LocalizedStringKey {
        switch self {
        case .sell: "Your Asking Price (RM)"
        case .keep: "Amount You Need (RM)"
        default: "Budget (RM)"
        }
    }

    var needsPlate: Bool { self != .agent }
    var acceptsPhotos: Bool { self == .sell || self == .keep }
}

enum ApplicationStatus: String, CaseIterable, Identifiable, Codable {
    case pending, contacted, approved, rejected, completed

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .pending: "Pending"
        case .contacted: "Contacted"
        case .approved: "Approved"
        case .rejected: "Rejected"
        case .completed: "Completed"
        }
    }

    var tint: Color {
        switch self {
        case .pending: .orange
        case .contacted: .blue
        case .approved: .green
        case .rejected: .red
        case .completed: .secondary
        }
    }
}

struct PlateApplication: Identifiable, Hashable {
    let id: UUID
    var kind: ApplicationKind
    var status: ApplicationStatus
    var plateNumber: String
    var name: String
    var phone: String
    var email: String
    var amount: Int?
    var remark: String
    var state: String
    var social: String
    var referrerCode: String
    var imageData: [Data]
    var userID: UUID?
    var createdAt: Date
}

// MARK: - Agent commissions

enum CommissionStatus: String, CaseIterable, Identifiable {
    case pending, paid

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .pending: "Pending"
        case .paid: "Paid"
        }
    }

    var tint: Color { self == .paid ? .green : .orange }
}

struct Commission: Identifiable, Hashable {
    let id: UUID
    var agentID: UUID
    var plateNumber: String
    var amount: Int
    var status: CommissionStatus
    var date: Date
}

// MARK: - Navigation

enum AppTab: String, CaseIterable, Hashable {
    case home, market, bidding, records, me
}

/// A request to present one of the application forms, optionally pre-filled.
struct FormRequest: Identifiable, Hashable {
    let id = UUID()
    var kind: ApplicationKind
    var plateNumber: String = ""
}
