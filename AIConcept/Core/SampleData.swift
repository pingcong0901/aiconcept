import Foundation
import UIKit

/// Demo content so every role has something to look at before the backend exists.
struct SampleData {
    var users: [AppUser]
    var plates: [Plate]
    var auctions: [Auction]
    var applications: [PlateApplication]
    var commissions: [Commission]
    var prizePools: [PrizePool]
    var transactions: [WalletTransaction]
    var notifications: [AppNotification]
    var holds: [DepositHold]

    static func make(now: Date = .now) -> SampleData {
        func ago(days: Double = 0, hours: Double = 0, minutes: Double = 0) -> Date {
            now.addingTimeInterval(-(days * 86_400 + hours * 3_600 + minutes * 60))
        }
        func ahead(days: Double = 0, hours: Double = 0, minutes: Double = 0) -> Date {
            now.addingTimeInterval(days * 86_400 + hours * 3_600 + minutes * 60)
        }

        // Demo accounts: admin/admin · agent/agent · customer/customer
        let admin = AppUser(id: UUID(), name: "AIConcept Admin", username: "admin", password: "admin",
                            phone: "012-000 0001", email: "admin@aiconcept.my", role: .admin,
                            agentCode: nil, referrerCode: nil, state: "Kuala Lumpur", joinedAt: ago(days: 400))
        let agent = AppUser(id: UUID(), name: "Jason Lim", username: "agent", password: "agent",
                            phone: "012-345 6789", email: "jason@example.com", role: .agent,
                            agentCode: "AC001", referrerCode: nil, state: "Selangor", joinedAt: ago(days: 210))
        let agent2 = AppUser(id: UUID(), name: "Nurul Aina", username: "aina", password: "agent",
                             phone: "013-222 4455", email: "aina@example.com", role: .agent,
                             agentCode: "AC002", referrerCode: "AC001", state: "Johor", joinedAt: ago(days: 60))
        let customer = AppUser(id: UUID(), name: "Ahmad Faiz", username: "customer", password: "customer",
                               phone: "016-888 1234", email: "ahmad@example.com", role: .customer,
                               agentCode: nil, referrerCode: "AC001", state: "Penang", joinedAt: ago(days: 30))
        let customer2 = AppUser(id: UUID(), name: "Tan Mei Ling", username: "meiling", password: "customer",
                                phone: "017-555 9090", email: "meiling@example.com", role: .customer,
                                agentCode: nil, referrerCode: "AC001", state: "Selangor", joinedAt: ago(days: 12))
        let customer3 = AppUser(id: UUID(), name: "Rajesh Kumar", username: "rajesh", password: "customer",
                                phone: "019-321 7788", email: "", role: .customer,
                                agentCode: nil, referrerCode: nil, state: "Perak", joinedAt: ago(days: 5))
        var users = [admin, agent, agent2, customer, customer2, customer3]
        let walletIDs = ["AIC 0000 0001", "AIC 2018 0001", "AIC 2018 0002", "AIC 8801 2345", "AIC 8801 6789", "AIC 8802 1100"]
        for index in users.indices { users[index].walletID = walletIDs[index] }
        users[0].customerInviteCode = "AICC88"
        users[0].agentInviteCode = "AICA88"

        let listing: [(String, Int, PlateStatus, Bool)] = [
            ("BFC 1", 498_000, .available, true), ("JDS 2", 469_000, .available, true),
            ("BEN 3", 460_000, .reserved, true), ("CCB 3", 208_000, .available, false),
            ("VJQ 3", 148_000, .available, true), ("WJM 5", 138_000, .available, false),
            ("VHG 6", 158_000, .available, false), ("WDM 7", 158_000, .sold, false),
            ("DDQ 8", 368_000, .available, true), ("PJS 9", 198_000, .available, false),
            ("SB 9 L", 129_800, .available, false), ("JPH 12", 26_500, .available, false),
            ("BHM 15", 16_800, .available, false), ("JML 21", 18_800, .available, false),
            ("P 21", 438_000, .available, true), ("TP 29", 58_800, .reserved, false),
            ("BQR 50", 8_888, .available, false), ("NG 51", 116_888, .available, false),
            ("NG 60", 116_888, .available, false), ("JTA 61", 10_500, .sold, false),
            ("AEW 66", 38_800, .available, false), ("L 73", 388_000, .available, true),
            ("UUU 76", 76_000, .available, false), ("VEF 888", 68_000, .available, true),
            ("WC 1688", 23_800, .available, false), ("BMW 8888", 88_000, .available, true),
        ]
        let plates = listing.enumerated().map { index, item in
            Plate(id: UUID(), number: item.0, price: item.1, status: item.2, isFeatured: item.3,
                  listedAt: ago(days: Double(index) * 1.5), views: 120 + index * 37,
                  note: index % 3 == 0 ? "Original owner. Ready for transfer." : "")
        }

        func bids(_ amounts: [Int], users: [AppUser], every minutes: Double) -> [Bid] {
            amounts.enumerated().map { i, amount in
                let user = users[i % users.count]
                return Bid(id: UUID(), userID: user.id, bidderName: user.name, amount: amount,
                           placedAt: ago(minutes: Double(i) * minutes + 3))
            }
        }
        let bidders = [customer2, customer3, agent2, customer]
        var auctions = [
            Auction(id: UUID(), plateNumber: "W 1", startingPrice: 300_000, increment: 5_000,
                    startsAt: ago(days: 1), endsAt: ahead(hours: 5, minutes: 42),
                    bids: bids([365_000, 360_000, 340_000, 320_000, 300_000], users: bidders, every: 47)),
            Auction(id: UUID(), plateNumber: "VIP 9", startingPrice: 80_000, increment: 1_000,
                    startsAt: ago(hours: 20), endsAt: ahead(minutes: 48),
                    bids: bids([96_000, 95_000, 90_000, 84_000], users: [customer, customer3, customer2], every: 31)),
            Auction(id: UUID(), plateNumber: "PNG 88", startingPrice: 12_000, increment: 500,
                    startsAt: ago(hours: 3), endsAt: ahead(days: 1, hours: 2),
                    bids: bids([13_500, 12_500], users: [customer3, customer2], every: 25)),
            Auction(id: UUID(), plateNumber: "KL 333", startingPrice: 45_000, increment: 1_000,
                    startsAt: ahead(hours: 18), endsAt: ahead(days: 2, hours: 18), bids: []),
            Auction(id: UUID(), plateNumber: "JJ 7", startingPrice: 150_000, increment: 2_000,
                    startsAt: ahead(days: 3), endsAt: ahead(days: 5), bids: []),
            Auction(id: UUID(), plateNumber: "SAB 2", startingPrice: 60_000, increment: 1_000,
                    startsAt: ago(days: 4), endsAt: ago(days: 1),
                    bids: bids([82_000, 80_000, 71_000, 60_000], users: [customer2, customer, customer3], every: 90)),
            Auction(id: UUID(), plateNumber: "MCA 99", startingPrice: 20_000, increment: 500,
                    startsAt: ago(days: 9), endsAt: ago(days: 6),
                    bids: bids([27_500, 26_000, 22_000], users: [customer, customer3, customer2], every: 120)),
        ]

        let deposits = [5_000, 2_000, 1_000, 2_000, 5_000, 2_000, 1_000]
        for index in auctions.indices { auctions[index].deposit = deposits[index % deposits.count] }
        // Every bidder froze the deposit with their first bid.
        var holds: [DepositHold] = []
        for auction in auctions {
            var seen = Set<UUID>()
            for bid in auction.bids.reversed() {
                guard let userID = bid.userID, !seen.contains(userID) else { continue }
                seen.insert(userID)
                holds.append(DepositHold(id: UUID(), userID: userID, auctionID: auction.id,
                                         amount: auction.deposit, frozenAt: bid.placedAt))
            }
        }

        func app(_ kind: ApplicationKind, _ status: ApplicationStatus, plate: String, user: AppUser?,
                 name: String, phone: String, amount: Int?, referrer: String, at date: Date,
                 remark: String = "", state: String = "", social: String = "") -> PlateApplication {
            PlateApplication(id: UUID(), kind: kind, status: status, plateNumber: plate, name: user?.name ?? name,
                             phone: user?.phone ?? phone, email: user?.email ?? "", amount: amount, remark: remark,
                             state: state, social: social, referrerCode: referrer, attachments: [],
                             userID: user?.id, createdAt: date)
        }
        var applications = [
            app(.sell, .pending, plate: "WXY 8888", user: customer, name: "", phone: "", amount: 52_000,
                referrer: "AC001", at: ago(hours: 2), remark: "Can transfer this month."),
            app(.keep, .contacted, plate: "PKA 1", user: customer, name: "", phone: "", amount: 30_000,
                referrer: "AC001", at: ago(days: 3)),
            app(.buy, .pending, plate: "Any 4-digit 8888", user: customer2, name: "", phone: "", amount: 80_000,
                referrer: "AC001", at: ago(hours: 6)),
            app(.sell, .approved, plate: "BKK 2", user: customer3, name: "", phone: "", amount: 120_000,
                referrer: "", at: ago(days: 1, hours: 4)),
            app(.agent, .pending, plate: "", user: nil, name: "Lee Wei Jie", phone: "011-2345 6789", amount: nil,
                referrer: "AC001", at: ago(hours: 9), remark: "5 years in used car sales.",
                state: "Selangor", social: "@weijie.cars"),
            app(.sell, .pending, plate: "JQ 23", user: nil, name: "Siti Hajar", phone: "012-909 1122", amount: 18_000,
                referrer: "", at: ago(days: 1)),
            app(.buy, .rejected, plate: "W 1", user: customer3, name: "", phone: "", amount: 50_000,
                referrer: "", at: ago(days: 5)),
            app(.keep, .pending, plate: "VAA 7", user: nil, name: "Mohd Hafiz", phone: "014-777 3030", amount: 15_000,
                referrer: "AC002", at: ago(days: 2)),
            app(.sell, .completed, plate: "WDM 7", user: customer2, name: "", phone: "", amount: 158_000,
                referrer: "AC001", at: ago(days: 14)),
            app(.buy, .contacted, plate: "BFC 1", user: nil, name: "Daniel Wong", phone: "016-123 9876", amount: 480_000,
                referrer: "AC001", at: ago(days: 4)),
        ]

        let commissions = [
            Commission(id: UUID(), agentID: agent.id, plateNumber: "WDM 7", amount: 4_740, status: .paid, date: ago(days: 12)),
            Commission(id: UUID(), agentID: agent.id, plateNumber: "JTA 61", amount: 525, status: .paid, date: ago(days: 26)),
            Commission(id: UUID(), agentID: agent.id, plateNumber: "SAB 2", amount: 2_460, status: .pending, date: ago(days: 1)),
            Commission(id: UUID(), agentID: agent.id, plateNumber: "BEN 3", amount: 9_200, status: .pending, date: ago(hours: 8)),
            Commission(id: UUID(), agentID: agent2.id, plateNumber: "MCA 99", amount: 825, status: .paid, date: ago(days: 6)),
        ]

        let draw = ahead(days: 2, hours: 5, minutes: 12)
        let entries = [(agent2, "AI-K7P2QX", 30.0), (customer2, "AI-9MZ4TB", 20.0), (customer3, "AI-R3HW8N", 6.0)]
            .map { PrizeEntry(id: UUID(), userID: $0.0.id, code: $0.1, joinedAt: ago(hours: $0.2)) }
        let prizePool = PrizePool(id: UUID(), plateNumber: "WXY 8", value: 88_000, capacity: 500,
                                  baseParticipants: 324, entries: entries, drawAt: draw,
                                  lastJoinAt: draw.addingTimeInterval(-2 * 3_600), entryFee: 50)
        let draw2 = ahead(days: 5, hours: 2)
        let secondPool = PrizePool(id: UUID(), plateNumber: "VIP 33", value: 36_000, capacity: 300,
                                   baseParticipants: 118, entries: [PrizeEntry(id: UUID(), userID: customer3.id, code: "AI-T8QW3M",
                                                                              joinedAt: ago(hours: 9))],
                                   drawAt: draw2, lastJoinAt: draw2.addingTimeInterval(-3 * 3_600), entryFee: 30)
        let closedDraw = ahead(hours: 3)
        let closedPool = PrizePool(id: UUID(), plateNumber: "JHR 8", value: 22_000, capacity: 200,
                                   baseParticipants: 200, entries: [], drawAt: closedDraw,
                                   lastJoinAt: ago(hours: 1), entryFee: 20)
        let drawnEntry = PrizeEntry(id: UUID(), userID: customer2.id, code: "AI-H2LX9P", joinedAt: ago(days: 9))
        var drawnPool = PrizePool(id: UUID(), plateNumber: "PKR 6", value: 18_000, capacity: 200,
                                  baseParticipants: 199, entries: [drawnEntry], drawAt: ago(days: 3),
                                  lastJoinAt: ago(days: 3, hours: 2), entryFee: 20)
        drawnPool.winnerEntryID = drawnEntry.id
        drawnPool.drawnAt = ago(days: 3)
        drawnPool.winnerOrderNumber = "DP-\(AppStore.orderDateFormatter.string(from: ago(days: 3)))-0001"

        // Wallet history for every account (newest generated last; the store sorts).
        let history: [(Int, TransactionPurpose, Double, String)] = [
            (5_000, .topUp, 40, "FPX"), (-30, .listingFee, 38, "WXY 8888"), (-50, .prizePool, 30, "WXY 8"),
            (2_000, .topUp, 21, "FPX"), (-1_000, .deposit, 18, "BFC 1"), (1_000, .refund, 12, "BFC 1"),
            (-30, .listingFee, 9, "JQ 23"), (3_000, .topUp, 6, "FPX"), (-500, .refund, 4, ""),
            (-50, .prizePool, 2.2, "WXY 8"), (1_500, .topUp, 1.1, "FPX"), (-30, .listingFee, 0.3, "PKA 1"),
        ]
        var transactions: [WalletTransaction] = []
        for user in users where user.role != .admin {
            for (i, item) in history.enumerated() {
                let (amount, purpose, days, note) = item
                let date = ago(days: days, hours: Double(i % 5) * 2.5)
                let outward = amount < 0
                let counterpart = purpose == .topUp || (purpose == .refund && outward) ? WalletID.bank : WalletID.platform
                transactions.append(WalletTransaction(
                    id: UUID(), walletID: user.walletID, amount: amount, date: date,
                    from: outward ? user.walletID : counterpart, to: outward ? counterpart : user.walletID,
                    transactionNumber: AppStore.makeNumber("TX", digits: 8, date: date),
                    receiptNumber: AppStore.makeNumber("RC", digits: 6, date: date),
                    purpose: purpose, note: note))
            }
            if user.role == .agent {
                transactions.append(WalletTransaction(
                    id: UUID(), walletID: user.walletID, amount: 4_740, date: ago(days: 12, hours: 1),
                    from: WalletID.platform, to: user.walletID,
                    transactionNumber: AppStore.makeNumber("TX", digits: 8, date: ago(days: 12)),
                    receiptNumber: AppStore.makeNumber("RC", digits: 6, date: ago(days: 12)),
                    purpose: .commission, note: "WDM 7"))
            }
        }

        func day(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyyMMdd"
            return formatter.string(from: date)
        }
        let notifications = [
            AppNotification(id: UUID(), kind: .auctionEnding(plate: "VIP 9"), date: ago(minutes: 12)),
            AppNotification(id: UUID(), kind: .outbid(plate: "W 1"), date: ago(hours: 1, minutes: 5)),
            AppNotification(id: UUID(), kind: .prizePool(plate: "WXY 8"), date: ago(hours: 5)),
            AppNotification(id: UUID(), kind: .newListing(plate: "BMW 8888"), date: ago(days: 1), isRead: true),
            AppNotification(id: UUID(), kind: .walletTopUp(amount: 1_500), date: ago(days: 1, hours: 2), isRead: true),
            AppNotification(id: UUID(), kind: .orderUpdate(order: "MT-\(day(ago(days: 3)))-0001"), date: ago(days: 3), isRead: true),
        ]

        // The keep request comes with the customer's photos and documents.
        if let index = applications.firstIndex(where: { $0.kind == .keep }) {
            let plate = applications[index].plateNumber
            let slots: [(DocumentSlot, String)] = [(.front, "Front"), (.rear, "Rear"), (.vehicleCard, "Vehicle Card"), (.roadTax, "Road Tax")]
            applications[index].attachments = slots.map { Attachment(slot: $0.0, data: demoPhoto(plate: plate, caption: $0.1)) }
        }

        return SampleData(users: users,
                          plates: plates, auctions: auctions, applications: applications, commissions: commissions,
                          prizePools: [prizePool, secondPool, closedPool, drawnPool], transactions: transactions, notifications: notifications,
                          holds: holds)
    }

    /// Stand-in photo for demo attachments.
    private static func demoPhoto(plate: String, caption: String) -> Data {
        let size = CGSize(width: 600, height: 450)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor(white: 0.86, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.72, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 300, width: 600, height: 150))
            let plateRect = CGRect(x: 150, y: 170, width: 300, height: 90)
            UIColor.black.setFill()
            UIBezierPath(roundedRect: plateRect, cornerRadius: 10).fill()
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            (plate as NSString).draw(in: plateRect.insetBy(dx: 0, dy: 16), withAttributes: [
                .font: UIFont.systemFont(ofSize: 46, weight: .heavy), .foregroundColor: UIColor.white, .paragraphStyle: style,
            ])
            (caption as NSString).draw(in: CGRect(x: 0, y: 360, width: 600, height: 40), withAttributes: [
                .font: UIFont.systemFont(ofSize: 26, weight: .semibold), .foregroundColor: UIColor.darkGray, .paragraphStyle: style,
            ])
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }
}
