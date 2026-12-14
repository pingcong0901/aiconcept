import SwiftUI

// MARK: - Rows (snake_case columns, decoded with convertFromSnakeCase)

struct DBProfile: Decodable {
    var id: UUID
    var username: String
    var name: String
    var phone: String
    var phoneCountry: String
    var email: String
    var role: String
    var agentCode: String?
    var referrerCode: String?
    var state: String
    var isActive: Bool
    var avatarUrl: String?
    var walletId: String
    var joinedAt: Date
}

private struct DBPlate: Codable {
    var id: UUID
    var number: String
    var price: Int
    var status: String
    var isFeatured: Bool
    var listedAt: Date
    var views: Int
    var note: String
}

private struct DBBid: Decodable {
    var id: UUID
    var auctionId: UUID?
    var userId: UUID?
    var bidderName: String
    var amount: Int
    var placedAt: Date
}

private struct DBAuction: Decodable {
    var id: UUID
    var plateNumber: String
    var startingPrice: Int
    var increment: Int
    var startsAt: Date
    var endsAt: Date
    var closedManually: Bool
    var deposit: Int
    var bids: [DBBid]?
    var bidCount: Int?
}

private struct AuctionWrite: Encodable {
    var id: UUID
    var plateNumber: String
    var startingPrice: Int
    var increment: Int
    var startsAt: Date
    var endsAt: Date
    var deposit: Int
}

private struct DBHold: Decodable {
    var id: UUID
    var userId: UUID
    var auctionId: UUID
    var amount: Int
    var frozenAt: Date
}

private struct DBAttachment: Decodable {
    var id: UUID
    var slot: String
    var path: String
    var isPdf: Bool
    var fileName: String
}

private struct DBApplication: Decodable {
    var id: UUID
    var kind: String
    var status: String
    var plateNumber: String
    var name: String
    var phone: String
    var email: String
    var amount: Int?
    var remark: String
    var state: String
    var social: String
    var referrerCode: String
    var userId: UUID?
    var createdAt: Date
    var orderNumber: String?
    var auctionId: UUID?
    var invoiceNumber: String?
    var completedAt: Date?
    var attachments: [DBAttachment]?
}

private struct ApplicationWrite: Encodable {
    var id: UUID
    var kind: String
    var plateNumber: String
    var name: String
    var phone: String
    var email: String
    var amount: Int?
    var remark: String
    var state: String
    var social: String
    var referrerCode: String
}

private struct AttachmentWrite: Encodable {
    var id: UUID
    var applicationId: UUID
    var slot: String
    var path: String
    var isPdf: Bool
    var fileName: String
}

private struct DBPool: Decodable {
    var id: UUID
    var plateNumber: String
    var value: Int
    var capacity: Int
    var baseParticipants: Int
    var entriesCount: Int
    var drawAt: Date
    var lastJoinAt: Date
    var entryFee: Int
    var winnerEntryId: UUID?
    var winnerUserId: UUID?
    var winnerCode: String?
    var winnerOrderNumber: String?
    var drawnAt: Date?
    var refundedAt: Date?
}

private struct PoolWrite: Encodable {
    var plateNumber: String
    var capacity: Int
    var value: Int
    var drawAt: Date
    var lastJoinAt: Date
    var entryFee: Int
}

private struct DBEntry: Decodable {
    var id: UUID
    var poolId: UUID
    var userId: UUID
    var code: String
    var joinedAt: Date
}

private struct DBTransaction: Decodable {
    var id: UUID
    var walletId: String
    var amount: Int
    var createdAt: Date
    var fromAccount: String
    var toAccount: String
    var transactionNumber: String
    var receiptNumber: String
    var purpose: String
    var note: String
}

private struct DBNotification: Decodable {
    var id: UUID
    var kind: String
    var plate: String?
    var orderNumber: String?
    var amount: Int?
    var createdAt: Date
    var isRead: Bool
}

private struct DBCommission: Decodable {
    var id: UUID
    var agentId: UUID
    var plateNumber: String
    var amount: Int
    var status: String
    var createdAt: Date
}

private struct CommissionWrite: Encodable {
    var id: UUID
    var agentId: UUID
    var plateNumber: String
    var amount: Int
    var status: String
}

private struct DBConsent: Codable {
    var userId: UUID
    var doc: String
    var version: String
    var acceptedAt: Date?
}

private struct DBInvite: Decodable {
    var code: String
    var kind: String
    var ownerId: UUID?
}

private struct DBWalletRequest: Decodable {
    var id: UUID
    var userId: UUID
    var kind: String
    var amount: Int
    var status: String
    var note: String
    var createdAt: Date
}

