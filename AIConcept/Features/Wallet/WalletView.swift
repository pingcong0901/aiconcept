import SwiftUI

/// 我的钱包: pressable balance card, the latest 10 entries, link to the full history.
struct WalletView: View {
    @Environment(AppStore.self) private var store
    @State private var amountSheet: AmountSheet.Mode?
    @State private var consent: ConsentRequest?

    var body: some View {
        if let user = store.currentUser {
            content(user)
        } else {
            SignInPrompt()
        }
    }

    private func content(_ user: AppUser) -> some View {
        let recent = Array(store.myTransactions.prefix(10))

        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                WalletCard(balance: store.balance, frozen: store.frozenAmount, walletID: user.walletID,
                           onRefund: { store.withConsent([.refund], request: &consent) { amountSheet = .refund } },
                           onTopUp: { store.withConsent([.wallet], request: &consent) { amountSheet = .topUp } })

                PendingWalletRequests()

                if !store.myActiveHolds.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Frozen Deposits").font(.title3.weight(.bold))
                            Spacer()
                            Text(verbatim: store.frozenAmount.ringgitCents)
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        SeparatedRows(data: store.myActiveHolds, inset: 0) { hold in
                            HoldRow(hold: hold)
                        }
                        Text("Auction deposits stay frozen until the auction ends. If you win, they stay frozen until the winning order is completed. Frozen amounts cannot be refunded.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Recent Transactions").font(.title3.weight(.bold))
                    if recent.isEmpty {
                        Text("No transactions yet.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    } else {
                        SeparatedRows(data: recent, inset: 54) { tx in
                            NavigationLink { TransactionDetailView(transactionID: tx.id) } label: {
                                TransactionRow(transaction: tx)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("My Wallet")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { TransactionsView() } label: {
                    Image(systemName: "list.bullet.rectangle")
                }
                .accessibilityLabel(Text("Transactions"))
            }
        }
        .consentSheet($consent)
        .sheet(item: $amountSheet) { mode in
            AmountSheet(mode: mode)
        }
        .onAppear { store.createWinningOrders() }
        .refreshable { await store.refresh() }
    }
}

// MARK: - Pressable card

/// Black card that tilts toward the finger and shrinks a little while pressed;
/// the light spots behind gather at the touch point and spring back on release.
struct WalletCard: View {
    let balance: Int
    var frozen: Int = 0
    let walletID: String
    var onRefund: () -> Void
    var onTopUp: () -> Void

    /// Touch point in the card's coordinates, nil when not pressed.
    @State private var touch: CGPoint?
    @State private var copied = false

    private let height: CGFloat = 236

    /// Resting spots as fractions of the card.
    private let spots: [(x: CGFloat, y: CGFloat, size: CGFloat, opacity: Double)] = [
        (0.12, 0.15, 220, 0.30), (0.92, 0.30, 180, 0.22), (0.55, 1.05, 240, 0.18),
    ]

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let normalized = normalizedTouch(in: size)

            ZStack(alignment: .topLeading) {
                Color.black

                // Light spots behind the content.
                ForEach(spots.indices, id: \.self) { index in
                    let spot = spots[index]
                    let rest = CGPoint(x: spot.x * size.width, y: spot.y * size.height)
                    let point = touch.map { CGPoint(x: rest.x + ($0.x - rest.x) * 0.75,
                                                    y: rest.y + ($0.y - rest.y) * 0.75) } ?? rest
                    Circle()
                        .fill(Color.white.opacity(touch == nil ? spot.opacity : spot.opacity + 0.12))
                        .frame(width: spot.size, height: spot.size)
                        .blur(radius: 46)
                        .position(point)
                }

                cardContent
                    .padding(22)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .scaleEffect(touch == nil ? 1 : 0.965)
            // Tilt so the pressed point sinks away from the viewer.
            .rotation3DEffect(.degrees(touch == nil ? 0 : 7 * Double(hypot(normalized.x, normalized.y))),
                              axis: (x: normalized.y, y: -normalized.x, z: 0),
                              perspective: 0.55)
            .shadow(color: .black.opacity(touch == nil ? 0.18 : 0.10), radius: touch == nil ? 24 : 14, y: touch == nil ? 14 : 8)
            .animation(touch == nil
                       ? .spring(response: 0.55, dampingFraction: 0.5)
                       : .spring(response: 0.28, dampingFraction: 0.8),
                       value: touch)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        touch = CGPoint(x: min(max(value.location.x, 0), size.width),
                                        y: min(max(value.location.y, 0), size.height))
                    }
                    .onEnded { _ in touch = nil }
            )
            .sensoryFeedback(.impact(weight: .light), trigger: touch == nil)
            .onAppear { applyDemoTouch(size) }
        }
        .frame(height: height)
    }

    /// −1…1 from the centre.
    private func normalizedTouch(in size: CGSize) -> CGPoint {
        guard let touch, size.width > 0, size.height > 0 else { return .zero }
        return CGPoint(x: (touch.x / size.width - 0.5) * 2, y: (touch.y / size.height - 0.5) * 2)
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Balance")
                    .font(.subheadline.weight(.medium))
                    .opacity(0.7)
                Spacer()
                Text(verbatim: AppConfig.brandName)
                    .font(.footnote.weight(.bold))
                    .tracking(1)
                    .opacity(0.6)
            }
            Text(verbatim: balance.ringgitCents)
                .font(.system(size: 34, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .padding(.top, 6)
            if frozen > 0 {
                Text("Available \((balance - frozen).ringgitCents) · Frozen \(frozen.ringgitCents)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .opacity(0.7)
                    .padding(.top, 2)
            }
            Button {
                UIPasteboard.general.string = walletID
                copied = true
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Wallet ID")
                    Text(verbatim: walletID).monospaced()
                    Image(systemName: copied ? "checkmark" : "doc.on.doc").font(.caption2)
                }
                .font(.footnote)
                .opacity(0.7)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
            .sensoryFeedback(.success, trigger: copied) { _, new in new }

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                Button(action: onRefund) {
                    Label("Refund", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(OnDarkCapsuleStyle(filled: false))
                Button(action: onTopUp) {
                    Label("Top Up", systemImage: "plus")
                }
                .buttonStyle(OnDarkCapsuleStyle(filled: true))
            }
        }
        .foregroundStyle(.white)
    }

    /// Screenshots: `-demoWalletTouch 0.85,0.2` shows the pressed state.
    private func applyDemoTouch(_ size: CGSize) {
        guard let value = UserDefaults.standard.string(forKey: "demoWalletTouch") else { return }
        let parts = value.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 2 else { return }
        touch = CGPoint(x: parts[0] * size.width, y: parts[1] * size.height)
    }
}

/// Capsule on the black card: white filled or translucent.
private struct OnDarkCapsuleStyle: ButtonStyle {
    let filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .foregroundStyle(filled ? Color.black : Color.white)
            .background(filled ? Color.white : Color.white.opacity(0.14), in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

// MARK: - Rows

struct TransactionRow: View {
    let transaction: WalletTransaction

    var body: some View {
        HStack(spacing: 14) {
            SymbolCircle(symbol: transaction.purpose.symbol, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(transaction.purpose.title).font(.subheadline.weight(.semibold))
                Text(transaction.date, format: .dateTime.day().month().year().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                Text(verbatim: transaction.amount.signedRinggit)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(transaction.isIncome ? Color.green : Color.primary)
                if !transaction.note.isEmpty {
                    Text(verbatim: transaction.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Top up / refund

struct AmountSheet: View {
    enum Mode: String, Identifiable {
        case topUp, refund
        var id: String { rawValue }
    }

    let mode: Mode

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var amount = ""
    @State private var isWorking = false
    @FocusState private var focused: Bool

    private let presets = [100, 500, 1_000, 5_000]
    private var value: Int { Int(amount) ?? 0 }
    private var isValid: Bool { value > 0 && (mode == .topUp || value <= store.availableBalance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(mode == .topUp ? LocalizedStringKey("Top Up") : LocalizedStringKey("Refund"))
                    .font(.title3.weight(.bold))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.circle(size: 34))
                    .accessibilityLabel(Text("Cancel"))
            }

            HStack(spacing: 8) {
                Text(verbatim: "RM").font(.title.weight(.semibold)).foregroundStyle(.secondary)
                TextField(text: $amount, prompt: Text(verbatim: "0")) { Text("Amount") }
                    .font(.system(size: 40, weight: .bold))
                    .keyboardType(.numberPad)
                    .focused($focused)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        ChipButton(title: LocalizedStringKey(preset.ringgit), isSelected: value == preset) {
                            amount = String(preset)
                        }
                    }
                }
            }

            Text(mode == .topUp
                 ? (store.isLive
                    ? LocalizedStringKey("Transfer to the company account, then submit. Your balance is credited once our team confirms the payment.")
                    : LocalizedStringKey("Paid by FPX online banking."))
                 : LocalizedStringKey("Available \(store.availableBalance.ringgitCents). Refunds reach your bank account in 1–3 working days."))
                .font(.footnote)
                .foregroundStyle(value > store.availableBalance && mode == .refund ? Color.red : Color.secondary)

            Spacer(minLength: 0)

            Button(mode == .topUp ? LocalizedStringKey("Confirm Top Up") : LocalizedStringKey("Confirm Refund")) {
                guard store.isLive else {
                    if mode == .topUp { store.topUp(value) } else { store.refund(value) }
                    return dismiss()
                }
                isWorking = true
                Task {
                    let ok = await store.liveRequestWallet(mode == .topUp ? .topUp : .refund, amount: value)
                    isWorking = false
                    if ok { dismiss() }
                }
            }
            .buttonStyle(.capsulePrimary)
            .disabled(!isValid || isWorking)
        }
        .padding(22)
        .presentationDetents([.height(400)])
        .presentationCornerRadius(32)
        .onAppear { focused = true }
        .onChange(of: amount) { _, new in
            let digits = String(new.filter { $0.isASCII && $0.isNumber }.prefix(7))
            if digits != new { amount = digits }
        }
    }
}

/// A frozen auction deposit.
private struct HoldRow: View {
    let hold: DepositHold
    @Environment(AppStore.self) private var store

    var body: some View {
        let state = store.holdState(hold)
        HStack(spacing: 14) {
            if let auction = store.auction(hold.auctionID) {
                PlateView(number: auction.plateNumber, size: .small)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: hold.amount.ringgitCents).font(.subheadline.weight(.semibold)).monospacedDigit()
                Text(hold.frozenAt, format: .dateTime.day().month().hour().minute())
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            StatusPill(title: state.title, tint: state.tint)
        }
    }
}
