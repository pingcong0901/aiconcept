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
    var phoneCountry: PhoneCountry = .malaysia
    var avatarData: Data? = nil
    var walletID: String = ""
    /// Admin only: invite code for new customers / new agents.
    var customerInviteCode: String? = nil
    var agentInviteCode: String? = nil

    /// Local number without the trunk 0, e.g. "16-888 1234".
    var localPhone: String { phone.hasPrefix("0") ? String(phone.dropFirst()) : phone }
    /// "+60 16-888 1234"
    var fullPhone: String { "\(phoneCountry.dialCode) \(localPhone)" }

    /// Member ID shown on the profile (read only).
    var memberID: String { String(id.uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).uppercased() }
}

/// Phone country codes offered on the profile.
enum PhoneCountry: String, CaseIterable, Identifiable, Hashable {
    case malaysia, singapore

    var id: String { rawValue }
    var dialCode: String { self == .malaysia ? "+60" : "+65" }
    var flag: String { self == .malaysia ? "🇲🇾" : "🇸🇬" }
    var name: LocalizedStringKey { self == .malaysia ? "Malaysia" : "Singapore" }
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
    /// Wallet deposit (RM) frozen when a user first bids.
    var deposit: Int = 0
    /// Total number of bids on the server (live mode loads only the top bids).
    var bidCount = 0

    var bidTotal: Int { max(bidCount, bids.count) }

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
    case notLive, tooLow(minimum: Int), signedOut, notAllowed, insufficientDeposit(deposit: Int)

    var message: LocalizedStringKey {
        switch self {
        case .insufficientDeposit(let deposit): "You need at least \(deposit.ringgit) available in your wallet as a deposit to bid."
        case .notLive: "This auction is not live."
        case .tooLow(let minimum): "Minimum bid is \(minimum.ringgit)."
        case .signedOut: "Please sign in to place a bid."
        case .notAllowed: "Admins cannot place bids."
        }
    }
}

// MARK: - Applications (sell / keep / buy / agent)

enum ApplicationKind: String, CaseIterable, Identifiable, Codable {
    case sell, consign, keep, buy, agent

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .sell: "Sell My Plate"
        case .consign: "Consign Plate"
        case .keep: "Keep Plate"
        case .buy: "I Want to Buy"
        case .agent: "Become an Agent"
        }
    }

    var shortTitle: LocalizedStringKey {
        switch self {
        case .sell: "Sell"
        case .consign: "Consign"
        case .keep: "Keep"
        case .buy: "Buy"
        case .agent: "Agent"
        }
    }

    /// Order number prefix: 出售 SL · 寄卖 SS · 保管 MT · 购买 BY.
    var orderPrefix: String {
        switch self {
        case .sell: "SL"
        case .consign: "SS"
        case .keep: "MT"
        case .buy: "BY"
        case .agent: "AG"
        }
    }

    var symbol: String {
        switch self {
        case .sell: "tag.fill"
        case .consign: "storefront.fill"
        case .keep: "lock.shield.fill"
        case .buy: "cart.fill"
        case .agent: "person.2.fill"
        }
    }

    var explainer: LocalizedStringKey {
        switch self {
        case .sell: "Fill in your plate details. Our team will contact you on WhatsApp to confirm the listing price and the RM30 listing fee."
        case .consign: "We sell the plate for you. Our customer service will confirm the details with you on WhatsApp."
        case .keep: "Leave your plate with us and receive cash. Return the same amount within the agreed period to take it back anytime. Monthly interest applies."
        case .buy: "Leave your details and our team will contact you shortly."
        case .agent: "Interested in selling plates with us? Submit your details and our team will contact you."
        }
    }

    var amountLabel: LocalizedStringKey {
        switch self {
        case .sell: "Your Asking Price (RM)"
        case .consign: "Expected Asking Price (RM)"
        case .keep: "Amount You Need (RM)"
        default: "Budget (RM)"
        }
    }

    var needsPlate: Bool { self != .agent }
    var acceptsPhotos: Bool { self == .sell || self == .consign || self == .keep }

    /// Photos / documents asked for on the market request pages.
    var documentSlots: [DocumentSlot] {
        switch self {
        case .consign: [.front, .vehicleCard]
        case .keep: [.front, .rear, .left, .right, .vehicleCard, .roadTax, .insurance]
        default: []
        }
    }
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
    var attachments: [Attachment]
    var userID: UUID?
    var createdAt: Date
    /// e.g. SL-20261210-0001; assigned by the store on submit.
    var orderNumber: String = ""
    /// Set on the buy order created for an auction winner.
    var auctionID: UUID? = nil
    /// INV-yyyy-NNNN, given when the order is completed.
    var invoiceNumber: String? = nil
    var completedAt: Date? = nil
}