// MARK: - Snapshot (app_snapshot: one request per refresh; unchanged halves come back as null)

private struct DBSnapshot: Decodable {
    struct Public: Decodable {
        var plates: [DBPlate]
        var auctions: [DBAuction]
        var pools: [DBPool]
    }
    struct Private: Decodable {
        var profiles: [DBProfile]
        var applications: [DBApplication]
        var holds: [DBHold]
        var transactions: [DBTransaction]
        var notifications: [DBNotification]
        var commissions: [DBCommission]
        var consents: [DBConsent]
        var invites: [DBInvite]
        var walletRequests: [DBWalletRequest]
        var prizeEntries: [DBEntry]
        var myBids: [DBBid]
    }
    var signedIn: Bool
    var publicHash: String
    var privateHash: String?
    var `public`: Public?
    var `private`: Private?
}

/// What the last snapshot returned, so the next one can skip unchanged data.
private final class SnapshotCache {
    static let shared = SnapshotCache()
    var publicHash: String?
    var privateHash: String?
    var pools: [DBPool] = []
    var entries: [DBEntry] = []
    var myBids: [DBBid] = []

    func reset() {
        privateHash = nil
        entries = []
        myBids = []
    }
}

// MARK: - Wallet requests (top up / refund, credited by admin)

struct WalletRequest: Identifiable, Hashable {
    enum Kind: String { case topUp, refund }
    enum Status: String { case pending, approved, rejected }

    let id: UUID
    var userID: UUID
    var kind: Kind
    var amount: Int
    var status: Status
    var note: String
    var createdAt: Date

    var title: LocalizedStringKey { kind == .topUp ? "Top Up" : "Refund" }

    var statusTitle: LocalizedStringKey {
        switch status {
        case .pending: "Pending"
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }

    var tint: Color {
        switch status {
        case .pending: .orange
        case .approved: .green
        case .rejected: .red
        }
    }
}

// MARK: - Live store

extension AppStore {
    var api: SupabaseClient { .shared }

    /// Restores the saved session (if any) and loads everything.
    @MainActor
    func startLive() async {
        guard isLive else { return }
        await refresh()
        isRestoringSession = false
    }

    /// Reloads from the server in one request (app_snapshot). Public data always; the rest when signed in.
    /// Halves that have not changed since the last refresh are not downloaded again.
    @MainActor
    func refresh() async {
        guard isLive else { return }
        let cache = SnapshotCache.shared
        do {
            var params: [String: Any] = [:]
            if let hash = cache.publicHash { params["p_public_hash"] = hash }
            if let hash = cache.privateHash { params["p_private_hash"] = hash }
            let snapshot = try await api.rpc("app_snapshot", params, as: DBSnapshot.self)
            if let pub = snapshot.`public` {
                plates = pub.plates.map(Self.plate)
                auctions = pub.auctions.map { row in
                    Self.auction(row, keeping: auctions.first { $0.id == row.id }?.bids ?? [])
                }
                cache.pools = pub.pools
                cache.publicHash = snapshot.publicHash
            }
            guard snapshot.signedIn, let userID = api.session?.userID else {
                cache.reset()
                prizePools = cache.pools.map { Self.pool($0, entries: []) }
                clearPrivate()
                return
            }
            if let priv = snapshot.`private` {
                guard applyPrivate(priv, userID: userID) else { return }
                cache.privateHash = snapshot.privateHash
            }
            let entries = Dictionary(grouping: cache.entries, by: \.poolId)
            prizePools = cache.pools.map { Self.pool($0, entries: entries[$0.id] ?? []) }
            mergeMyBids()
        } catch let error as SupabaseError where error.status == 401 {
            // Session no longer valid.
            api.signOut()
            cache.reset()
            clearPrivate()
            currentUser = nil
        } catch {
            // Keep what we have; the next refresh tries again.
        }
    }

    /// Forget what the server sent for the previous user (call when signing out).
    func resetSnapshot() {
        SnapshotCache.shared.reset()
    }

