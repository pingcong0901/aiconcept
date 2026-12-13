import SwiftUI

/// 竞标记录: the user's bids (admins: every bid), hairline-separated.
struct BidHistoryView: View {
    @Environment(AppStore.self) private var store

    private struct AdminBid: Identifiable {
        let auction: Auction
        let bid: Bid
        var id: UUID { bid.id }
    }

    var body: some View {
        Group {
            if !store.isSignedIn {
                SignInPrompt()
            } else if store.role == .admin {
                let bids = store.auctions
                    .flatMap { auction in auction.bids.map { AdminBid(auction: auction, bid: $0) } }
                    .sorted { $0.bid.placedAt > $1.bid.placedAt }
                List(bids) { item in
                    NavigationLink {
                        AuctionDetailView(auctionID: item.auction.id)
                    } label: {
                        HStack(spacing: 14) {
                            PlateView(number: item.auction.plateNumber, size: .small)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: item.bid.amount.ringgit).font(.subheadline.weight(.semibold)).monospacedDigit()
                                Text(verbatim: item.bid.bidderName).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(item.bid.placedAt, format: .dateTime.day().month().hour().minute())
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                }
                .listStyle(.plain)
            } else if store.myBids.isEmpty {
                ContentUnavailableView {
                    Label("No Bids Yet", systemImage: "hammer")
                } description: {
                    Text("Join a live auction to see your bids here.")
                }
            } else {
                List(store.myBids) { item in
                    NavigationLink {
                        AuctionDetailView(auctionID: item.auction.id)
                    } label: {
                        MyBidRow(auction: item.auction, bestBid: item.bestBid, isLeading: store.isLeading(item.auction))
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                }
                .listStyle(.plain)
            }
        }
        .screenBackground()
        .navigationTitle("Bid Records")
        .navigationBarTitleDisplayMode(.inline)
        .task { if store.role == .admin { await store.loadRecentBids() } }
    }
}

struct MyBidRow: View {
    let auction: Auction
    let bestBid: Bid
    let isLeading: Bool

    var body: some View {
        let ended = auction.status() == .ended
        HStack(spacing: 14) {
            PlateView(number: auction.plateNumber, size: .small)
            VStack(alignment: .leading, spacing: 3) {
                Text("My bid \(bestBid.amount.ringgit)").font(.subheadline.weight(.semibold))
                Text("Top \(auction.currentPrice.ringgit)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if isLeading {
                StatusPill(title: ended ? "Won" : "Leading", tint: .green)
            } else {
                StatusPill(title: ended ? "Lost" : "Outbid", tint: ended ? .secondary : .red)
            }
        }
    }
}
