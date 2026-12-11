import SwiftUI

/// Shown once when an auction or prize pool the user took part in has ended.
struct ResultNotice: Identifiable, Hashable {
    enum Kind: Hashable {
        case auctionWon(amount: Int, orderNumber: String)
        case auctionLost
        case prizeWon(orderNumber: String)
        case prizeLost
    }

    /// Key stored in `AppStore.seenResults`.
    let id: String
    let plateNumber: String
    let kind: Kind

    var isWin: Bool {
        switch kind {
        case .auctionWon, .prizeWon: true
        case .auctionLost, .prizeLost: false
        }
    }
}

extension AppStore {
    /// The next ended auction / drawn prize pool result the signed-in user hasn't seen yet.
    func nextResultNotice(at now: Date = .now) -> ResultNotice? {
        guard let user = currentUser else { return nil }
        createWinningOrders(at: now)
        for auction in auctions where auction.status(at: now) == .ended && auction.bids.contains(where: { $0.userID == user.id }) {
            let key = "auction-\(auction.id.uuidString)-\(user.id.uuidString)"
            guard !seenResults.contains(key) else { continue }
            if let leader = auction.leader, leader.userID == user.id {
                // Live: wait until the server has created the winning order.
                if isLive, winningOrder(for: auction) == nil { continue }
                let order = winningOrder(for: auction)?.orderNumber ?? ""
                return ResultNotice(id: key, plateNumber: auction.plateNumber,
                                    kind: .auctionWon(amount: leader.amount, orderNumber: order))
            }
            return ResultNotice(id: key, plateNumber: auction.plateNumber, kind: .auctionLost)
        }
        if let pool = prizePool, pool.drawnAt != nil, pool.entries.contains(where: { $0.userID == user.id }) {
            let key = "prize-\(pool.id.uuidString)-\(user.id.uuidString)"
            if !seenResults.contains(key) {
                if pool.winner?.userID == user.id {
                    return ResultNotice(id: key, plateNumber: pool.plateNumber,
                                        kind: .prizeWon(orderNumber: pool.winnerOrderNumber ?? ""))
                }
                return ResultNotice(id: key, plateNumber: pool.plateNumber, kind: .prizeLost)
            }
        }
        return nil
    }

    func markSeen(_ notice: ResultNotice) {
        seenResults.insert(notice.id)
        UserDefaults.standard.set(Array(seenResults), forKey: "seenResults")
    }
}

extension View {
    /// Watches for auction / prize results and pops them up one at a time.
    func resultNotices() -> some View { modifier(ResultNoticeModifier()) }
}

private struct ResultNoticeModifier: ViewModifier {
    @Environment(AppStore.self) private var store
    @State private var notice: ResultNotice?

    /// Screenshots launch straight into a demo user; don't cover them with history.
    private var isEnabled: Bool { UserDefaults.standard.string(forKey: "demoUser") == nil }

    func body(content: Content) -> some View {
        content
            .task(id: store.currentUser?.id) {
                guard isEnabled else { return }
                while !Task.isCancelled {
                    if notice == nil, let next = store.nextResultNotice() {
                        store.markSeen(next)
                        notice = next
                    }
                    try? await Task.sleep(for: .seconds(5))
                }
            }
            .sheet(item: $notice) { notice in
                ResultNoticeView(notice: notice) { self.notice = nil }
            }
    }
}

struct ResultNoticeView: View {
    let notice: ResultNotice
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: notice.isWin ? "trophy.fill" : "flag.checkered")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(notice.isWin ? Color.white : Color.primary)
                .frame(width: 64, height: 64)
                .background(notice.isWin ? AnyShapeStyle(Color.orange.gradient) : AnyShapeStyle(Color(.secondarySystemBackground)),
                            in: Circle())
                .padding(.top, 8)

            PlateView(number: notice.plateNumber, size: .large)

            message

            Spacer(minLength: 0)

            Button("Done", action: onDone)
                .buttonStyle(.capsule(.accent))
        }
        .padding(24)
        .presentationDetents([.height(notice.isWin ? 540 : 430)])
        .presentationCornerRadius(32)
        .presentationBackground(Color(.systemBackground))
        .interactiveDismissDisabled()
    }

    @ViewBuilder
    private var message: some View {
        switch notice.kind {
        case let .auctionWon(amount, orderNumber):
            win(title: Text("Congratulations! You won \(notice.plateNumber) with \(amount.ringgit)"),
                orderLabel: "Your winning order number", orderNumber: orderNumber)
        case let .prizeWon(orderNumber):
            win(title: Text("Congratulations! You won the prize \(notice.plateNumber)"),
                orderLabel: "Your prize order number", orderNumber: orderNumber)
        case .auctionLost:
            lost(title: "You have been outbid. This auction has ended and you did not win.",
                 subtitle: "Thanks for taking part. Better luck next time!")
        case .prizeLost:
            lost(title: "This prize pool has ended and you did not win. Better luck next time!", subtitle: nil)
        }
    }

    private func win(title: Text, orderLabel: LocalizedStringKey, orderNumber: String) -> some View {
        VStack(spacing: 18) {
            title
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 6) {
                Text(orderLabel).font(.subheadline).foregroundStyle(.secondary)
                Text(verbatim: orderNumber.isEmpty ? "—" : orderNumber)
                    .font(.title2.weight(.bold))
                    .monospaced()
                    .textSelection(.enabled)
            }
            Text("We will contact you within 24 hours quoting this order number. Please make sure the phone number linked to your account has WhatsApp. If anyone contacts you without an order number, please be careful: they are not our official customer service.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func lost(title: LocalizedStringKey, subtitle: LocalizedStringKey?) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
    }
}