    /// Returns false when the account is no longer usable (signed out).
    @MainActor
    private func applyPrivate(_ data: DBSnapshot.Private, userID: UUID) -> Bool {
        let cache = SnapshotCache.shared
        let profiles = data.profiles
        guard let me = profiles.first(where: { $0.id == userID }), me.isActive else {
            signOut()
            return false
        }
        let invites = data.invites
        users = profiles.map { row in
            var user = Self.user(row)
            user.avatarData = avatarCache[row.avatarUrl ?? ""]
            if user.role == .admin {
                user.customerInviteCode = invites.first { $0.ownerId == row.id && $0.kind == "customer" }?.code
                user.agentInviteCode = invites.first { $0.ownerId == row.id && $0.kind == "agent" }?.code
            }
            return user
        }
        let previousAttachments = Dictionary(applications.flatMap(\.attachments).map { ($0.id, $0.data) }, uniquingKeysWith: { a, _ in a })
        applications = data.applications.map { Self.application($0, cached: previousAttachments) }
        holds = data.holds.map { DepositHold(id: $0.id, userID: $0.userId, auctionID: $0.auctionId, amount: $0.amount, frozenAt: $0.frozenAt) }
        cache.entries = data.prizeEntries
        cache.myBids = data.myBids
        transactions = data.transactions.map(Self.transaction)
        notifications = data.notifications.compactMap(Self.notification)
        commissions = data.commissions.map {
            Commission(id: $0.id, agentID: $0.agentId, plateNumber: $0.plateNumber, amount: $0.amount,
                       status: CommissionStatus(rawValue: $0.status) ?? .pending, date: $0.createdAt)
        }
        walletRequests = data.walletRequests.map {
            WalletRequest(id: $0.id, userID: $0.userId, kind: .init(rawValue: $0.kind) ?? .topUp, amount: $0.amount,
                          status: .init(rawValue: $0.status) ?? .pending, note: $0.note, createdAt: $0.createdAt)
        }
        var log: [String: Date] = [:]
        for row in data.consents { log["\(row.doc)@\(row.version)"] = row.acceptedAt ?? .now }
        let me2 = users.first { $0.id == userID }
        if let me2 { consentLog[me2.username.lowercased(), default: [:]].merge(log) { local, _ in local } }
        if currentUser?.id != me2?.id { selectedTab = .home }
        currentUser = me2
        loadAvatars(profiles)
        return true
    }

    // MARK: Bids (the snapshot carries the top 10 per auction; screens load more on demand)

    /// The user's own bids, so "my bids" and results work for auctions with long histories.
    @MainActor
    private func mergeMyBids() {
        let grouped = Dictionary(grouping: SnapshotCache.shared.myBids) { $0.auctionId }
        for (auctionID, rows) in grouped {
            guard let auctionID else { continue }
            merge(rows, into: auctionID)
        }
    }

    @MainActor
    private func merge(_ rows: [DBBid], into auctionID: UUID) {
        guard let index = auctions.firstIndex(where: { $0.id == auctionID }) else { return }
        var byID = Dictionary(auctions[index].bids.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for row in rows {
            byID[row.id] = Bid(id: row.id, userID: row.userId, bidderName: row.bidderName, amount: row.amount, placedAt: row.placedAt)
        }
        let bids = byID.values.sorted { ($0.amount, $0.placedAt) > ($1.amount, $1.placedAt) }
        if bids != auctions[index].bids { auctions[index].bids = bids }
    }

    /// Full bid history of one auction (opened on its detail screen).
    @MainActor
    func loadBids(for auctionID: UUID) async {
        guard isLive else { return }
        let rows = (try? await api.select("bids", DBBid.self,
                                          query: ["auction_id": "eq.\(auctionID)", "order": "amount.desc", "limit": "200"])) ?? []
        merge(rows, into: auctionID)
    }

    /// Latest bids across all auctions (admin bid history).
    @MainActor
    func loadRecentBids() async {
        guard isLive else { return }
        let rows = (try? await api.select("bids", DBBid.self, query: ["order": "placed_at.desc", "limit": "500"])) ?? []
        for (auctionID, group) in Dictionary(grouping: rows, by: \.auctionId) {
            if let auctionID { merge(group, into: auctionID) }
        }
    }

    /// A Realtime broadcast from the database (see AuctionRealtime).
    @MainActor
    func applyRealtime(event: String, _ payload: AuctionRealtime.Payload) {
        if event == "pool" {
            applyPoolRealtime(payload)
            return
        }
        guard let auctionID = payload.auctionId else { return }
        guard let index = auctions.firstIndex(where: { $0.id == auctionID }) else {
            // A new auction: load it.
            if event == "auction" || event == "bid" { Task { await refresh() } }
            return
        }
        if event == "auction", payload.op == "DELETE" {
            auctions.remove(at: index)
            return
        }
        if let endsAt = payload.endsAt, auctions[index].endsAt != endsAt { auctions[index].endsAt = endsAt }
        if let closed = payload.closedManually, auctions[index].closedManually != closed { auctions[index].closedManually = closed }
        if let count = payload.bidCount { auctions[index].bidCount = count }
        if event == "bid", let bid = payload.bid {
            let row = DBBid(id: bid.id, auctionId: auctionID, userId: bid.userId, bidderName: bid.bidderName,
                            amount: bid.amount, placedAt: bid.placedAt)
            merge([row], into: auctionID)
        }
    }

    /// Someone joined a pool: only the count changes. New, drawn, refunded or deleted pools reload.
    @MainActor
    private func applyPoolRealtime(_ payload: AuctionRealtime.Payload) {
        guard let poolID = payload.poolId else { return }
        guard let index = prizePools.firstIndex(where: { $0.id == poolID }) else {
            if payload.op != "DELETE" { Task { await refresh() } }
            return
        }
        let pool = prizePools[index]
        if payload.op == "DELETE" {
            prizePools.remove(at: index)
            return
        }
        if (payload.drawnAt != nil) != (pool.drawnAt != nil) || (payload.refundedAt != nil) != (pool.refundedAt != nil) {
            Task { await refresh() }
            return
        }
        if let count = payload.entriesCount, count != pool.entriesCount {
            // Our own entries arrive with the next refresh; until then count the others as joined elsewhere.
            prizePools[index].baseParticipants = max(0, pool.baseParticipants + count - pool.entriesCount)
            prizePools[index].entriesCount = count
        }
    }

    @MainActor
    private func clearPrivate() {
        users = []
        applications = []
        holds = []
        transactions = []
        notifications = []
        commissions = []
        walletRequests = []
    }

    /// Public avatar files are fetched once per URL.
    @MainActor
    private func loadAvatars(_ profiles: [DBProfile]) {
        for row in profiles {
            guard let path = row.avatarUrl, !path.isEmpty, avatarCache[path] == nil else { continue }
            avatarCache[path] = Data()
            Task { @MainActor in
                let url = api.publicURL(bucket: "avatars", path: path)
                guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }
                avatarCache[path] = data
                if let index = users.firstIndex(where: { $0.id == row.id }) { users[index].avatarData = data }
                if currentUser?.id == row.id { currentUser?.avatarData = data }
            }
        }
    }

