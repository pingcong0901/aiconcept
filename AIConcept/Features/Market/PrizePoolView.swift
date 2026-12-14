import SwiftUI

/// 车牌奖盘 list: several pools can run at once, grouped like the bidding page.
struct PrizePoolListView: View {
    @Environment(AppStore.self) private var store
    @State private var segment: PrizePoolStatus = .open
    @State private var isCreating = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let pools = store.prizePools(segment, at: context.date)
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Status", selection: $segment.animation(.snappy)) {
                        ForEach(PrizePoolStatus.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if pools.isEmpty {
                        ContentUnavailableView(emptyTitle, systemImage: "gift")
                            .padding(.top, 60)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(pools) { pool in
                                NavigationLink {
                                    PrizePoolView(poolID: pool.id)
                                } label: {
                                    PrizePoolCard(pool: pool, joined: store.myPrizeEntry(in: pool) != nil, now: context.date)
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
        .navigationTitle("Plate Prize Pool")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.role == .admin {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isCreating = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(Text("New Prize Pool"))
                }
            }
        }
        .navigationDestination(isPresented: $isCreating) { PrizePoolEditorView(poolID: nil) }
        .liveAuctionUpdates()
        .onAppear {
            // Open the tab that has something in it.
            if store.prizePools(segment).isEmpty,
               let first = PrizePoolStatus.allCases.first(where: { !store.prizePools($0).isEmpty }) {
                segment = first
            }
        }
    }

    private var emptyTitle: LocalizedStringKey {
        switch segment {
        case .open: "No open prize pools"
        case .awaitingDraw: "No prize pools awaiting draw"
        case .ended: "No ended prize pools"
        }
    }
}

/// One pool in the list: plate, status, value, participants and the next deadline.
struct PrizePoolCard: View {
    let pool: PrizePool
    let joined: Bool
    let now: Date

    var body: some View {
        let status = pool.status(at: now)
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                PlateView(number: pool.plateNumber, size: .medium)
                Spacer()
                if joined { StatusPill(title: "Joined", tint: .green) }
                StatusPill(title: status.title, tint: status.tint)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Plate Value").font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: pool.value.ringgit)
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    switch status {
                    case .open:
                        Text("Closes In").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: Countdown.string(from: now, to: pool.lastJoinAt))
                            .font(.subheadline.weight(.semibold)).monospacedDigit()
                    case .awaitingDraw:
                        Text("Draw In").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: Countdown.string(from: now, to: pool.drawAt))
                            .font(.subheadline.weight(.semibold)).monospacedDigit()
                    case .ended:
                        Text(pool.refundedAt != nil ? LocalizedStringKey("Refunded") : LocalizedStringKey("Drawn"))
                            .font(.caption).foregroundStyle(.secondary)
                        Text(pool.drawnAt ?? pool.refundedAt ?? pool.drawAt, format: .dateTime.day().month().hour().minute())
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(pool.participants) / \(pool.capacity) joined")
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(pool.participants)))
                    Spacer()
                    Text("Entry \(pool.entryFee.ringgit)")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                ProgressView(value: Double(pool.participants), total: Double(max(pool.capacity, 1)))
                    .tint(.primary)
            }
        }
        .card(padding: 18)
    }
}

/// One prize pool: plate, participants vs limit, plate value, join → participation code → draw countdown.
struct PrizePoolView: View {
    let poolID: UUID
    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var joinedEntry: PrizeEntry?
    @State private var copied = false
    @State private var joinError: LocalizedStringKey?
    @State private var isEditing = false
    @State private var isShowingParticipants = false
    @State private var consent: ConsentRequest?

