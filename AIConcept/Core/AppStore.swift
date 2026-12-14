import SwiftUI
import Observation

/// Single source of truth for the app. Live mode reads and writes Supabase (see AppStore+Backend);
/// demo mode (screenshots, `-demoUser`) runs on in-memory sample data.
@Observable
final class AppStore {
    /// True when backed by Supabase; false for the sample-data demo.
    let isLive: Bool
    /// Last server error, shown as an alert.
    var backendError: String?
    var walletRequests: [WalletRequest] = []
    /// Avatar files by storage path.
    var avatarCache: [String: Data] = [:]
    /// Live mode: a saved session is being restored at launch (show a loader, not the sign-in page).
    var isRestoringSession = false
    /// Confirmation toast after a save.
    var toast: Toast?

    var users: [AppUser]
    var plates: [Plate]
    var auctions: [Auction]
    var applications: [PlateApplication]
    var commissions: [Commission]
    var prizePools: [PrizePool]
    var transactions: [WalletTransaction]
    var notifications: [AppNotification]
    var holds: [DepositHold]
    /// Auction / prize results the user has already been shown ("auction-<id>-<user>").
    var seenResults: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "seenResults") ?? [])

    var currentUser: AppUser?

    /// Legal consents: username → "doc@version" → time agreed (policy 20.1 record).
    var consentLog: [String: [String: Date]] =
        (UserDefaults.standard.dictionary(forKey: "consentLog") as? [String: [String: Date]]) ?? [:]

    // UI routing shared across tabs
    var selectedTab: AppTab = .home
    var marketPath: [MarketRoute] = []
    var formRequest: FormRequest?
    var isShowingSignIn = false

    /// `nil` data = live mode, starting empty until the server answers.
    init(data: SampleData? = .make()) {
        isLive = data == nil
        isRestoringSession = data == nil && SupabaseClient.shared.isSignedIn
        let data = data ?? SampleData(users: [], plates: [], auctions: [], applications: [], commissions: [],
                                      prizePools: [], transactions: [], notifications: [], holds: [])
        users = data.users
        plates = data.plates
        auctions = data.auctions
        applications = data.applications
        commissions = data.commissions
        prizePools = data.prizePools
        transactions = data.transactions
        notifications = data.notifications
        holds = data.holds
        // Give sample applications order numbers, oldest first.
        for index in applications.indices.sorted(by: { applications[$0].createdAt < applications[$1].createdAt })
        where applications[index].orderNumber.isEmpty {
            applications[index].orderNumber = nextOrderNumber(for: applications[index].kind, on: applications[index].createdAt)
        }
        for index in applications.indices.reversed() where applications[index].status == .completed {
            issueInvoice(at: index, on: applications[index].createdAt)
        }
        createWinningOrders()
    }

    // MARK: Session

    var role: UserRole { currentUser?.role ?? .customer }
    var isSignedIn: Bool { currentUser != nil }

    @discardableResult
    func signIn(username: String, password: String) -> Bool {
        let name = username.trimmingCharacters(in: .whitespaces).lowercased()
        guard let user = users.first(where: { $0.username.lowercased() == name && $0.password == password && $0.isActive })
        else { return false }
        withAnimation(.snappy) {
            currentUser = user
            selectedTab = .home
        }
        return true
    }

    /// Sign in with email and password (demo: email or username).
    @MainActor
    func signIn(email: String, password: String) async -> Bool {
        if isLive {
            let ok = await liveSignIn(email: email, password: password)
            if ok { withAnimation(.snappy) { selectedTab = .home } }
            return ok
        }
        let login = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard let user = users.first(where: {
            ($0.email.lowercased() == login || $0.username.lowercased() == login) && $0.password == password && $0.isActive
        }) else { return false }
        withAnimation(.snappy) {
            currentUser = user
            selectedTab = .home
        }
        return true
    }

    enum RegisterError: Error {
        case invalidUsername, usernameTaken, invalidPhone, invalidEmail, emailTaken
        case passwordTooShort, passwordMismatch, invalidInviteCode, failed
    }

    static func isValidUsername(_ name: String) -> Bool {
        name.count >= 3 && name.allSatisfy { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "_" }
    }

    static func isValidEmail(_ email: String) -> Bool {
        let parts = email.split(separator: "@")
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !email.contains(" ")
    }

    @MainActor
    func register(username: String, country: PhoneCountry, phone: String, email: String,
                  password: String, confirm: String, inviteCode: String) async throws {
        let username = username.trimmingCharacters(in: .whitespaces)
        let email = email.trimmingCharacters(in: .whitespaces).lowercased()
        let code = inviteCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard Self.isValidUsername(username) else { throw RegisterError.invalidUsername }
        guard !users.contains(where: { $0.username.lowercased() == username.lowercased() }) else { throw RegisterError.usernameTaken }
        guard phone.filter(\.isNumber).count >= 7 else { throw RegisterError.invalidPhone }
        guard Self.isValidEmail(email) else { throw RegisterError.invalidEmail }
        guard !users.contains(where: { $0.email.lowercased() == email }) else { throw RegisterError.emailTaken }
        guard password.count >= 6 else { throw RegisterError.passwordTooShort }
        guard password == confirm else { throw RegisterError.passwordMismatch }
        if isLive {
            try await liveRegister(username: username, country: country, phone: phone, email: email,
                                   password: password, inviteCode: code)
            return
        }
        // Agent codes and the admin's customer code make a customer; the admin's agent code makes an agent.
        let joinsAsAgent: Bool
        if users.contains(where: { $0.agentCode?.uppercased() == code || $0.customerInviteCode?.uppercased() == code }) {
            joinsAsAgent = false
        } else if users.contains(where: { $0.agentInviteCode?.uppercased() == code }) {
            joinsAsAgent = true
        } else {
            throw RegisterError.invalidInviteCode
        }
        var user = AppUser(id: UUID(), name: username, username: username, password: password, phone: phone, email: email,
                           role: joinsAsAgent ? .agent : .customer, agentCode: joinsAsAgent ? nextAgentCode() : nil,
                           referrerCode: code, state: "", joinedAt: .now)
        user.phoneCountry = country
        user.walletID = WalletID.make()
        users.append(user)
        recordConsent(ConsentGroup.account(for: user.role), username: user.username)
        withAnimation(.snappy) { currentUser = user }
    }

    func isAgentInviteCode(_ code: String) -> Bool {
        let code = code.trimmingCharacters(in: .whitespaces).uppercased()
        return !code.isEmpty && users.contains { $0.agentInviteCode?.uppercased() == code }
    }

    /// Whether an invite code makes the new account an agent (needs the agent rules).
    func checkAgentInviteCode(_ code: String) async -> Bool {
        isLive ? await liveIsAgentInviteCode(code) : isAgentInviteCode(code)
    }

    func signOut() {
        if isLive {
            // Stop pushes for this account on this device, then end the session.
            if let token = PushManager.shared.deviceToken { api.rpcDetached("unregister_device", ["p_token": token]) }
            PushManager.shared.setBadge(0)
            api.signOut()
            resetSnapshot()
            users = []
            applications = []
            holds = []
            transactions = []
            notifications = []
            commissions = []
            walletRequests = []
        }
        withAnimation(.snappy) {
            currentUser = nil
            selectedTab = .home
        }
    }

    /// Returns true when signed in; otherwise presents the sign-in sheet.
    func requireSignIn() -> Bool {
        if isSignedIn { return true }
        isShowingSignIn = true
        return false
    }

    func present(_ kind: ApplicationKind, plateNumber: String = "") {
        formRequest = FormRequest(kind: kind, plateNumber: plateNumber)
    }

    /// Jump to a Market page from anywhere (home shortcuts, Me services…).
    func open(_ route: MarketRoute) {
        selectedTab = .market
        marketPath = [route]
    }

    /// Market pages for sell / consign / keep / buy; the old form for agent sign-ups.
    func start(_ kind: ApplicationKind) {
        switch kind {
        case .sell: open(.sell)
        case .consign: open(.consign)
        case .keep: open(.keep)
        case .buy: open(.buy)
        case .agent: present(.agent)
        }
    }

    // MARK: Prize pool

    func prizePool(_ id: UUID) -> PrizePool? { prizePools.first { $0.id == id } }

    /// Pools in one tab, soonest first (ended: latest first).
    func prizePools(_ status: PrizePoolStatus, at now: Date = .now) -> [PrizePool] {
        let list = prizePools.filter { $0.status(at: now) == status }
        switch status {
        case .open: return list.sorted { $0.lastJoinAt < $1.lastJoinAt }
        case .awaitingDraw: return list.sorted { $0.drawAt < $1.drawAt }
        case .ended: return list.sorted { ($0.drawnAt ?? $0.refundedAt ?? $0.drawAt) > ($1.drawnAt ?? $1.refundedAt ?? $1.drawAt) }
        }
    }

    func myPrizeEntry(in pool: PrizePool) -> PrizeEntry? {
        guard let user = currentUser else { return nil }
        return pool.entries.first { $0.userID == user.id }
    }

    /// Joins a pool, paying the entry fee from the wallet. Returns the existing entry if already joined.
    @MainActor
    func joinPrizePool(_ poolID: UUID, at now: Date = .now) async throws -> PrizeEntry? {
        guard let user = currentUser, let index = prizePools.firstIndex(where: { $0.id == poolID }) else { return nil }
        var pool = prizePools[index]
        if let existing = pool.entries.first(where: { $0.userID == user.id }) { return existing }
        if isLive { return try await liveJoinPrizePool(pool) }
        guard !pool.isDrawn(at: now), !pool.isClosed(at: now), pool.refundedAt == nil else { throw PrizePoolError.closed }
        guard !pool.isFull else { throw PrizePoolError.full }
        guard availableBalance >= pool.entryFee else { throw PrizePoolError.insufficientBalance(fee: pool.entryFee) }
        if pool.entryFee > 0 {
            _ = record(-pool.entryFee, wallet: user.walletID, from: user.walletID, to: WalletID.platform,
                       purpose: .prizePool, note: pool.plateNumber)
        }
        let entry = PrizeEntry(id: UUID(), userID: user.id, code: Self.makeParticipationCode(), joinedAt: now)
        pool.entries.append(entry)
        prizePools[index] = pool
        return entry
    }

    /// Admin: update a pool that has not been drawn (`id`), or create a new one (`id` nil).
    func savePrizePool(id: UUID?, plateNumber: String, capacity: Int, value: Int, drawAt: Date, lastJoinAt: Date, entryFee: Int) {
        liveSavePool(id: id, plateNumber: plateNumber, capacity: capacity, value: value,
                     drawAt: drawAt, lastJoinAt: lastJoinAt, entryFee: entryFee)
        if let id, let index = prizePools.firstIndex(where: { $0.id == id }) {
            prizePools[index].plateNumber = plateNumber
            prizePools[index].capacity = capacity
            prizePools[index].value = value
            prizePools[index].drawAt = drawAt
            prizePools[index].lastJoinAt = lastJoinAt
            prizePools[index].entryFee = entryFee
        } else if !isLive {
            prizePools.append(PrizePool(id: UUID(), plateNumber: plateNumber, value: value, capacity: capacity,
                                        baseParticipants: 0, entries: [], drawAt: drawAt,
                                        lastJoinAt: lastJoinAt, entryFee: entryFee))
        }
    }

    /// Admin: pick a random participant of a pool as the winner.
    @MainActor
    @discardableResult
    func drawPrizePool(_ poolID: UUID) async -> PrizeEntry? {
        guard let index = prizePools.firstIndex(where: { $0.id == poolID }) else { return nil }
        if isLive { return await liveDrawPrizePool(prizePools[index]) }
        var pool = prizePools[index]
        guard pool.drawnAt == nil, let winner = pool.entries.randomElement() else { return nil }
        pool.winnerEntryID = winner.id
        pool.drawnAt = .now
        pool.winnerOrderNumber = "DP-\(Self.orderDateFormatter.string(from: .now))-0001"
        prizePools[index] = pool
        return winner
    }

    func user(_ id: UUID) -> AppUser? { users.first { $0.id == id } }

    // MARK: Legal consents

    private static func consentKey(_ doc: LegalDoc) -> String { "\(doc.rawValue)@\(LegalDoc.version)" }

    func consentDate(_ doc: LegalDoc) -> Date? {
        guard let user = currentUser else { return nil }
        return consentLog[user.username.lowercased()]?[Self.consentKey(doc)]
    }

    func hasAccepted(_ groups: [ConsentGroup]) -> Bool {
        groups.allSatisfy { $0.documents.allSatisfy { consentDate($0) != nil } }
    }

    func recordConsent(_ groups: [ConsentGroup], username: String? = nil) {
        guard let name = (username ?? currentUser?.username)?.lowercased() else { return }
        var log = consentLog[name] ?? [:]
        for doc in groups.flatMap(\.documents) { log[Self.consentKey(doc)] = .now }
        consentLog[name] = log
        UserDefaults.standard.set(consentLog, forKey: "consentLog")
        if isLive { liveSaveConsents(groups.flatMap(\.documents)) }
    }

    /// The account consents the signed-in user still has to give.
    var missingAccountConsents: [ConsentGroup] {
        guard let user = currentUser else { return [] }
        return ConsentGroup.account(for: user.role).filter { !hasAccepted([$0]) }
    }

    /// Runs `action` now if already agreed, otherwise asks first.
    func withConsent(_ groups: [ConsentGroup], request: inout ConsentRequest?, action: @escaping () -> Void) {
        if hasAccepted(groups) { action() } else { request = ConsentRequest(groups: groups, action: action) }
    }

    /// WhatsApp opener sent by admin / agent to a customer about an order.
    func staffWhatsAppURL(to phone: String, orderNumber: String?) -> URL? {
        guard let me = currentUser else { return AppConfig.whatsappURL(phone: phone) }
        let role = AppLanguage.localized(me.role == .admin ? "Admin" : "Agent")
        let format = AppLanguage.localized("Hello, I am the %@ of AI Concept Auto Sdn Bhd. You can call me %@. I am here to help you complete your transaction *%@*.")
        let message = String(format: format, role, me.username, orderNumber ?? "—")
        return AppConfig.whatsappURL(phone: phone, message: message)
    }

    private static func makeParticipationCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return "AI-" + String((0..<6).map { _ in characters.randomElement() ?? "A" })
    }

    // MARK: Plates

    func plate(_ id: UUID) -> Plate? { plates.first { $0.id == id } }

    var featuredPlates: [Plate] {
        plates.filter { $0.isFeatured && $0.status != .sold }.sorted { $0.price > $1.price }
    }

    func save(_ plate: Plate) {
        liveSavePlate(plate)
        if let index = plates.firstIndex(where: { $0.id == plate.id }) {
            plates[index] = plate
        } else {
            plates.insert(plate, at: 0)
        }
    }

    func setStatus(_ status: PlateStatus, for plateID: UUID) {
        guard let index = plates.firstIndex(where: { $0.id == plateID }) else { return }
        plates[index].status = status
        remote("Updated") { try await self.api.update("plates", ["status": status.rawValue], filter: ["id": "eq.\(plateID)"]) }
    }

    func deletePlate(_ plateID: UUID) {
        plates.removeAll { $0.id == plateID }
        remote("Deleted") { try await self.api.delete("plates", filter: ["id": "eq.\(plateID)"]) }
    }

    // MARK: Auctions

    func auction(_ id: UUID) -> Auction? { auctions.first { $0.id == id } }

    func auctions(_ status: AuctionStatus, at now: Date = .now) -> [Auction] {
        let list = auctions.filter { $0.status(at: now) == status }
        switch status {
        case .live: return list.sorted { $0.endsAt < $1.endsAt }
        case .upcoming: return list.sorted { $0.startsAt < $1.startsAt }
        case .ended: return list.sorted { $0.endsAt > $1.endsAt }
        }
    }

    @MainActor
    func placeBid(on auctionID: UUID, amount: Int) async throws {
        guard let user = currentUser else { throw BidError.signedOut }
        if isLive { return try await livePlaceBid(on: auctionID, amount: amount) }
        guard user.role != .admin else { throw BidError.notAllowed }
        guard let index = auctions.firstIndex(where: { $0.id == auctionID }) else { throw BidError.notLive }
        let auction = auctions[index]
        guard auction.status() == .live else { throw BidError.notLive }
        guard amount >= auction.minimumNextBid else { throw BidError.tooLow(minimum: auction.minimumNextBid) }
        // First bid on this auction freezes the deposit.
        let hasHold = holds.contains { $0.userID == user.id && $0.auctionID == auctionID }
        if !hasHold, auction.deposit > 0 {
            guard availableBalance >= auction.deposit else { throw BidError.insufficientDeposit(deposit: auction.deposit) }
            holds.append(DepositHold(id: UUID(), userID: user.id, auctionID: auctionID, amount: auction.deposit, frozenAt: .now))
        }
        let bid = Bid(id: UUID(), userID: user.id, bidderName: user.name, amount: amount, placedAt: .now)
        auctions[index].bids.insert(bid, at: 0)
    }

    func save(_ auction: Auction) {
        liveSaveAuction(auction)
        if let index = auctions.firstIndex(where: { $0.id == auction.id }) {
            auctions[index] = auction
        } else {
            auctions.append(auction)
        }
    }

    func closeAuction(_ auctionID: UUID) {
        guard let index = auctions.firstIndex(where: { $0.id == auctionID }) else { return }
        auctions[index].closedManually = true
        auctions[index].endsAt = min(auctions[index].endsAt, .now)
        if isLive {
            remote("Updated") { try await self.api.rpc("close_auction", ["p_auction": auctionID.uuidString]) }
            return
        }
        createWinningOrders()
    }

    // MARK: Auction deposits

    /// Order the winner completes to unfreeze the deposit.
    func winningOrder(for auction: Auction) -> PlateApplication? {
        applications.first { $0.auctionID == auction.id }
    }

    func holdState(_ hold: DepositHold, at now: Date = .now) -> HoldState {
        guard let auction = auction(hold.auctionID) else { return .released }
        if auction.status(at: now) != .ended { return .bidding }
        guard auction.leader?.userID == hold.userID else { return .released }
        return winningOrder(for: auction)?.status == .completed ? .released : .wonAwaitingOrder
    }

    func hold(on auctionID: UUID) -> DepositHold? {
        guard let user = currentUser else { return nil }
        return holds.first { $0.userID == user.id && $0.auctionID == auctionID }
    }

    /// The signed-in user's deposits that are still frozen, newest first.
    var myActiveHolds: [DepositHold] {
        guard let user = currentUser else { return [] }
        return holds.filter { $0.userID == user.id && holdState($0) != .released }.sorted { $0.frozenAt > $1.frozenAt }
    }

    var frozenAmount: Int { myActiveHolds.reduce(0) { $0 + $1.amount } }

    /// Balance minus frozen deposits: what can be refunded or spent.
    var availableBalance: Int { balance - frozenAmount }

    /// Ended auctions with a winner get a BY buy order (once).
    func createWinningOrders(at now: Date = .now) {
        guard !isLive else { return } // the server's finalize_auctions does this
        for auction in auctions where auction.status(at: now) == .ended && winningOrder(for: auction) == nil {
            guard let leader = auction.leader, let userID = leader.userID, let winner = user(userID) else { continue }
            let endedAt = min(auction.endsAt, now)
            var order = PlateApplication(
                id: UUID(), kind: .buy, status: .pending, plateNumber: auction.plateNumber, name: winner.name,
                phone: winner.fullPhone, email: winner.email, amount: leader.amount, remark: "Auction win",
                state: "", social: "", referrerCode: winner.referrerCode ?? "", attachments: [],
                userID: winner.id, createdAt: endedAt)
            order.auctionID = auction.id
            order.orderNumber = nextOrderNumber(prefix: "WB", on: endedAt)
            applications.insert(order, at: 0)
        }
    }

    /// Auctions the signed-in user has bid on, with their best bid.
    var myBids: [MyBid] {
        guard let user = currentUser else { return [] }
        return auctions.compactMap { auction -> MyBid? in
            let mine = auction.bids.filter { $0.userID == user.id }
            guard let best = mine.max(by: { $0.amount < $1.amount }) else { return nil }
            return MyBid(auction: auction, bestBid: best)
        }
        .sorted { $0.bestBid.placedAt > $1.bestBid.placedAt }
    }

    func isLeading(_ auction: Auction) -> Bool {
        guard let user = currentUser else { return false }
        return auction.leader?.userID == user.id
    }

    // MARK: Applications

    func application(_ id: UUID) -> PlateApplication? { applications.first { $0.id == id } }

    @MainActor
    @discardableResult
    func submit(_ application: PlateApplication) async throws -> PlateApplication {
        var application = application
        application.userID = currentUser?.id
        if let user = currentUser {
            if application.name.isEmpty { application.name = user.name }
            if application.phone.isEmpty { application.phone = user.fullPhone }
            if application.email.isEmpty { application.email = user.email }
        }
        if isLive { return try await liveSubmit(application) }
        application.orderNumber = nextOrderNumber(for: application.kind, on: application.createdAt)
        if application.referrerCode.isEmpty, let user = currentUser {
            // Agents get credit for what they submit; customers for who referred them.
            application.referrerCode = user.agentCode ?? user.referrerCode ?? ""
        }
        applications.insert(application, at: 0)
        return application
    }

    /// SL-20261210-0001: prefix by type, date, running number for that type and day.
    private func nextOrderNumber(for kind: ApplicationKind, on date: Date) -> String {
        nextOrderNumber(prefix: kind.orderPrefix, on: date)
    }

    private func nextOrderNumber(prefix code: String, on date: Date) -> String {
        let day = Self.orderDateFormatter.string(from: date)
        let prefix = "\(code)-\(day)-"
        let used = applications.filter { $0.orderNumber.hasPrefix(prefix) }.count
        return prefix + String(format: "%04d", used + 1)
    }

    static let orderDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    func setStatus(_ status: ApplicationStatus, for applicationID: UUID) {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return }
        applications[index].status = status
        if isLive { return liveSetApplicationStatus(status, for: applicationID) }
        if status == .completed { issueInvoice(at: index) }
    }

    /// Completed orders get an invoice number (once): INV-2026-0001, running per year.
    private func issueInvoice(at index: Int, on date: Date = .now) {
        guard applications[index].invoiceNumber == nil else { return }
        let year = Calendar(identifier: .gregorian).component(.year, from: date)
        let prefix = "INV-\(year)-"
        let used = applications.filter { $0.invoiceNumber?.hasPrefix(prefix) == true }.count
        applications[index].invoiceNumber = prefix + String(format: "%04d", used + 1)
        applications[index].completedAt = date
    }

    /// Approved sell application → new market listing.
    func publishToMarket(_ applicationID: UUID) {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return }
        let app = applications[index]
        save(Plate(id: UUID(), number: app.plateNumber.uppercased(), price: app.amount ?? 0, status: .available,
                   isFeatured: false, listedAt: .now, views: 0, note: ""))
        applications[index].status = .completed
        if isLive { return liveSetApplicationStatus(.completed, for: applicationID) }
        issueInvoice(at: index)
    }

    /// Approved agent application → agent account with a fresh agent code.
    @MainActor
    @discardableResult
    func createAgent(from applicationID: UUID) async -> AppUser? {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return nil }
        if isLive {
            guard await livePromoteAgent(applicationID) != nil else { return nil }
            return applications.first { $0.id == applicationID }?.userID.flatMap { self.user($0) }
        }
        let app = applications[index]
        let user = AppUser(id: UUID(), name: app.name, username: nextAgentCode().lowercased(), password: "agent",
                           phone: app.phone, email: app.email, role: .agent, agentCode: nextAgentCode(),
                           referrerCode: app.referrerCode.isEmpty ? nil : app.referrerCode,
                           state: app.state, joinedAt: .now)
        users.append(user)
        applications[index].status = .completed
        return user
    }

    private func nextAgentCode() -> String {
        let numbers = users.compactMap { $0.agentCode?.dropFirst(2) }.compactMap { Int($0) }
        return String(format: "AC%03d", (numbers.max() ?? 0) + 1)
    }

    var myApplications: [PlateApplication] {
        guard let user = currentUser else { return [] }
        return applications.filter { $0.userID == user.id }
    }

    var pendingApplications: [PlateApplication] {
        applications.filter { $0.status == .pending }
    }

    // MARK: Agents

    func leads(for agent: AppUser) -> [PlateApplication] {
        guard let code = agent.agentCode else { return [] }
        return applications.filter { $0.referrerCode.uppercased() == code || $0.userID == agent.id }
    }

    func commissions(for agent: AppUser) -> [Commission] {
        commissions.filter { $0.agentID == agent.id }.sorted { $0.date > $1.date }
    }

    func referrals(for agent: AppUser) -> [AppUser] {
        guard let code = agent.agentCode else { return [] }
        return users.filter { $0.referrerCode?.uppercased() == code }
    }

    // MARK: Users (admin)

    func setRole(_ role: UserRole, for userID: UUID) {
        guard let index = users.firstIndex(where: { $0.id == userID }) else { return }
        users[index].role = role
        if isLive {
            remote("Updated") { try await self.api.rpc("admin_set_role", ["p_user": userID.uuidString, "p_role": role.rawValue]) }
            return
        }
        if role == .agent, users[index].agentCode == nil {
            users[index].agentCode = nextAgentCode()
        }
    }

    func toggleActive(_ userID: UUID) {
        guard let index = users.firstIndex(where: { $0.id == userID }) else { return }
        users[index].isActive.toggle()
        let active = users[index].isActive
        remote("Updated") { try await self.api.update("profiles", ["is_active": active], filter: ["id": "eq.\(userID)"]) }
    }

    // MARK: Profile

    private func updateCurrentUser(_ change: (inout AppUser) -> Void) {
        guard var user = currentUser, let index = users.firstIndex(where: { $0.id == user.id }) else { return }
        change(&user)
        users[index] = user
        currentUser = user
    }

    func updateProfile(avatar: Data?, phoneCountry: PhoneCountry, phone: String, email: String) {
        if isLive {
            liveUpdateProfile(avatar: avatar, avatarChanged: avatar != currentUser?.avatarData,
                              phoneCountry: phoneCountry, phone: phone, email: email)
        }
        updateCurrentUser {
            $0.avatarData = avatar
            $0.phoneCountry = phoneCountry
            $0.phone = phone
            $0.email = email
        }
    }

    enum PasswordError: Error { case wrongCurrent, tooShort, mismatch }

    @MainActor
    func changePassword(current: String, new: String, confirm: String) async throws {
        guard let user = currentUser else { return }
        guard new.count >= 6 else { throw PasswordError.tooShort }
        guard new == confirm else { throw PasswordError.mismatch }
        if isLive { return try await liveChangePassword(current: current, new: new) }
        guard user.password == current else { throw PasswordError.wrongCurrent }
        updateCurrentUser { $0.password = new }
    }

    // MARK: Wallet

    /// Newest first.
    var myTransactions: [WalletTransaction] {
        guard let id = currentUser?.walletID, !id.isEmpty else { return [] }
        return transactions.filter { $0.walletID == id }.sorted { $0.date > $1.date }
    }

    var balance: Int { myTransactions.reduce(0) { $0 + $1.amount } }

    func transaction(_ id: UUID) -> WalletTransaction? { transactions.first { $0.id == id } }

    @discardableResult
    func topUp(_ amount: Int) -> WalletTransaction? {
        guard amount > 0, let wallet = currentUser?.walletID else { return nil }
        return record(amount, wallet: wallet, from: WalletID.bank, to: wallet, purpose: .topUp, note: "FPX")
    }

    @discardableResult
    func refund(_ amount: Int) -> WalletTransaction? {
        guard amount > 0, amount <= availableBalance, let wallet = currentUser?.walletID else { return nil }
        return record(-amount, wallet: wallet, from: wallet, to: WalletID.bank, purpose: .refund, note: "")
    }

    private func record(_ amount: Int, wallet: String, from: String, to: String,
                        purpose: TransactionPurpose, note: String) -> WalletTransaction {
        let tx = WalletTransaction(id: UUID(), walletID: wallet, amount: amount, date: .now, from: from, to: to,
                                   transactionNumber: Self.makeNumber("TX", digits: 8),
                                   receiptNumber: Self.makeNumber("RC", digits: 6),
                                   purpose: purpose, note: note)
        transactions.insert(tx, at: 0)
        if purpose == .topUp {
            notifications.insert(AppNotification(id: UUID(), kind: .walletTopUp(amount: amount), date: .now), at: 0)
        }
        return tx
    }

    static func makeNumber(_ prefix: String, digits: Int, date: Date = .now) -> String {
        prefix + orderDateFormatter.string(from: date) + (0..<digits).map { _ in String(Int.random(in: 0...9)) }.joined()
    }

    // MARK: Notifications

    var unreadNotifications: Int { notifications.filter { !$0.isRead }.count }

    func markRead(_ id: UUID) {
        guard let index = notifications.firstIndex(where: { $0.id == id }) else { return }
        notifications[index].isRead = true
        remote { try await self.api.update("notifications", ["is_read": true], filter: ["id": "eq.\(id)"]) }
    }

    func markAllRead() {
        for index in notifications.indices { notifications[index].isRead = true }
        remote { try await self.api.update("notifications", ["is_read": true], filter: ["is_read": "eq.false"]) }
    }
}