    /// Runs a server change in the background, then reloads. Failures show an alert.
    /// `success` (a string key) pops up as a toast once the server confirms.
    func remote(_ success: String? = nil, _ work: @escaping () async throws -> Void) {
        guard isLive else {
            if let success { showToast(success) }
            return
        }
        Task { @MainActor in
            do {
                try await work()
                if let success { showToast(success) }
            } catch {
                backendError = (error as? SupabaseError)?.message ?? error.localizedDescription
            }
            await refresh()
        }
    }

    /// Short confirmation at the top of the screen ("Saved", "Updated"…).
    func showToast(_ key: String) {
        withAnimation(.snappy) { toast = Toast(key: key) }
    }

    // MARK: Auth

    @MainActor
    func liveSignIn(email: String, password: String) async -> Bool {
        do {
            try await api.signIn(email: email.trimmingCharacters(in: .whitespaces).lowercased(), password: password)
        } catch {
            return false
        }
        await refresh()
        return currentUser != nil
    }

    @MainActor
    func liveRegister(username: String, country: PhoneCountry, phone: String, email: String,
                      password: String, inviteCode: String) async throws {
        let check: String
        do {
            check = try await api.rpc("check_registration", ["p_username": username, "p_email": email, "p_invite_code": inviteCode],
                                      as: String.self, authorized: false)
        } catch {
            throw RegisterError.failed
        }
        switch check {
        case "ok": break
        case "invalidUsername": throw RegisterError.invalidUsername
        case "usernameTaken": throw RegisterError.usernameTaken
        case "emailTaken": throw RegisterError.emailTaken
        default: throw RegisterError.invalidInviteCode
        }
        do {
            try await api.signUp(email: email, password: password, metadata: [
                "username": username, "phone": phone, "phone_country": country.rawValue, "invite_code": inviteCode,
            ])
        } catch let error as SupabaseError {
            if error.message.localizedCaseInsensitiveContains("already") { throw RegisterError.emailTaken }
            if error.message.localizedCaseInsensitiveContains("password") { throw RegisterError.passwordTooShort }
            throw RegisterError.failed
        }
        await refresh()
        guard let user = currentUser else { throw RegisterError.failed }
        recordConsent(ConsentGroup.account(for: user.role), username: user.username)
    }

    func liveIsAgentInviteCode(_ code: String) async -> Bool {
        let code = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard code.count >= 4 else { return false }
        return (try? await api.rpc("is_agent_invite_code", ["p_code": code], as: Bool.self, authorized: false)) ?? false
    }

    // MARK: Writes

