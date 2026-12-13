import SwiftUI

struct CustomerHomeView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                AdCarousel()

                HStack(spacing: 4) {
                    ForEach([ApplicationKind.sell, .consign, .keep, .buy]) { kind in
                        QuickActionButton(title: kind.shortTitle, symbol: kind.symbol) {
                            store.start(kind)
                        }
                    }
                }

                LiveAuctionsSection()

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Featured Plates") { store.open(.buy) }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(store.featuredPlates) { plate in
                                NavigationLink {
                                    PlateDetailView(plateID: plate.id)
                                } label: {
                                    PlateCard(plate: plate).frame(width: 172)
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollClipDisabled()
                }

                TrustSection()
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle(Text(verbatim: AppConfig.brandName))
        .navigationBarTitleDisplayMode(.inline)
        .notificationBell()
        .liveAuctionUpdates()
    }
}

/// Horizontal carousel of live auctions; reused by the agent home.
struct LiveAuctionsSection: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let live = store.auctions(.live, at: context.date)
            if !live.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Live Auctions") { store.selectedTab = .bidding }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(live) { auction in
                                NavigationLink {
                                    AuctionDetailView(auctionID: auction.id)
                                } label: {
                                    AuctionCard(auction: auction, now: context.date)
                                        .containerRelativeFrame(.horizontal) { width, _ in width * 0.86 }
                                }
                                .buttonStyle(PressableStyle())
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollClipDisabled()
                }
            }
        }
    }
}

private struct TrustSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Why Choose Us").font(.title3.weight(.bold))
            VStack(spacing: 0) {
                row("checkmark.seal.fill", "Trusted Platform", "Every plate is verified by our team before listing.")
                Divider().padding(.leading, 56)
                row("lock.fill", "Secure Deals", "Your details are never shown publicly.")
                Divider().padding(.leading, 56)
                row("bolt.fill", "Fast Completion", "We handle the paperwork and the JPJ transfer.")
            }
            .card(padding: 4)
        }
    }

    private func row(_ symbol: String, _ title: LocalizedStringKey, _ subtitle: LocalizedStringKey) -> some View {
        HStack(spacing: 14) {
            SymbolCircle(symbol: symbol, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
    }
}
