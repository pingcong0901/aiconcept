import SwiftUI

/// Admin 设置奖盘: plate, participant limit, plate value, draw time, last join time, entry amount;
/// bottom: View Participants and Draw.
struct PrizePoolEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var plate = ""
    @State private var capacity = ""
    @State private var value = ""
    @State private var entryFee = ""
    @State private var drawAt = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
    @State private var lastJoinAt = Calendar.current.date(byAdding: .day, value: 6, to: .now) ?? .now
    @State private var loaded = false
    @State private var isConfirmingDraw = false
    @State private var winner: PrizeEntry?
    @State private var isShowingParticipants = false
    @State private var consent: ConsentRequest?

    /// Editing the live pool, or starting a new one when there is none or it has been drawn.
    private var editing: PrizePool? {
        guard let pool = store.prizePool, pool.drawnAt == nil else { return nil }
        return pool
    }

    private var isValid: Bool {
        !plate.trimmingCharacters(in: .whitespaces).isEmpty
            && (Int(capacity) ?? 0) > 0 && (Int(value) ?? 0) > 0 && Int(entryFee) != nil
            && lastJoinAt <= drawAt
    }

    private var canDraw: Bool {
        guard let pool = editing else { return false }
        return !pool.entries.isEmpty
    }

    var body: some View {
        List {
            Section {
                TextField(text: $plate, prompt: Text(verbatim: "WXY 8")) { Text("Prize Pool Plate") }
                    .font(.title3.weight(.semibold))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            } header: {
                Text("Prize Pool Plate")
            }
            .premiumRows()

            Section {
                numberRow("Participant Limit", text: $capacity, prefix: nil, suffix: "people")
                numberRow("Plate Value", text: $value, prefix: "RM", suffix: nil)
                numberRow("Entry Amount", text: $entryFee, prefix: "RM", suffix: nil)
            } footer: {
                Text("Users need this amount in their wallet to join; it is deducted when they join.")
            }
            .premiumRows()

            Section {
                DatePicker("Draw Time", selection: $drawAt, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                DatePicker("Last Join Time", selection: $lastJoinAt, in: ...drawAt,
                           displayedComponents: [.date, .hourAndMinute])
            } footer: {
                if lastJoinAt > drawAt {
                    Text("The last join time must be before the draw time.").foregroundStyle(.red)
                }
            }
            .premiumRows()

            if let pool = editing {
                Section("Current Status") {
                    LabeledContent("Participants") {
                        Text(verbatim: "\(pool.participants) / \(pool.capacity)").monospacedDigit()
                    }
                    LabeledContent("In-App Entries") {
                        Text(verbatim: "\(pool.entries.count)").monospacedDigit()
                    }
                }
                .premiumRows()
            } else if let drawn = store.prizePool, let winner = drawn.winner {
                Section {
                    LabeledContent("Winning Code") { Text(verbatim: winner.code).monospaced() }
                    if let user = store.user(winner.userID) {
                        LabeledContent("Winner") { Text(verbatim: user.name) }
                        if let order = drawn.winnerOrderNumber {
                            LabeledContent("Order Number") { Text(verbatim: order).monospaced() }
                        }
                        Button {
                            if let url = store.staffWhatsAppURL(to: user.fullPhone, orderNumber: drawn.winnerOrderNumber) { openURL(url) }
                        } label: {
                            Label("WhatsApp", systemImage: "message.fill")
                        }
                    }
                } header: {
                    Text("Last Draw · \(drawn.plateNumber)")
                } footer: {
                    Text("Saving creates a new prize pool.")
                }
                .premiumRows()
            }
        }
        .premiumList()
        .scrollDismissesKeyboard(.interactively)
        .consentSheet($consent)
        .navigationTitle("Set Up Prize Pool")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") { store.withConsent([.prize], request: &consent, action: save) }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
            }
        }
        .bottomBar {
            HStack(spacing: 12) {
                Button("View Participants") { isShowingParticipants = true }
                .buttonStyle(.capsuleSecondary)
                .disabled(store.prizePool == nil)

                Button("Draw") { isConfirmingDraw = true }
                .buttonStyle(.capsulePrimary)
                .disabled(!canDraw)
            }
        }
        .navigationDestination(isPresented: $isShowingParticipants) { PrizeParticipantsView() }
        .confirmationDialog("Draw a winner now?", isPresented: $isConfirmingDraw, titleVisibility: .visible) {
            Button("Draw") {
                Task {
                    let entry = await store.drawPrizePool()
                    withAnimation { winner = entry }
                }
            }
        } message: {
            Text("A winner is picked at random from the in-app entries. This cannot be undone.")
        }
        .alert(Text("Winner Drawn"), isPresented: Binding(get: { winner != nil }, set: { if !$0 { winner = nil } }),
               presenting: winner) { _ in
            Button("OK", role: .cancel) {}
        } message: { entry in
            let name = store.user(entry.userID)?.name ?? ""
            Text(verbatim: "\(entry.code)\n\(name)")
        }
        .onAppear(perform: load)
        .onChange(of: capacity) { _, new in capacity = digits(new) }
        .onChange(of: value) { _, new in value = digits(new) }
        .onChange(of: entryFee) { _, new in entryFee = digits(new) }
        .onChange(of: drawAt) { _, new in if lastJoinAt > new { lastJoinAt = new } }
    }

    private func numberRow(_ title: LocalizedStringKey, text: Binding<String>,
                           prefix: String?, suffix: LocalizedStringKey?) -> some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 12)
            if let prefix {
                Text(verbatim: prefix).foregroundStyle(.secondary)
            }
            TextField(text: text, prompt: Text(verbatim: "0")) { Text(title) }
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(maxWidth: 140)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }

    private func digits(_ text: String) -> String {
        String(text.filter { $0.isASCII && $0.isNumber }.prefix(9))
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let pool = editing {
            plate = pool.plateNumber
            capacity = String(pool.capacity)
            value = String(pool.value)
            entryFee = String(pool.entryFee)
            drawAt = pool.drawAt
            lastJoinAt = pool.lastJoinAt
        } else {
            entryFee = "50"
        }
    }

    private func save() {
        store.savePrizePool(plateNumber: plate.trimmingCharacters(in: .whitespaces).uppercased(),
                            capacity: Int(capacity) ?? 0, value: Int(value) ?? 0,
                            drawAt: drawAt, lastJoinAt: lastJoinAt, entryFee: Int(entryFee) ?? 0)
        dismiss()
    }
}