    func liveSaveConsents(_ docs: [LegalDoc]) {
        guard let userID = api.session?.userID else { return }
        let rows = docs.map { DBConsent(userId: userID, doc: $0.rawValue, version: LegalDoc.version, acceptedAt: nil) }
        Task { try? await api.upsert("consents", rows, ignoreDuplicates: true) }
    }

    func liveSavePlate(_ plate: Plate) {
        let row = DBPlate(id: plate.id, number: plate.number, price: plate.price, status: plate.status.rawValue,
                           isFeatured: plate.isFeatured, listedAt: plate.listedAt, views: plate.views, note: plate.note)
        remote("Saved") { try await self.api.upsert("plates", row) }
    }

    func liveSaveAuction(_ auction: Auction) {
        let row = AuctionWrite(id: auction.id, plateNumber: auction.plateNumber, startingPrice: auction.startingPrice,
                               increment: auction.increment, startsAt: auction.startsAt, endsAt: auction.endsAt,
                               deposit: auction.deposit)
        remote("Saved") { try await self.api.upsert("auctions", row) }
    }

    func liveSavePool(id: UUID?, plateNumber: String, capacity: Int, value: Int, drawAt: Date, lastJoinAt: Date, entryFee: Int) {
        let row = PoolWrite(plateNumber: plateNumber, capacity: capacity, value: value, drawAt: drawAt,
                            lastJoinAt: lastJoinAt, entryFee: entryFee)
        remote("Saved") {
            if let id {
                try await self.api.update("prize_pools", row, filter: ["id": "eq.\(id)"])
            } else {
                try await self.api.insert("prize_pools", row)
            }
        }
    }

    /// Inserts the order, uploads its files, and returns it with the server's order number.
    @MainActor
    func liveSubmit(_ application: PlateApplication) async throws -> PlateApplication {
        guard let userID = api.session?.userID else { throw BidError.signedOut }
        let row = ApplicationWrite(id: application.id, kind: application.kind.rawValue, plateNumber: application.plateNumber,
                                   name: application.name, phone: application.phone, email: application.email,
                                   amount: application.amount, remark: application.remark, state: application.state,
                                   social: application.social, referrerCode: application.referrerCode)
        let saved = try await api.insertReturning("applications", row, as: DBApplication.self)
        for attachment in application.attachments {
            let ext = attachment.isPDF ? "pdf" : "jpg"
            let path = "\(userID.uuidString.lowercased())/\(application.id.uuidString.lowercased())/\(attachment.id.uuidString.lowercased()).\(ext)"
            try await api.upload(bucket: "attachments", path: path, data: attachment.data,
                                 contentType: attachment.isPDF ? "application/pdf" : "image/jpeg")
            try await api.insert("attachments", AttachmentWrite(id: attachment.id, applicationId: application.id,
                                                                slot: attachment.slot.rawValue, path: path,
                                                                isPdf: attachment.isPDF, fileName: attachment.fileName))
        }
        var result = application
        result.orderNumber = saved.orderNumber ?? ""
        result.userID = userID
        result.referrerCode = saved.referrerCode
        result.createdAt = saved.createdAt
        applications.insert(result, at: 0)
        Task { await refresh() }
        return result
    }

    /// Downloads attachment files of an order the first time it is opened.
    @MainActor
    func loadAttachments(_ applicationID: UUID) async {
        guard isLive, let index = applications.firstIndex(where: { $0.id == applicationID }) else { return }
        for attachment in applications[index].attachments where attachment.data.isEmpty {
            guard let path = attachment.path,
                  let data = try? await api.download(bucket: "attachments", path: path),
                  let i = applications.firstIndex(where: { $0.id == applicationID }),
                  let j = applications[i].attachments.firstIndex(where: { $0.id == attachment.id }) else { continue }
            applications[i].attachments[j].data = data
        }
    }

    func liveSetApplicationStatus(_ status: ApplicationStatus, for id: UUID) {
        remote("Updated") { try await self.api.update("applications", ["status": status.rawValue], filter: ["id": "eq.\(id)"]) }
    }

    @MainActor
    func livePlaceBid(on auctionID: UUID, amount: Int) async throws {
        do {
            try await api.rpc("place_bid", ["p_auction": auctionID.uuidString, "p_amount": amount])
            showToast("Bid placed")
        } catch let error as SupabaseError {
            let raised = error.raised
            switch raised.name {
            case "tooLow": throw BidError.tooLow(minimum: raised.value ?? 0)
            case "insufficientDeposit": throw BidError.insufficientDeposit(deposit: raised.value ?? 0)
            case "signedOut": throw BidError.signedOut
            case "notAllowed": throw BidError.notAllowed
            default: throw BidError.notLive
            }
        }
        await refresh()
    }

