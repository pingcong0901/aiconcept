import SwiftUI

struct CustomerRecordsView: View {
    @Environment(AppStore.self) private var store

    private enum Segment: String, CaseIterable, Identifiable {
        case applications, bids
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .applications ? "Applications" : "My Bids" }
    }

    @State private var segment: Segment = .applications

    var body: some View {
        List {
            Section {
                Picker("Records", selection: $segment.animation(.snappy)) {
                    ForEach(Segment.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            switch segment {
            case .applications:
                if store.myApplications.isEmpty {
                    ContentUnavailableView {
                        Label("No Applications", systemImage: "doc.text")
                    } description: {
                        Text("Sell, keep or buy a plate and track it here.")
                    } actions: {
                        Button("Sell My Plate") { store.present(.sell) }
                            .buttonStyle(.capsule(fullWidth: false))
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(store.myApplications) { app in
                            NavigationLink {
                                ApplicationDetailView(applicationID: app.id)
                            } label: {
                                ApplicationRow(application: app)
                            }
                        }
                    }
                    .premiumRows()
                }
            case .bids:
                if store.myBids.isEmpty {
                    ContentUnavailableView {
                        Label("No Bids Yet", systemImage: "hammer")
                    } description: {
                        Text("Join a live auction to see your bids here.")
                    } actions: {
                        Button("View Auctions") { store.selectedTab = .bidding }
                            .buttonStyle(.capsule(fullWidth: false))
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(store.myBids) { item in
                            NavigationLink {
                                AuctionDetailView(auctionID: item.auction.id)
                            } label: {
                                MyBidRow(auction: item.auction, bestBid: item.bestBid,
                                         isLeading: store.isLeading(item.auction))
                            }
                        }
                    }
                    .premiumRows()
                }
            }
        }
        .premiumList()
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
