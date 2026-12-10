import SwiftUI

struct AgentRecordsView: View {
    @Environment(AppStore.self) private var store

    private enum Segment: String, CaseIterable, Identifiable {
        case leads, commissions, team
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .leads: "Leads"
            case .commissions: "Commission"
            case .team: "Referrals"
            }
        }
    }

    @State private var segment: Segment = .leads

    var body: some View {
        if let agent = store.currentUser {
            List {
                Section {
                    Picker("Records", selection: $segment.animation(.snappy)) {
                        ForEach(Segment.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                switch segment {
                case .leads: leads(agent)
                case .commissions: commissions(agent)
                case .team: team(agent)
                }
            }
            .premiumList()
        }
    }

    @ViewBuilder
    private func leads(_ agent: AppUser) -> some View {
        let leads = store.leads(for: agent)
        if leads.isEmpty {
            ContentUnavailableView("No Leads Yet", systemImage: "person.2",
                                   description: Text("Applications from your clients appear here."))
                .listRowBackground(Color.clear)
        } else {
            Section {
                ForEach(leads) { app in
                    NavigationLink {
                        ApplicationDetailView(applicationID: app.id)
                    } label: {
                        ApplicationRow(application: app, showsApplicant: true)
                    }
                }
            }
            .premiumRows()
        }
    }

    @ViewBuilder
    private func commissions(_ agent: AppUser) -> some View {
        let items = store.commissions(for: agent)
        let paid = items.filter { $0.status == .paid }.reduce(0) { $0 + $1.amount }
        let pending = items.filter { $0.status == .pending }.reduce(0) { $0 + $1.amount }

        Section {
            HStack(spacing: 12) {
                StatTile(title: "Paid", value: paid.ringgit, symbol: "checkmark.circle")
                StatTile(title: "Pending", value: pending.ringgit, symbol: "hourglass")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }

        if items.isEmpty {
            ContentUnavailableView("No Commission Yet", systemImage: "banknote")
                .listRowBackground(Color.clear)
        } else {
            Section("History") {
                ForEach(items) { item in
                    HStack(spacing: 14) {
                        PlateView(number: item.plateNumber, size: .small)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: item.amount.ringgit).font(.subheadline.weight(.semibold)).monospacedDigit()
                            Text(item.date, format: .dateTime.day().month().year())
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        StatusPill(title: item.status.title, tint: item.status.tint)
                    }
                }
            }
            .premiumRows()
        }
    }

    @ViewBuilder
    private func team(_ agent: AppUser) -> some View {
        let people = store.referrals(for: agent)
        if people.isEmpty {
            ContentUnavailableView("No Referrals Yet", systemImage: "person.badge.plus",
                                   description: Text("Share your agent ID to invite clients and agents."))
                .listRowBackground(Color.clear)
        } else {
            Section {
                ForEach(people) { user in
                    UserRow(user: user)
                }
            }
            .premiumRows()
        }
    }
}

struct UserRow: View {
    let user: AppUser

    var body: some View {
        HStack(spacing: 14) {
            AvatarView(name: user.name, size: 42)
                .opacity(user.isActive ? 1 : 0.4)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: user.name).font(.subheadline.weight(.semibold))
                Text(verbatim: [user.agentCode, user.phone].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if !user.isActive {
                StatusPill(title: "Disabled", tint: .red)
            } else {
                StatusPill(title: user.role.title, tint: .secondary)
            }
        }
    }
}