    @MainActor
    func liveJoinPrizePool(_ pool: PrizePool) async throws -> PrizeEntry? {
        do {
            let row = try await api.rpc("join_prize_pool", ["p_pool": pool.id.uuidString], as: DBEntry.self)
            await refresh()
            return PrizeEntry(id: row.id, userID: row.userId, code: row.code, joinedAt: row.joinedAt)
        } catch let error as SupabaseError {
            let raised = error.raised
            switch raised.name {
            case "full": throw PrizePoolError.full
            case "insufficientBalance": throw PrizePoolError.insufficientBalance(fee: raised.value ?? pool.entryFee)
            default: throw PrizePoolError.closed
            }
        }
    }

    @MainActor
    func liveDrawPrizePool(_ pool: PrizePool) async -> PrizeEntry? {
        do {
            let row = try await api.rpc("draw_prize_pool", ["p_pool": pool.id.uuidString], as: DBEntry.self)
            await refresh()
            return PrizeEntry(id: row.id, userID: row.userId, code: row.code, joinedAt: row.joinedAt)
        } catch {
            backendError = (error as? SupabaseError)?.message ?? error.localizedDescription
            return nil
        }
    }

    /// Approved agent application → the applicant's account becomes an agent. Returns the agent code.
    @MainActor
    func livePromoteAgent(_ applicationID: UUID) async -> String? {
        do {
            let code = try await api.rpc("promote_applicant_to_agent", ["p_application": applicationID.uuidString], as: String.self)
            await refresh()
            return code
        } catch {
            backendError = (error as? SupabaseError)?.message == "noApplicantAccount"
                ? AppLanguage.localized("The applicant has no account. Ask them to register with the agent invite code.")
                : (error as? SupabaseError)?.message ?? error.localizedDescription
            return nil
        }
    }

    @MainActor
    func liveRequestWallet(_ kind: WalletRequest.Kind, amount: Int) async -> Bool {
        do {
            try await api.rpc("request_wallet", ["p_kind": kind.rawValue, "p_amount": amount, "p_note": ""])
            showToast("Request submitted")
            await refresh()
            return true
        } catch {
            backendError = (error as? SupabaseError)?.message ?? error.localizedDescription
            return false
        }
    }

    func processWalletRequest(_ id: UUID, approve: Bool) {
        if let index = walletRequests.firstIndex(where: { $0.id == id }) {
            walletRequests[index].status = approve ? .approved : .rejected
        }
        remote("Updated") { try await self.api.rpc("process_wallet_request", ["p_request": id.uuidString, "p_approve": approve]) }
    }

    var pendingWalletRequests: [WalletRequest] { walletRequests.filter { $0.status == .pending } }

    var myWalletRequests: [WalletRequest] {
        guard let id = currentUser?.id else { return [] }
        return walletRequests.filter { $0.userID == id }
    }

    @MainActor
    func liveChangePassword(current: String, new: String) async throws {
        guard let user = currentUser else { return }
        do {
            try await api.signIn(email: user.email, password: current)
        } catch {
            throw PasswordError.wrongCurrent
        }
        try await api.updatePassword(new)
        showToast("Password updated")
    }

    func liveUpdateProfile(avatar: Data?, avatarChanged: Bool, phoneCountry: PhoneCountry, phone: String, email: String) {
        guard let userID = api.session?.userID else { return }
        remote("Saved") {
            var fields: [String: String] = ["phone_country": phoneCountry.rawValue, "phone": phone]
            if avatarChanged {
                let path = "\(userID.uuidString.lowercased()).jpg"
                if let avatar {
                    try await self.api.upload(bucket: "avatars", path: path, data: avatar, contentType: "image/jpeg")
                    // A new file name each time so cached copies refresh.
                    fields["avatar_url"] = path + "?v=\(Int(Date().timeIntervalSince1970))"
                } else {
                    fields["avatar_url"] = ""
                }
            }
            try await self.api.update("profiles", fields, filter: ["id": "eq.\(userID)"])
        }
    }

    // MARK: Commissions (admin)

    func addCommission(agentID: UUID, plateNumber: String, amount: Int, status: CommissionStatus) {
        let item = Commission(id: UUID(), agentID: agentID, plateNumber: plateNumber, amount: amount, status: status, date: .now)
        commissions.insert(item, at: 0)
        let row = CommissionWrite(id: item.id, agentId: agentID, plateNumber: plateNumber, amount: amount, status: status.rawValue)
        remote("Saved") { try await self.api.insert("commissions", row) }
    }

