import SwiftUI

/// Admin: browse users, change roles, disable accounts.
struct UserManagementView: View {
    @Environment(AppStore.self) private var store
    @State private var role: UserRole = .agent
    @State private var query = ""

    private var users: [AppUser] {
        store.users
            .filter { $0.role == role }
            .filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
                || $0.phone.contains(query) || ($0.agentCode ?? "").localizedCaseInsensitiveContains(query) }
            .sorted { $0.joinedAt > $1.joinedAt }
    }

    var body: some View {
        List {
            Section {
                Picker("Role", selection: $role.animation(.snappy)) {
                    ForEach(UserRole.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if users.isEmpty {
                ContentUnavailableView.search(text: query)
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(users) { user in
                        Menu {
                            Section {
                                ForEach(UserRole.allCases) { option in
                                    Button {
                                        withAnimation { store.setRole(option, for: user.id) }
                                    } label: {
                                        Label(option.title, systemImage: option == user.role ? "checkmark" : option.symbol)
                                    }
                                }
                            } header: {
                                Text("Change Role")
                            }
                            if let url = AppConfig.whatsappURL(phone: user.phone) {
                                Link(destination: url) { Label("WhatsApp", systemImage: "message") }
                            }
                            Button(role: user.isActive ? .destructive : nil) {
                                withAnimation { store.toggleActive(user.id) }
                            } label: {
                                if user.isActive {
                                    Label("Disable Account", systemImage: "nosign")
                                } else {
                                    Label("Enable Account", systemImage: "checkmark.circle")
                                }
                            }
                        } label: {
                            UserRow(user: user)
                        }
                        .foregroundStyle(.primary)
                    }
                }
                .premiumRows()
            }
        }
        .premiumList()
        .navigationTitle("Users & Agents")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Text("Name, phone or agent ID"))
    }
}
