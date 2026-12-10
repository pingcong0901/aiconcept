import SwiftUI

struct AgentHomeView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        if let agent = store.currentUser {
            content(agent)
        }
    }

    private func content(_ agent: AppUser) -> some View {
        let commissions = store.commissions(for: agent)
        let paid = commissions.filter { $0.status == .paid }.reduce(0) { $0 + $1.amount }
        let pending = commissions.filter { $0.status == .pending }.reduce(0) { $0 + $1.amount }
        let leads = store.leads(for: agent)
        let closed = leads.filter { $0.status == .completed }.count

        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                AdCarousel()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    StatTile(title: "Commission Paid", value: paid.ringgit, symbol: "banknote")
                    StatTile(title: "Pending Commission", value: pending.ringgit, symbol: "hourglass")
                    StatTile(title: "Leads", value: "\(leads.count)", symbol: "person.2")
                    StatTile(title: "Closed Deals", value: "\(closed)", symbol: "checkmark.seal")
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("Quick Actions").font(.title3.weight(.bold))
                    HStack(spacing: 4) {
                        QuickActionButton(title: "List for Client", symbol: "tag.fill", prominent: true) { store.open(.sell) }
                        QuickActionButton(title: "Keep Plate", symbol: "lock.shield.fill") { store.open(.keep) }
                        QuickActionButton(title: "Buyer Request", symbol: "cart.fill") { store.present(.buy) }
                        QuickActionButton(title: "Recruit Agent", symbol: "person.badge.plus") { store.present(.agent) }
                    }
                }

                LiveAuctionsSection()

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Recent Leads") { store.selectedTab = .records }
                    if leads.isEmpty {
                        Text("No leads yet. Share your referral code to get started.")
                            .font(.subheadline).foregroundStyle(.secondary).card()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(leads.prefix(4)) { app in
                                NavigationLink {
                                    ApplicationDetailView(applicationID: app.id)
                                } label: {
                                    ApplicationRow(application: app).padding(.horizontal, 14).padding(.vertical, 10)
                                }
                                .buttonStyle(.plain)
                                if app.id != leads.prefix(4).last?.id { Divider().padding(.leading, 68) }
                            }
                        }
                        .card(padding: 4)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Agent")
        .notificationBell()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Black membership-style card with agent ID and share action.
struct AgentIDCard: View {
    let agent: AppUser

    var body: some View {
        let code = agent.agentCode ?? "—"
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                Text(verbatim: agent.name.initials)
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .foregroundStyle(Color.primary)
                    .background(Color(.systemBackground), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: agent.name).font(.headline)
                    Text("Certified Agent").font(.caption).opacity(0.6)
                }
                Spacer()
                Image(systemName: "star.fill").opacity(0.5)
            }
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Agent ID").font(.caption).opacity(0.6)
                    Text(verbatim: code)
                        .font(.system(size: 30, weight: .heavy))
                        .tracking(3)
                        .monospacedDigit()
                }
                Spacer()
                ShareLink(item: ReferralText.message(code: code)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.capsule(.inverted, fullWidth: false, compact: true))
            }
        }
        .foregroundStyle(Color(.systemBackground))
        .padding(22)
        .background(Color.primary, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

enum ReferralText {
    static func message(code: String) -> String {
        "\(AppConfig.brandName) · Agent \(code)\nBuy, sell or keep your car plate with me. Use referral code \(code)."
    }

    static func plate(_ plate: Plate, code: String?) -> String {
        var text = "\(plate.number.uppercased()) · \(plate.price.ringgit)\n\(AppConfig.brandName)"
        if let code { text += " · Agent \(code)" }
        return text
    }
}