    func setCommissionStatus(_ status: CommissionStatus, for id: UUID) {
        guard let index = commissions.firstIndex(where: { $0.id == id }) else { return }
        commissions[index].status = status
        remote("Updated") { try await self.api.update("commissions", ["status": status.rawValue], filter: ["id": "eq.\(id)"]) }
    }

    func deleteCommission(_ id: UUID) {
        commissions.removeAll { $0.id == id }
        remote("Deleted") { try await self.api.delete("commissions", filter: ["id": "eq.\(id)"]) }
    }

    // MARK: Delete account

    enum DeleteAccountError: Error { case adminAccount, hasBalance, pendingRequests, openOrders, pendingCommissions, failed }

    /// Permanently deletes the signed-in account (App Store rule 5.1.1(v)).
    @MainActor
    func deleteAccount() async throws {
        guard let user = currentUser else { return }
        guard user.role != .admin else { throw DeleteAccountError.adminAccount }
        guard isLive else {
            users.removeAll { $0.id == user.id }
            signOut()
            return
        }
        if let token = PushManager.shared.deviceToken { _ = try? await api.rpc("unregister_device", ["p_token": token]) }
        _ = try? await api.remove(bucket: "avatars", paths: ["\(user.id.uuidString.lowercased()).jpg"])
        do {
            try await api.rpc("delete_my_account")
        } catch let error as SupabaseError {
            switch error.raised.name {
            case "adminAccount": throw DeleteAccountError.adminAccount
            case "hasBalance": throw DeleteAccountError.hasBalance
            case "pendingRequests": throw DeleteAccountError.pendingRequests
            case "openOrders": throw DeleteAccountError.openOrders
            case "pendingCommissions": throw DeleteAccountError.pendingCommissions
            default: throw DeleteAccountError.failed
            }
        }
        consentLog[user.username.lowercased()] = nil
        UserDefaults.standard.set(consentLog, forKey: "consentLog")
        signOut()
        showToast("Account deleted")
    }

    // MARK: Mapping

    static func user(_ row: DBProfile) -> AppUser {
        var user = AppUser(id: row.id, name: row.name.isEmpty ? row.username : row.name, username: row.username, password: "",
                           phone: row.phone, email: row.email, role: UserRole(rawValue: row.role) ?? .customer,
                           agentCode: row.agentCode, referrerCode: row.referrerCode, state: row.state, joinedAt: row.joinedAt)
        user.isActive = row.isActive
        user.phoneCountry = PhoneCountry(rawValue: row.phoneCountry) ?? .malaysia
        user.walletID = row.walletId
        return user
    }

    private static func plate(_ row: DBPlate) -> Plate {
        Plate(id: row.id, number: row.number, price: row.price, status: PlateStatus(rawValue: row.status) ?? .available,
              isFeatured: row.isFeatured, listedAt: row.listedAt, views: row.views, note: row.note)
    }

    /// `keeping`: bids already loaded for this auction (history beyond the snapshot's top 10).
    private static func auction(_ row: DBAuction, keeping existing: [Bid] = []) -> Auction {
        var byID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for bid in row.bids ?? [] {
            byID[bid.id] = Bid(id: bid.id, userID: bid.userId, bidderName: bid.bidderName, amount: bid.amount, placedAt: bid.placedAt)
        }
        let bids = byID.values.sorted { ($0.amount, $0.placedAt) > ($1.amount, $1.placedAt) }
        var auction = Auction(id: row.id, plateNumber: row.plateNumber, startingPrice: row.startingPrice,
                              increment: row.increment, startsAt: row.startsAt, endsAt: row.endsAt, bids: bids)
        auction.closedManually = row.closedManually
        auction.deposit = row.deposit
        auction.bidCount = row.bidCount ?? bids.count
        return auction
    }

    private static func application(_ row: DBApplication, cached: [UUID: Data]) -> PlateApplication {
        let attachments = (row.attachments ?? []).map { item in
            Attachment(id: item.id, slot: DocumentSlot(rawValue: item.slot) ?? .photo, data: cached[item.id] ?? Data(),
                       isPDF: item.isPdf, fileName: item.fileName, path: item.path)
        }
        var app = PlateApplication(id: row.id, kind: ApplicationKind(rawValue: row.kind) ?? .buy,
                                   status: ApplicationStatus(rawValue: row.status) ?? .pending,
                                   plateNumber: row.plateNumber, name: row.name, phone: row.phone, email: row.email,
                                   amount: row.amount, remark: row.remark, state: row.state, social: row.social,
                                   referrerCode: row.referrerCode, attachments: attachments, userID: row.userId,
                                   createdAt: row.createdAt)
        app.orderNumber = row.orderNumber ?? ""
        app.auctionID = row.auctionId
        app.invoiceNumber = row.invoiceNumber
        app.completedAt = row.completedAt
        return app
    }

