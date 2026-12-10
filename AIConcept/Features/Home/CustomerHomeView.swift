import SwiftUI

struct CustomerHomeView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                HeroCard()

                HStack(spacing: 4) {
                    ForEach(ApplicationKind.allCases) { kind in
                        QuickActionButton(title: kind.shortTitle, symbol: kind.symbol) {
                            store.present(kind)
                        }
                    }
                }

                LiveAuctionsSection()

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Featured Plates") { store.selectedTab = .market }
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
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle(Text(verbatim: AppConfig.brandName))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.selectedTab = .me } label: {
                    if let user = store.currentUser {
                        AvatarView(name: user.name, size: 34)
                    } else {
                        Image(systemName: "person")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 34, height: 34)
                            .background(Color(.tertiarySystemFill), in: Circle())
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Me"))
            }
        }
    }
}

/// Black card (white in dark mode) with the brand promise.
private struct HeroCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("Trusted · Secure · Fast")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.2)
                    .opacity(0.6)
                Spacer()
                PlateView(number: "AI 1", size: .small)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Malaysia's premium plate marketplace")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Buy, sell, consign and keep your car plate — all in one place.")
                    .font(.subheadline)
                    .opacity(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                Button("Sell / Keep") { store.present(.sell) }
                    .buttonStyle(.capsule(.inverted, compact: true))
                Button("Browse Plates") { store.selectedTab = .market }
                    .buttonStyle(HeroOutlineStyle())
            }
        }
        .foregroundStyle(Color(.systemBackground))
        .padding(22)
        .background(Color.primary, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

private struct HeroOutlineStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .foregroundStyle(Color(.systemBackground))
            .overlay(Capsule().strokeBorder(Color(.systemBackground).opacity(0.4), lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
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
