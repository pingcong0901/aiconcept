import SwiftUI
import Observation

/// Single source of truth for the app. Backed by in-memory sample data for now;
/// swap the bodies of these methods for API calls when the backend is ready.
@Observable
final class AppStore {
    var users: [AppUser]
    var plates: [Plate]
    var auctions: [Auction]
    var applications: [PlateApplication]
    var commissions: [Commission]
    var prizePool: PrizePool?

    var currentUser: AppUser?

    // UI routing shared across tabs
    var selectedTab: AppTab = .home
    var marketPath: [MarketRoute] = []
    var formRequest: FormRequest?
    var isShowingSignIn = false

    init(data: SampleData = .make()) {
        users = data.users
        plates = data.plates
        auctions = data.auctions
        applications = data.applications
        commissions = data.commissions
        prizePool = data.prizePool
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

    enum RegisterError: Error { case usernameTaken, invalid }

    func register(name: String, phone: String, username: String, password: String, referrer: String) throws {
        let username = username.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !phone.isEmpty, username.count >= 3, password.count >= 4 else { throw RegisterError.invalid }
        guard !users.contains(where: { $0.username.lowercased() == username.lowercased() }) else { throw RegisterError.usernameTaken }
        let user = AppUser(id: UUID(), name: name, username: username, password: password, phone: phone, email: "",
                           role: .customer, agentCode: nil,
                           referrerCode: referrer.isEmpty ? nil : referrer.uppercased(),
                           state: "", joinedAt: .now)
        users.append(user)
        withAnimation(.snappy) { currentUser = user }
    }

    func signOut() {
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

    var myPrizeEntry: PrizeEntry? {
        guard let user = currentUser else { return nil }
        return prizePool?.entries.first { $0.userID == user.id }
    }

    /// Joins the current pool and returns the participation code (existing one if already joined).
    func joinPrizePool() -> PrizeEntry? {
        guard let user = currentUser, var pool = prizePool else { return nil }
        if let existing = pool.entries.first(where: { $0.userID == user.id }) { return existing }
        guard !pool.isFull, !pool.isDrawn() else { return nil }
        let entry = PrizeEntry(id: UUID(), userID: user.id, code: Self.makeParticipationCode(), joinedAt: .now)
        pool.entries.append(entry)
        prizePool = pool
        return entry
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
        if let index = plates.firstIndex(where: { $0.id == plate.id }) {
            plates[index] = plate
        } else {
            plates.insert(plate, at: 0)
        }
    }

    func setStatus(_ status: PlateStatus, for plateID: UUID) {
        guard let index = plates.firstIndex(where: { $0.id == plateID }) else { return }
        plates[index].status = status
    }

    func deletePlate(_ plateID: UUID) {
        plates.removeAll { $0.id == plateID }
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

    func placeBid(on auctionID: UUID, amount: Int) throws {
        guard let user = currentUser else { throw BidError.signedOut }
        guard user.role != .admin else { throw BidError.notAllowed }
        guard let index = auctions.firstIndex(where: { $0.id == auctionID }) else { throw BidError.notLive }
        let auction = auctions[index]
        guard auction.status() == .live else { throw BidError.notLive }
        guard amount >= auction.minimumNextBid else { throw BidError.tooLow(minimum: auction.minimumNextBid) }
        let bid = Bid(id: UUID(), userID: user.id, bidderName: user.name, amount: amount, placedAt: .now)
        auctions[index].bids.insert(bid, at: 0)
    }

    func save(_ auction: Auction) {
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

    func submit(_ application: PlateApplication) {
        var application = application
        application.userID = currentUser?.id
        if application.referrerCode.isEmpty, let user = currentUser {
            // Agents get credit for what they submit; customers for who referred them.
            application.referrerCode = user.agentCode ?? user.referrerCode ?? ""
        }
        applications.insert(application, at: 0)
    }

    func setStatus(_ status: ApplicationStatus, for applicationID: UUID) {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return }
        applications[index].status = status
    }

    /// Approved sell application → new market listing.
    func publishToMarket(_ applicationID: UUID) {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return }
        let app = applications[index]
        save(Plate(id: UUID(), number: app.plateNumber.uppercased(), price: app.amount ?? 0, status: .available,
                   isFeatured: false, listedAt: .now, views: 0, note: ""))
        applications[index].status = .completed
    }

    /// Approved agent application → agent account with a fresh agent code.
    @discardableResult
    func createAgent(from applicationID: UUID) -> AppUser? {
        guard let index = applications.firstIndex(where: { $0.id == applicationID }) else { return nil }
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
        if role == .agent, users[index].agentCode == nil {
            users[index].agentCode = nextAgentCode()
        }
    }

    func toggleActive(_ userID: UUID) {
        guard let index = users.firstIndex(where: { $0.id == userID }) else { return }
        users[index].isActive.toggle()
    }
}