/// Everyone who joined in the app, newest first.
struct PrizeParticipantsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""

    var body: some View {
        let pool = store.prizePool
        let entries = (pool?.entries ?? [])
            .sorted { $0.joinedAt > $1.joinedAt }
            .filter { entry in
                guard !query.isEmpty else { return true }
                let user = store.user(entry.userID)
                return [entry.code, user?.name ?? "", user?.username ?? "", user?.phone ?? ""]
                    .contains { $0.localizedCaseInsensitiveContains(query) }
            }

        List {
            Group {
                SearchField(prompt: "Search code, name or phone", text: $query)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                if let pool {
                    HStack {
                        Text("Total \(pool.participants) · In-app \(pool.entries.count)")
                        Spacer()
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if entries.isEmpty {
                ContentUnavailableView("No Participants Yet", systemImage: "person.3")
                    .listRowSeparator(.hidden)
            } else {
                ForEach(entries) { entry in
                    let user = store.user(entry.userID)
                    HStack(spacing: 14) {
                        if let user {
                            UserAvatar(user: user, size: 42)
                        } else {
                            SymbolCircle(symbol: "person.fill", size: 42)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(verbatim: user?.name ?? "—").font(.subheadline.weight(.semibold))
                                if entry.id == pool?.winnerEntryID {
                                    StatusPill(title: "Winner", tint: .green)
                                }
                            }
                            Text(verbatim: user?.fullPhone ?? "").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(verbatim: entry.code).font(.subheadline.weight(.semibold)).monospaced()
                            Text(entry.joinedAt, format: .dateTime.day().month().hour().minute())
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .screenBackground()
        .navigationTitle("Participant List")
        .navigationBarTitleDisplayMode(.inline)
    }
}