    var body: some View {
        Group {
            poolContent
        }
        .toolbar {
            if store.role == .admin, let pool = store.prizePool(poolID) {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { isShowingParticipants = true } label: { Image(systemName: "person.3") }
                        .accessibilityLabel(Text("View Participants"))
                    if pool.status() != .ended {
                        Button { isEditing = true } label: { Image(systemName: "slider.horizontal.3") }
                            .accessibilityLabel(Text("Set Up Prize Pool"))
                    }
                }
            }
        }
        .navigationDestination(isPresented: $isEditing) { PrizePoolEditorView(poolID: poolID) }
        .navigationDestination(isPresented: $isShowingParticipants) { PrizeParticipantsView(poolID: poolID) }
        .consentSheet($consent)
        .liveAuctionUpdates()
        .alert(Text("Unable to Join"), isPresented: Binding(get: { joinError != nil }, set: { if !$0 { joinError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            if let joinError { Text(joinError) }
        }
    }

    @ViewBuilder
    private var poolContent: some View {
        if let pool = store.prizePool(poolID) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                content(pool, now: context.date)
            }
            .sheet(item: $joinedEntry) { entry in
                JoinedSheet(entry: entry)
                    .presentationDetents([.height(400)])
                    .presentationCornerRadius(32)
            }
        } else {
            ContentUnavailableView("No Active Prize Pool", systemImage: "gift")
                .navigationTitle("Plate Prize Pool")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func content(_ pool: PrizePool, now: Date) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 20) {
                    Text("Prize Pool Plate")
                        .font(.caption.weight(.semibold))
                        .textCase(.uppercase)
                        .tracking(1.2)
                        .foregroundStyle(.secondary)
                    PlateView(number: pool.plateNumber, size: .hero)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Participants").foregroundStyle(.secondary)
                        Spacer()
                        Text("Limit \(pool.capacity) people").foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: "\(pool.participants)")
                            .font(.system(size: 40, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(pool.participants)))
                        Text(verbatim: "/ \(pool.capacity)")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: Double(pool.participants), total: Double(max(pool.capacity, 1)))
                        .tint(.primary)
                }
                .card(padding: 20)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Plate Value").font(.subheadline).foregroundStyle(.secondary)
                    Text(verbatim: pool.value.ringgit)
                        .font(.system(size: 34, weight: .bold))
                        .monospacedDigit()
                }
                .card(padding: 20)

                if let entry = store.myPrizeEntry(in: pool) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("My Participation Code").font(.subheadline).foregroundStyle(.secondary)
                            Text(verbatim: entry.code)
                                .font(.system(size: 24, weight: .heavy, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = entry.code
                            copied.toggle()
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.circle(size: 44))
                        .accessibilityLabel(Text("Copy"))
                        .sensoryFeedback(.success, trigger: copied)
                    }
                    .card(padding: 20)
                }

                if let winner = pool.winner {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Winning Code").font(.subheadline).foregroundStyle(.secondary)
                            Text(verbatim: winner.code)
                                .font(.system(size: 24, weight: .heavy, design: .monospaced))
                            if store.role == .admin, let user = store.user(winner.userID) {
                                Text(verbatim: "\(user.name) · \(user.fullPhone)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        if store.role != .customer, let user = store.user(winner.userID) {
                            Button {
                                if let url = store.staffWhatsAppURL(to: user.fullPhone, orderNumber: pool.winnerOrderNumber) { openURL(url) }
                            } label: { Image(systemName: "message.fill") }
                            .buttonStyle(.circle(size: 52, prominent: true))
                            .accessibilityLabel(Text(verbatim: "WhatsApp"))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 20)
                }

                VStack(spacing: 14) {
                    InfoRow(title: "Entry Amount", value: pool.entryFee.ringgit)
                    Divider()
                    dateRow("Last Join Time", pool.lastJoinAt)
                    Divider()
                    dateRow("Draw Time", pool.drawAt)
                }
                .card(padding: 20)
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("Plate Prize Pool")
        .navigationBarTitleDisplayMode(.inline)
        .bottomBar { bottomButton(pool, now: now) }
    }

    /// Uses the app language (Date.formatted would follow the system language).
    private func dateRow(_ title: LocalizedStringKey, _ date: Date) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(date, format: .dateTime.year().month().day().hour().minute())
                .fontWeight(.medium)
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func bottomButton(_ pool: PrizePool, now: Date) -> some View {
        if pool.refundedAt != nil {
            Button("Cancelled · Entry Fees Refunded") {}
                .buttonStyle(.capsuleSecondary)
                .disabled(true)
        } else if pool.isDrawn(at: now) {
            Button("Draw Ended") {}
                .buttonStyle(.capsuleSecondary)
                .disabled(true)
        } else if store.myPrizeEntry(in: pool) != nil {
            // Joined: the button becomes the draw countdown.
            HStack(spacing: 8) {
                Image(systemName: "timer")
                Text("Draw in \(Countdown.string(from: now, to: pool.drawAt))")
                    .monospacedDigit()
            }
            .font(.body.weight(.semibold))
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Color(.tertiarySystemFill), in: Capsule())
        } else if store.role == .admin {
            HStack(spacing: 8) {
                Image(systemName: "timer")
                Text("Draw in \(Countdown.string(from: now, to: pool.drawAt))")
                    .monospacedDigit()
            }
            .font(.body.weight(.semibold))
            .padding(.vertical, 15)
            .frame(maxWidth: .infinity)
            .background(Color(.tertiarySystemFill), in: Capsule())
        } else if pool.isClosed(at: now) {
            Button("Joining Closed") {}
                .buttonStyle(.capsuleSecondary)
                .disabled(true)
        } else if pool.isFull {
            Button("Full") {}
                .buttonStyle(.capsuleSecondary)
                .disabled(true)
        } else {
            Button {
                guard store.requireSignIn() else { return }
                store.withConsent([.prize], request: &consent) { join(pool, at: now) }
            } label: {
                Text("Join Now · \(pool.entryFee.ringgit)")
            }
            .buttonStyle(.capsulePrimary)
        }
    }

    private func join(_ pool: PrizePool, at now: Date) {
        Task {
            do {
                let entry = try await store.joinPrizePool(pool.id, at: now)
                withAnimation(.snappy) { joinedEntry = entry }
            } catch PrizePoolError.insufficientBalance(let fee) {
                joinError = "You need at least \(fee.ringgit) in your wallet to join. Please top up first."
            } catch PrizePoolError.full {
                joinError = "This prize pool is full."
            } catch {
                joinError = "Joining has closed."
            }
        }
    }
}

/// Pop-up after joining: participation code with Copy and Done.
private struct JoinedSheet: View {
    let entry: PrizeEntry
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color(.systemBackground))
                .frame(width: 64, height: 64)
                .background(Color.primary, in: Circle())
            Text("Joined!").font(.title2.weight(.bold))
            VStack(spacing: 8) {
                Text("Your Participation Code").font(.subheadline).foregroundStyle(.secondary)
                Text(verbatim: entry.code)
                    .font(.system(size: 34, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .textSelection(.enabled)
            }
            Text("Keep this code. Winners are announced on WhatsApp.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 12) {
                Button {
                    UIPasteboard.general.string = entry.code
                    withAnimation(.snappy) { copied = true }
                } label: {
                    Label(copied ? LocalizedStringKey("Copied") : LocalizedStringKey("Copy"),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.capsuleSecondary)
                Button("Done") { dismiss() }
                    .buttonStyle(.capsule(.accent))
            }
        }
        .padding(24)
        .sensoryFeedback(.success, trigger: copied)
    }
}
