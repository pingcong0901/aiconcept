import SwiftUI

/// Agent commission history (Me → Agent Tools).
struct CommissionsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let items = store.currentUser.map { store.commissions(for: $0) } ?? []
        let paid = items.filter { $0.status == .paid }.reduce(0) { $0 + $1.amount }
        let pending = items.filter { $0.status == .pending }.reduce(0) { $0 + $1.amount }

        List {
            HStack(spacing: 12) {
                StatTile(title: "Paid", value: paid.ringgit, symbol: "checkmark.circle")
                StatTile(title: "Pending", value: pending.ringgit, symbol: "hourglass")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if items.isEmpty {
                ContentUnavailableView("No Commission Yet", systemImage: "banknote")
                    .listRowSeparator(.hidden)
            } else {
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
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                }
            }
        }
        .listStyle(.plain)
        .screenBackground()
        .navigationTitle("Commission")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// People who signed up with the agent's code.
struct MyReferralsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let people = store.currentUser.map { store.referrals(for: $0) } ?? []
        Group {
            if people.isEmpty {
                ContentUnavailableView("No Referrals Yet", systemImage: "person.badge.plus",
                                       description: Text("Share your agent ID to invite clients and agents."))
            } else {
                List(people) { user in
                    UserRow(user: user)
                        .listRowBackground(Color(.systemBackground))
                        .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                }
                .listStyle(.plain)
            }
        }
        .screenBackground()
        .navigationTitle("Referrals")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct UserRow: View {
    let user: AppUser

    var body: some View {
        HStack(spacing: 14) {
            UserAvatar(user: user, size: 42)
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
