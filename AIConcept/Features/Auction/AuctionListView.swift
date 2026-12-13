import SwiftUI

struct AuctionListView: View {
    @Environment(AppStore.self) private var store
    @State private var segment: AuctionStatus = .live
    @State private var isCreating = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let auctions = store.auctions(segment, at: context.date)
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Status", selection: $segment.animation(.snappy)) {
                        ForEach(AuctionStatus.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if auctions.isEmpty {
                        ContentUnavailableView(emptyTitle, systemImage: "hammer")
                            .padding(.top, 60)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(auctions) { auction in
                                NavigationLink {
                                    AuctionDetailView(auctionID: auction.id)
                                } label: {
                                    AuctionCard(auction: auction, now: context.date)
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .screenBackground()
        .navigationTitle("Bidding")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if store.role == .admin {
                    Button { isCreating = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(Text("New Auction"))
                }
                NavigationLink { BidHistoryView() } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .accessibilityLabel(Text("Bid Records"))
            }
        }
        .sheet(isPresented: $isCreating) { AuctionEditorView() }
        .liveAuctionUpdates()
    }

    private var emptyTitle: LocalizedStringKey {
        switch segment {
        case .live: "No live auctions"
        case .upcoming: "No upcoming auctions"
        case .ended: "No ended auctions"
        }
    }
}