    /// Non-admins only see their own entry; the rest count as outside participants.
    private static func pool(_ row: DBPool, entries rows: [DBEntry]) -> PrizePool {
        var entries = rows.map { PrizeEntry(id: $0.id, userID: $0.userId, code: $0.code, joinedAt: $0.joinedAt) }
        if let id = row.winnerEntryId, let userID = row.winnerUserId, !entries.contains(where: { $0.id == id }) {
            entries.append(PrizeEntry(id: id, userID: userID, code: row.winnerCode ?? "", joinedAt: row.drawnAt ?? row.drawAt))
        }
        var pool = PrizePool(id: row.id, plateNumber: row.plateNumber, value: row.value, capacity: row.capacity,
                             baseParticipants: max(0, row.baseParticipants + row.entriesCount - entries.count),
                             entries: entries, drawAt: row.drawAt, lastJoinAt: row.lastJoinAt, entryFee: row.entryFee)
        pool.winnerEntryID = row.winnerEntryId
        pool.drawnAt = row.drawnAt
        pool.winnerOrderNumber = row.winnerOrderNumber
        pool.refundedAt = row.refundedAt
        pool.entriesCount = row.entriesCount
        return pool
    }

    private static func transaction(_ row: DBTransaction) -> WalletTransaction {
        WalletTransaction(id: row.id, walletID: row.walletId, amount: row.amount, date: row.createdAt,
                          from: row.fromAccount, to: row.toAccount, transactionNumber: row.transactionNumber,
                          receiptNumber: row.receiptNumber, purpose: TransactionPurpose(rawValue: row.purpose) ?? .topUp,
                          note: row.note)
    }

    private static func notification(_ row: DBNotification) -> AppNotification? {
        let plate = row.plate ?? ""
        let kind: AppNotification.Kind
        switch row.kind {
        case "auctionEnding": kind = .auctionEnding(plate: plate)
        case "outbid": kind = .outbid(plate: plate)
        case "orderUpdate": kind = .orderUpdate(order: row.orderNumber ?? plate)
        case "prizePool": kind = .prizePool(plate: plate)
        case "walletTopUp": kind = .walletTopUp(amount: row.amount ?? 0)
        case "newListing": kind = .newListing(plate: plate)
        case "topUpRejected": kind = .topUpRejected(amount: row.amount ?? 0)
        case "refundApproved": kind = .refundApproved(amount: row.amount ?? 0)
        case "refundRejected": kind = .refundRejected(amount: row.amount ?? 0)
        case "prizeRefund": kind = .prizeRefund(plate: plate, amount: row.amount ?? 0)
        case "depositForfeited": kind = .depositForfeited(plate: plate, amount: row.amount ?? 0)
        default: return nil
        }
        return AppNotification(id: row.id, kind: kind, date: row.createdAt, isRead: row.isRead)
    }
}

extension View {
    /// Live mode: load on launch, refresh every 60 s and when returning to the app; show server errors.
    /// Auction prices between refreshes come from Realtime (see AuctionRealtime).
    func liveSync() -> some View { modifier(LiveSyncModifier()) }
}

private struct LiveSyncModifier: ViewModifier {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task {
                guard store.isLive else { return }
                await store.startLive()
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    await store.refresh()
                }
            }
            .task(id: store.currentUser?.id) { store.setUpPush() }
            .onChange(of: store.unreadNotifications) { _, count in
                if store.isLive { PushManager.shared.setBadge(count) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active, store.isLive { Task { await store.refresh() } }
            }
            .overlay(alignment: .top) {
                if let toast = store.toast {
                    ToastView(key: toast.key)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task(id: toast.id) {
                            try? await Task.sleep(for: .seconds(2))
                            withAnimation(.snappy) { if store.toast?.id == toast.id { store.toast = nil } }
                        }
                }
            }
            .sensoryFeedback(.success, trigger: store.toast?.id) { _, new in new != nil }
            .alert(Text("Something went wrong"), isPresented: Binding(get: { store.backendError != nil },
                                                                     set: { if !$0 { store.backendError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: store.backendError ?? "")
            }
    }
}

struct Toast: Equatable {
    let id = UUID()
    var key: String
}

private struct ToastView: View {
    let key: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.green, in: Circle())
            Text(LocalizedStringKey(key)).font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
