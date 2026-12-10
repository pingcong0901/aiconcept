import SwiftUI

/// Malaysian-style number plate: white characters on a black plate with a thin inner trim.
struct PlateView: View {
    enum Size {
        case small, medium, large, hero

        var fontSize: CGFloat {
            switch self {
            case .small: 15
            case .medium: 20
            case .large: 30
            case .hero: 44
            }
        }

        var corner: CGFloat { fontSize * 0.32 }
    }

    let number: String
    var size: Size = .medium

    var body: some View {
        Text(verbatim: number.uppercased())
            .font(.system(size: size.fontSize, weight: .heavy))
            .tracking(size.fontSize * 0.1)
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, size.fontSize * 0.7)
            .padding(.vertical, size.fontSize * 0.36)
            .background(Color.black, in: RoundedRectangle(cornerRadius: size.corner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size.corner * 0.7, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: max(1, size.fontSize * 0.04))
                    .padding(size.fontSize * 0.14)
            }
            .overlay {
                RoundedRectangle(cornerRadius: size.corner, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.18), radius: size.fontSize * 0.3, y: size.fontSize * 0.12)
            .accessibilityLabel(Text(verbatim: number))
    }
}

/// Grid card for a plate listing.
struct PlateCard: View {
    let plate: Plate

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PlateView(number: plate.number, size: .medium)
                .frame(maxWidth: .infinity)
                .frame(height: 74)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: plate.price.ringgit)
                    .font(.headline)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 6) {
                    if plate.status == .available {
                        Text(verbatim: plate.number.uppercased())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        StatusPill(title: plate.status.title, tint: plate.status.tint)
                    }
                    Spacer(minLength: 0)
                    if plate.isFeatured {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .card(padding: 14)
        .opacity(plate.status == .sold ? 0.6 : 1)
    }
}

/// Wide card for an auction (home carousel & list).
struct AuctionCard: View {
    let auction: Auction
    let now: Date

    var body: some View {
        let status = auction.status(at: now)
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                PlateView(number: auction.plateNumber, size: .medium)
                Spacer()
                StatusPill(title: status.title, tint: status.tint)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(priceLabel(status))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(verbatim: auction.currentPrice.ringgit)
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    switch status {
                    case .live:
                        Text("Ends In").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: Countdown.string(from: now, to: auction.endsAt))
                            .font(.subheadline.weight(.semibold)).monospacedDigit()
                    case .upcoming:
                        Text("Starts In").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: Countdown.string(from: now, to: auction.startsAt))
                            .font(.subheadline.weight(.semibold)).monospacedDigit()
                    case .ended:
                        Text("\(auction.bids.count) bids").font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
        .card(padding: 18)
    }

    private func priceLabel(_ status: AuctionStatus) -> LocalizedStringKey {
        switch status {
        case .live: "Current Bid"
        case .upcoming: "Starting Bid"
        case .ended: "Final Bid"
        }
    }
}
