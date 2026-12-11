import SwiftUI

/// Admin: top-up / refund requests waiting to be credited or paid out.
struct WalletRequestsView: View {
    @Environment(AppStore.self) private var store
    @State private var showsProcessed = false
    @State private var confirming: (request: WalletRequest, approve: Bool)?

    var body: some View {
        let list = store.walletRequests.filter { showsProcessed ? $0.status != .pending : $0.status == .pending }

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker(selection: $showsProcessed) {
                    Text("Pending").tag(false)
                    Text("Processed").tag(true)
                } label: { EmptyView() }
                .pickerStyle(.segmented)

                if list.isEmpty {
                    ContentUnavailableView("No Requests", systemImage: "tray")
                        .padding(.top, 60)
                } else {
                    SeparatedRows(data: list, inset: 0) { request in
                        row(request)
                    }
                }

                Text("Approve a top up only after the money has reached the company account. Approving a refund deducts it from the wallet; pay the customer by bank transfer.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .screenBackground()
        .navigationTitle("Wallet Requests")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
        .confirmationDialog(Text(confirming?.approve == true ? LocalizedStringKey("Approve this request?") : LocalizedStringKey("Reject this request?")),
                            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
                            titleVisibility: .visible, presenting: confirming) { item in
            Button(item.approve ? LocalizedStringKey("Approve") : LocalizedStringKey("Reject"), role: item.approve ? nil : .destructive) {
                withAnimation { store.processWalletRequest(item.request.id, approve: item.approve) }
            }
        } message: { item in
            Text(verbatim: "\(store.user(item.request.userID)?.name ?? "") · \(item.request.amount.ringgitCents)")
        }
    }

    private func row(_ request: WalletRequest) -> some View {
        let user = store.user(request.userID)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                if let user { UserAvatar(user: user, size: 40) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: user?.name ?? "—").font(.subheadline.weight(.semibold))
                    Text(verbatim: [user?.walletID, user?.fullPhone].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(request.createdAt, format: .dateTime.day().month().year().hour().minute())
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: (request.kind == .topUp ? request.amount : -request.amount).signedRinggit)
                        .font(.subheadline.weight(.bold)).monospacedDigit()
                    StatusPill(title: request.status == .pending ? request.title : request.statusTitle,
                               tint: request.status == .pending ? .primary : request.tint)
                }
            }
            if request.status == .pending {
                HStack(spacing: 12) {
                    Button("Reject") { confirming = (request, false) }
                        .buttonStyle(.capsule(.destructive))
                    Button("Approve") { confirming = (request, true) }
                        .buttonStyle(.capsule(.success))
                }
            }
        }
        .padding(.vertical, 6)
    }
}

/// The signed-in user's own requests still waiting for the admin.
struct PendingWalletRequests: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let pending = store.myWalletRequests.filter { $0.status == .pending }
        if !pending.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pending Requests").font(.title3.weight(.bold))
                SeparatedRows(data: pending, inset: 0) { request in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(request.title).font(.subheadline.weight(.semibold))
                            Text(request.createdAt, format: .dateTime.day().month().hour().minute())
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(verbatim: request.amount.ringgitCents).font(.subheadline.weight(.semibold)).monospacedDigit()
                        StatusPill(title: request.statusTitle, tint: request.tint)
                    }
                }
                Text("Requests are processed by our team. Your balance updates once approved.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
