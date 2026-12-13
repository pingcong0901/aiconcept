import SwiftUI

// MARK: - Wallet

enum TransactionPurpose: String, CaseIterable, Identifiable, Hashable {
    case topUp, refund, prizePool, listingFee, deposit, commission, purchase

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .topUp: "Top Up"
        case .refund: "Refund"
        case .prizePool: "Prize Pool Entry"
        case .listingFee: "Listing Fee"
        case .deposit: "Plate Deposit"
        case .commission: "Commission"
        case .purchase: "Plate Purchase"
        }
    }

    var symbol: String {
        switch self {
        case .topUp: "plus"
        case .refund: "arrow.uturn.backward"
        case .prizePool: "gift.fill"
        case .listingFee: "tag.fill"
        case .deposit: "lock.fill"
        case .commission: "banknote.fill"
        case .purchase: "cart.fill"
        }
    }
}

struct WalletTransaction: Identifiable, Hashable {
    let id: UUID
    /// The wallet this entry belongs to.
    var walletID: String
    /// Signed amount in RM: + money in, − money out.
    var amount: Int
    var date: Date
    var from: String
    var to: String
    var transactionNumber: String
    var receiptNumber: String
    var purpose: TransactionPurpose
    var note: String

    var isIncome: Bool { amount > 0 }
}

/// Auction deposit frozen in a wallet. Whether it is still frozen is worked out from the
/// auction and the winning order (see `AppStore.holdState`).
struct DepositHold: Identifiable, Hashable {
    let id: UUID
    var userID: UUID
    var auctionID: UUID
    var amount: Int
    var frozenAt: Date
}

enum HoldState {
    /// Auction still running.
    case bidding
    /// Won; frozen until the winning order is completed.
    case wonAwaitingOrder
    case released

    var title: LocalizedStringKey {
        switch self {
        case .bidding: "Bid Ongoing"
        case .wonAwaitingOrder: "Won · Order Pending"
        case .released: "Released"
        }
    }

    var tint: Color {
        switch self {
        case .bidding: .orange
        case .wonAwaitingOrder: .green
        case .released: .secondary
        }
    }
}

enum WalletID {
    /// The company's own wallet.
    static let platform = "AIC 0000 0001"
    static let bank = "FPX"

    static func make() -> String {
        "AIC " + (0..<2).map { _ in String(format: "%04d", Int.random(in: 0...9999)) }.joined(separator: " ")
    }
}

extension Int {
    /// "RM 1,234.00"
    var ringgitCents: String {
        "RM " + formatted(.number.locale(Locale(identifier: "en_MY")).precision(.fractionLength(2)))
    }

    /// "+RM 1,234.00" / "−RM 30.00"
    var signedRinggit: String {
        (self >= 0 ? "+" : "−") + magnitude.ringgitCents
    }
}

extension UInt {
    var ringgitCents: String { Int(self).ringgitCents }
}

// MARK: - Notifications

struct AppNotification: Identifiable, Hashable {
    enum Kind: Hashable {
        case auctionEnding(plate: String)
        case outbid(plate: String)
        case orderUpdate(order: String)
        case prizePool(plate: String)
        case walletTopUp(amount: Int)
        case newListing(plate: String)
        case topUpRejected(amount: Int)
        case refundApproved(amount: Int)
        case refundRejected(amount: Int)
        case prizeRefund(plate: String, amount: Int)
        case depositForfeited(plate: String, amount: Int)
    }

    let id: UUID
    var kind: Kind
    var date: Date
    var isRead = false

    var symbol: String {
        switch kind {
        case .auctionEnding: "timer"
        case .outbid: "hammer.fill"
        case .orderUpdate: "doc.text.fill"
        case .prizePool: "gift.fill"
        case .walletTopUp: "wallet.pass.fill"
        case .newListing: "sparkles"
        case .topUpRejected, .refundRejected: "xmark.circle.fill"
        case .refundApproved: "arrow.uturn.left.circle.fill"
        case .prizeRefund: "arrow.uturn.left.circle.fill"
        case .depositForfeited: "exclamationmark.triangle.fill"
        }
    }

    var title: Text {
        switch kind {
        case .auctionEnding: Text("Auction Ending Soon")
        case .outbid: Text("You've Been Outbid")
        case .orderUpdate: Text("Order Update")
        case .prizePool: Text("Prize Pool Draw")
        case .walletTopUp: Text("Top Up Successful")
        case .newListing: Text("New Plate Listed")
        case .topUpRejected: Text("Top Up Not Approved")
        case .refundApproved: Text("Refund Approved")
        case .refundRejected: Text("Refund Not Approved")
        case .prizeRefund: Text("Prize Pool Cancelled")
        case .depositForfeited: Text("Deposit Forfeited")
        }
    }

    var body: Text {
        switch kind {
        case .auctionEnding(let plate): Text("The auction for \(plate) ends in less than an hour.")
        case .outbid(let plate): Text("Someone placed a higher bid on \(plate).")
        case .orderUpdate(let order): Text("Your order \(order) has been updated. Open it to see the latest status.")
        case .prizePool(let plate): Text("The \(plate) prize pool has been drawn. Open the app to see the result.")
        case .walletTopUp(let amount): Text("\(amount.ringgitCents) has been added to your wallet.")
        case .newListing(let plate): Text("\(plate) is now available in the Market.")
        case .topUpRejected(let amount): Text("Your top up request of \(amount.ringgitCents) was not approved. Contact us if you have questions.")
        case .refundApproved(let amount): Text("Your refund of \(amount.ringgitCents) was approved and will be transferred to your bank account.")
        case .refundRejected(let amount): Text("Your refund request of \(amount.ringgitCents) was not approved. Contact us if you have questions.")
        case .prizeRefund(let plate, let amount): Text("The \(plate) prize pool was not drawn. Your entry fee of \(amount.ringgitCents) has been refunded to your wallet.")
        case .depositForfeited(let plate, let amount): Text("Your winning order for \(plate) was cancelled, so your deposit of \(amount.ringgitCents) was forfeited.")
        }
    }
}

// MARK: - Home ads

struct AdBanner: Identifiable {
    enum Style { case dark, graphite, light }

    let id = UUID()
    var eyebrow: LocalizedStringKey
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey
    var symbol: String
    var style: Style
    var route: MarketRoute

    static let all: [AdBanner] = [
        AdBanner(eyebrow: "Plate Prize Pool", title: "Win WXY 8 worth RM 88,000",
                 subtitle: "Limited spots. Join now.", symbol: "gift.fill", style: .dark, route: .prizePool),
        AdBanner(eyebrow: "Consign Plate", title: "We sell your plate for you",
                 subtitle: "Verified buyers · paperwork handled", symbol: "storefront.fill", style: .graphite, route: .consign),
        AdBanner(eyebrow: "Keep Plate", title: "Cash now, redeem later",
                 subtitle: "Keep your plate with us and get cash today.", symbol: "lock.shield.fill", style: .light, route: .keep),
    ]
}
