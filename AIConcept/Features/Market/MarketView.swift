import SwiftUI

/// 商城: prize pool banner, four square entries (sell / consign / keep / buy),
/// then every plate on sale, highest value first.
struct MarketView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedPlate: Plate?

    /// Plates still on sale, highest value first.
    private var plates: [Plate] {
        store.plates.filter { $0.status != .sold }.sorted { $0.price > $1.price }
    }

    private struct Entry {
        let route: MarketRoute
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
        let symbol: String
    }

    private let entries: [Entry] = [
        Entry(route: .sell, title: "Sell Plate", subtitle: "List your plate for sale", symbol: "tag.fill"),
        Entry(route: .consign, title: "Consign Plate", subtitle: "We sell it for you", symbol: "storefront.fill"),
        Entry(route: .keep, title: "Keep Plate", subtitle: "Cash now, redeem later", symbol: "lock.shield.fill"),
        Entry(route: .buy, title: "Buy Plate", subtitle: "Browse plates for sale", symbol: "cart.fill"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                NavigationLink(value: MarketRoute.prizePool) {
                    PrizePoolBanner(pools: store.prizePools(.open))
                }
                .buttonStyle(PressableStyle())

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(entries.indices, id: \.self) { index in
                        let entry = entries[index]
                        NavigationLink(value: entry.route) {
                            EntryTile(title: entry.title, subtitle: entry.subtitle, symbol: entry.symbol)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }

                HStack {
                    Text("Plate List").font(.title3.weight(.bold))
                    Spacer()
                    Text("Highest Value First")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 16)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(plates) { plate in
                        Button { selectedPlate = plate } label: {
                            PlateCard(plate: plate)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .plateBuyAlert($selectedPlate)
        .notificationBell()
        .navigationTitle("Market")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: MarketRoute.self) { route in
            switch route {
            case .sell: PlateRequestView(kind: .sell)
            case .consign: PlateRequestView(kind: .consign)
            case .keep: PlateRequestView(kind: .keep)
            case .buy: BuyPlatesView()
            case .prizePool: PrizePoolListView()
            }
        }
    }
}

/// Rounded square entry button.
private struct EntryTile: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 48, height: 48)
                .background(Color(.systemBackground), in: Circle())
            Spacer(minLength: 8)
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .aspectRatio(1, contentMode: .fit)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .foregroundStyle(.primary)
    }
}

/// Full-width banner for 车牌奖盘: the open pool closing first, and how many are open.
private struct PrizePoolBanner: View {
    let pools: [PrizePool]
    private var pool: PrizePool? { pools.first }

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "gift.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 48, height: 48)
                .background(Color(.systemBackground), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("Plate Prize Pool").font(.headline)
                if pools.count > 1 {
                    Text("\(pools.count) prize pools open")
                        .font(.caption)
                        .opacity(0.7)
                } else if let pool {
                    Text("\(pool.participants) / \(pool.capacity) joined")
                        .font(.caption)
                        .opacity(0.7)
                } else {
                    Text("Join for a chance to win").font(.caption).opacity(0.7)
                }
            }
            Spacer(minLength: 8)
            if let pool {
                Text(verbatim: pool.plateNumber)
                    .font(.subheadline.weight(.heavy))
                    .tracking(1.5)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color(.systemBackground).opacity(0.6), lineWidth: 1.5))
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .opacity(0.6)
        }
        .padding(20)
        .foregroundStyle(Color(.systemBackground))
        .background(Color.primary, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
