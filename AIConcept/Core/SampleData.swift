import Foundation

/// Demo content so every role has something to look at before the backend exists.
struct SampleData {
    var users: [AppUser]
    var plates: [Plate]
    var auctions: [Auction]
    var applications: [PlateApplication]
    var commissions: [Commission]
    var prizePool: PrizePool?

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
        let auctions = [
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

        func app(_ kind: ApplicationKind, _ status: ApplicationStatus, plate: String, user: AppUser?,
                 name: String, phone: String, amount: Int?, referrer: String, at date: Date,
                 remark: String = "", state: String = "", social: String = "") -> PlateApplication {
            PlateApplication(id: UUID(), kind: kind, status: status, plateNumber: plate, name: user?.name ?? name,
                             phone: user?.phone ?? phone, email: user?.email ?? "", amount: amount, remark: remark,
                             state: state, social: social, referrerCode: referrer, attachments: [],
                             userID: user?.id, createdAt: date)
        }
        let applications = [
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

        let prizePool = PrizePool(id: UUID(), plateNumber: "WXY 8", value: 88_000, capacity: 500,
                                  baseParticipants: 327, entries: [], drawAt: ahead(days: 2, hours: 5, minutes: 12))

        return SampleData(users: [admin, agent, agent2, customer, customer2, customer3],
                          plates: plates, auctions: auctions, applications: applications, commissions: commissions,
                          prizePool: prizePool)
    }
}