// MARK: - Attachments (photos & documents)

enum DocumentSlot: String, CaseIterable, Identifiable, Hashable {
    case front, rear, left, right, vehicleCard, roadTax, insurance, photo

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .front: "Front Photo"
        case .rear: "Rear Photo"
        case .left: "Left Side Photo"
        case .right: "Right Side Photo"
        case .vehicleCard: "Vehicle Card"
        case .roadTax: "Road Tax"
        case .insurance: "Insurance Document"
        case .photo: "Photo"
        }
    }

    var symbol: String {
        switch self {
        case .front: "car.fill"
        case .rear: "car.rear.fill"
        case .left, .right: "car.side.fill"
        case .vehicleCard: "creditcard.fill"
        case .roadTax: "doc.text.fill"
        case .insurance: "shield.checkered"
        case .photo: "photo"
        }
    }
}

struct Attachment: Identifiable, Hashable {
    let id: UUID
    var slot: DocumentSlot
    var data: Data
    var isPDF: Bool
    var fileName: String
    /// Storage path in the "attachments" bucket (live mode); `data` is downloaded on demand.
    var path: String? = nil

    init(id: UUID = UUID(), slot: DocumentSlot, data: Data, isPDF: Bool = false, fileName: String = "photo.jpg",
         path: String? = nil) {
        self.id = id
        self.slot = slot
        self.data = data
        self.isPDF = isPDF
        self.fileName = fileName
        self.path = path
    }
}

// MARK: - Prize pool (车牌奖盘)

struct PrizeEntry: Identifiable, Hashable {
    let id: UUID
    var userID: UUID
    var code: String
    var joinedAt: Date
}

struct PrizePool: Identifiable, Hashable {
    let id: UUID
    var plateNumber: String
    var value: Int
    var capacity: Int
    /// Participants who joined outside the app (or before this build).
    var baseParticipants: Int
    var entries: [PrizeEntry]
    var drawAt: Date
    /// Joining closes at this time.
    var lastJoinAt: Date
    /// Wallet amount (RM) needed to join; deducted when joining.
    var entryFee: Int
    var winnerEntryID: UUID? = nil
    var drawnAt: Date? = nil
    /// DP-yyyyMMdd-NNNN, given to the winner when the pool is drawn.
    var winnerOrderNumber: String? = nil
    /// Set when the pool was not drawn in time and every entry fee was refunded.
    var refundedAt: Date? = nil
    /// Server count of in-app entries (live updates adjust `baseParticipants` by its change).
    var entriesCount = 0

    var participants: Int { min(capacity, baseParticipants + entries.count) }
    var isFull: Bool { participants >= capacity }
    var winner: PrizeEntry? { entries.first { $0.id == winnerEntryID } }
    func isDrawn(at now: Date = .now) -> Bool { drawnAt != nil || now >= drawAt }
    func isClosed(at now: Date = .now) -> Bool { now >= lastJoinAt }

    func status(at now: Date = .now) -> PrizePoolStatus {
        if drawnAt != nil || refundedAt != nil { return .ended }
        return isClosed(at: now) ? .awaitingDraw : .open
    }
}

enum PrizePoolStatus: String, CaseIterable, Identifiable {
    case open, awaitingDraw, ended

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .open: "Open"
        case .awaitingDraw: "Awaiting Draw"
        case .ended: "Ended"
        }
    }

    var tint: Color {
        switch self {
        case .open: .red
        case .awaitingDraw: .orange
        case .ended: .secondary
        }
    }
}

enum PrizePoolError: Error { case closed, full, insufficientBalance(fee: Int) }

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

/// Pages reachable from the Market hub.
enum MarketRoute: String, CaseIterable, Hashable {
    case sell, consign, keep, buy, prizePool

    var kind: ApplicationKind? {
        switch self {
        case .sell: .sell
        case .consign: .consign
        case .keep: .keep
        case .buy, .prizePool: nil
        }
    }
}

/// A request to present one of the application forms, optionally pre-filled.
struct FormRequest: Identifiable, Hashable {
    let id = UUID()
    var kind: ApplicationKind
    var plateNumber: String = ""
}
