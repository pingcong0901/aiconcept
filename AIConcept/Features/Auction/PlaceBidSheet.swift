import SwiftUI

struct PlaceBidSheet: View {
    let auctionID: UUID

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var amount = 0
    @State private var error: BidError?
    @State private var didBid = false

    var body: some View {
        if let auction = store.auction(auctionID) {
            VStack(spacing: 24) {
                HStack {
                    PlateView(number: auction.plateNumber, size: .small)
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.circle(size: 32))
                        .accessibilityLabel(Text("Close"))
                }

                VStack(spacing: 6) {
                    Text("Your Bid").font(.subheadline).foregroundStyle(.secondary)
                    Text(verbatim: amount.ringgit)
                        .font(.system(size: 44, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(amount)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("Minimum \(auction.minimumNextBid.ringgit)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 16) {
                    Button { change(by: -auction.increment, auction) } label: { Image(systemName: "minus") }
                        .buttonStyle(.circle(size: 52))
                        .disabled(amount - auction.increment < auction.minimumNextBid)
                        .accessibilityLabel(Text("Decrease"))
                    HStack(spacing: 8) {
                        ForEach([1, 5, 10], id: \.self) { multiple in
                            Button {
                                change(by: auction.increment * multiple, auction)
                            } label: {
                                Text(verbatim: "+\((auction.increment * multiple).formatted())")
                            }
                            .buttonStyle(.capsule(.secondary, fullWidth: true, compact: true))
                        }
                    }
                    Button { change(by: auction.increment, auction) } label: { Image(systemName: "plus") }
                        .buttonStyle(.circle(size: 52))
                        .accessibilityLabel(Text("Increase"))
                }

                if let error {
                    Text(error.message).font(.footnote).foregroundStyle(.red)
                } else if auction.deposit > 0 {
                    Group {
                        if store.hold(on: auction.id) != nil {
                            Text("Deposit of \(auction.deposit.ringgit) already frozen for this auction.")
                        } else {
                            Text("Bidding freezes a deposit of \(auction.deposit.ringgit) (available \(store.availableBalance.ringgit)). It is released if you don't win, and forfeited if you win but the order is cancelled.")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                }

                Text("A bid in the last 2 minutes extends the auction by 2 minutes.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("Confirm Bid") { submit(auction) }
                    .buttonStyle(.capsulePrimary)
            }
            .padding(24)
            .onAppear { amount = auction.minimumNextBid }
            .onChange(of: auction.minimumNextBid) { _, minimum in
                // Someone else bid while the sheet was open.
                if amount < minimum { amount = minimum }
            }
            .sensoryFeedback(.success, trigger: didBid)
            .sensoryFeedback(.error, trigger: error) { _, new in new != nil }
        }
    }

    private func change(by delta: Int, _ auction: Auction) {
        withAnimation(.snappy) {
            amount = max(auction.minimumNextBid, amount + delta)
            error = nil
        }
    }

    private func submit(_ auction: Auction) {
        Task {
            do {
                try await store.placeBid(on: auction.id, amount: amount)
                didBid = true
                dismiss()
            } catch let bidError as BidError {
                withAnimation(.snappy) { error = bidError }
            } catch {}
        }
    }
}
