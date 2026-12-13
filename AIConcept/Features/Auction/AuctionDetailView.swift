import SwiftUI

struct AuctionDetailView: View {
    let auctionID: UUID

    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var isBidding = false
    @State private var isConfirmingClose = false
    @State private var consent: ConsentRequest?

    var body: some View {
        Group { detail }
            .liveAuctionUpdates()
            .task { await store.loadBids(for: auctionID) }
    }

    @ViewBuilder
    private var detail: some View {
        if let auction = store.auction(auctionID) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(auction, now: context.date)
            }
            .sheet(isPresented: $isBidding) {
                PlaceBidSheet(auctionID: auctionID)
                    .presentationDetents([.medium])
                    .presentationCornerRadius(32)
            }
            .consentSheet($consent)
            .confirmationDialog("End this auction now?", isPresented: $isConfirmingClose, titleVisibility: .visible) {
                Button("End Auction", role: .destructive) {
                    withAnimation { store.closeAuction(auctionID) }
                }
            } message: {
                Text("The highest bidder at this moment wins.")
            }
        } else {
            ContentUnavailableView("Auction Not Found", systemImage: "hammer")
        }
    }

    private func content(_ auction: Auction, now: Date) -> some View {
        let status = auction.status(at: now)
        let isLeading = store.isLeading(auction)

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 22) {
                    PlateView(number: auction.plateNumber, size: .hero)
                    VStack(spacing: 6) {
                        StatusPill(title: status.title, tint: status.tint)
                        Group {
                            switch status {
                            case .live:
                                Text(verbatim: Countdown.string(from: now, to: auction.endsAt))
                            case .upcoming:
                                Text(verbatim: Countdown.string(from: now, to: auction.startsAt))
                            case .ended:
                                Text(auction.endsAt, format: .dateTime.day().month().hour().minute())
                            }
                        }
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        Text(status == .upcoming ? LocalizedStringKey("Starts In") : (status == .live ? LocalizedStringKey("Ends In") : LocalizedStringKey("Ended")))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(status == .ended ? LocalizedStringKey("Final Bid") : LocalizedStringKey("Current Bid"))
                            .font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        if isLeading {
                            StatusPill(title: status == .ended ? "You Won" : "You're Leading", tint: .green)
                        } else if store.myBids.contains(where: { $0.auction.id == auction.id }) {
                            StatusPill(title: "Outbid", tint: .red)
                        }
                    }
                    Text(verbatim: auction.currentPrice.ringgit)
                        .font(.system(size: 38, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(auction.currentPrice)))
                        .animation(.snappy, value: auction.currentPrice)
                }

                VStack(spacing: 14) {
                    InfoRow(title: "Starting Bid", value: auction.startingPrice.ringgit)
                    Divider()
                    InfoRow(title: "Bid Increment", value: auction.increment.ringgit)
                    Divider()
                    InfoRow(title: "Deposit", value: auction.deposit.ringgit)
                    Divider()
                    InfoRow(title: "Total Bids", value: "\(auction.bidTotal)")
                    Divider()
                    DateInfoRow(title: "Ends", date: auction.endsAt)
                }
                .card()

                VStack(alignment: .leading, spacing: 12) {
                    Text("Bid History").font(.headline)
                    if auction.bids.isEmpty {
                        Text("No bids yet. Be the first!").font(.subheadline).foregroundStyle(.secondary).card()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(auction.bids.enumerated()), id: \.element.id) { index, bid in
                                BidRow(bid: bid, isTop: index == 0, isMine: bid.userID != nil && bid.userID == store.currentUser?.id,
                                       revealName: store.role == .admin)
                                    .padding(.horizontal, 14).padding(.vertical, 10)
                                if index < auction.bids.count - 1 { Divider().padding(.leading, 64) }
                            }
                        }
                        .card(padding: 4)
                    }
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(Text(verbatim: auction.plateNumber))
        .bottomBar { actions(auction, status: status) }
        .onAppear { store.createWinningOrders() }
    }

    @ViewBuilder
    private func actions(_ auction: Auction, status: AuctionStatus) -> some View {
        if store.role == .admin {
            switch status {
            case .live, .upcoming:
                Button("End Auction") { isConfirmingClose = true }
                    .buttonStyle(.capsule(.destructive))
            case .ended:
                if let leader = auction.leader, let user = store.users.first(where: { $0.id == leader.userID }) {
                    HStack(spacing: 12) {
                        AvatarView(name: user.name, size: 52)
                        VStack(alignment: .leading) {
                            Text("Winner").font(.caption).foregroundStyle(.secondary)
                            Text(verbatim: user.name).font(.headline)
                        }
                        Spacer()
                        Button {
                            if let url = store.staffWhatsAppURL(to: user.fullPhone, orderNumber: store.winningOrder(for: auction)?.orderNumber) {
                                openURL(url)
                            }
                        } label: { Image(systemName: "message.fill") }
                        .buttonStyle(.circle(size: 52, prominent: true))
                    }
                } else {
                    Text("Ended without bids.").font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                }
            }
        } else {
            switch status {
            case .live:
                Button {
                    if store.requireSignIn() { store.withConsent([.auction], request: &consent) { isBidding = true } }
                } label: {
                    Text("Place Bid · \(auction.minimumNextBid.ringgit)")
                }
                .buttonStyle(.capsulePrimary)
            case .upcoming:
                Button("Not Started Yet") {}
                    .buttonStyle(.capsuleSecondary)
                    .disabled(true)
            case .ended:
                Button("Auction Ended") {}
                    .buttonStyle(.capsuleSecondary)
                    .disabled(true)
            }
        }
    }
}

private struct BidRow: View {
    let bid: Bid
    let isTop: Bool
    let isMine: Bool
    let revealName: Bool

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(name: bid.bidderName, size: 38)
                .opacity(isTop ? 1 : 0.5)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(verbatim: revealName || isMine ? bid.bidderName : bid.bidderName.masked)
                        .font(.subheadline.weight(.semibold))
                    if isMine {
                        Text("You").font(.caption2.weight(.bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                    }
                }
                Text(bid.placedAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: bid.amount.ringgit)
                .font(.subheadline.weight(isTop ? .bold : .regular))
                .monospacedDigit()
        }
    }
}
