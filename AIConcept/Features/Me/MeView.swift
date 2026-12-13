import SwiftUI

struct MeView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .chinese
    @State private var isConfirmingSignOut = false
    @State private var isAddingPlate = false
    @State private var isCreatingAuction = false

    var body: some View {
        List {
            Section { header }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

            if store.isSignedIn {
                Section {
                    NavigationLink { WalletView() } label: {
                        LabeledContent {
                            Text(verbatim: store.balance.ringgitCents)
                                .monospacedDigit()
                        } label: {
                            Label("My Wallet", systemImage: "wallet.pass")
                        }
                    }
                }
                .premiumRows()
                .foregroundStyle(.primary)
            }

            switch store.role {
            case .customer: customerSection
            case .agent: agentSection
            case .admin: adminSection
            }

            Section("Preferences") {
                Picker(selection: $language) {
                    ForEach(AppLanguage.allCases) { option in
                        option.label.tag(option)
                    }
                } label: {
                    Label("Language", systemImage: "globe")
                }
            }
            .premiumRows()

            Section("Support") {
                Button {
                    if let url = AppConfig.whatsappURL(message: "Hi \(AppConfig.brandName)") { openURL(url) }
                } label: {
                    Label("Contact Us on WhatsApp", systemImage: "message")
                }
                NavigationLink { LegalCenterView() } label: {
                    Label("Legal & Policies", systemImage: "building.columns")
                }
                NavigationLink { LegalDocumentView(doc: .privacy) } label: {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
                NavigationLink { LegalDocumentView(doc: .terms) } label: {
                    Label("Terms & Conditions", systemImage: "doc.text")
                }
                LabeledContent {
                    Text(verbatim: AppConfig.version)
                } label: {
                    Label("Version", systemImage: "info.circle")
                }
            }
            .premiumRows()
            .foregroundStyle(.primary)

            if store.isSignedIn {
                Section {
                    Button("Sign Out", role: .destructive) { isConfirmingSignOut = true }
                        .buttonStyle(.capsule(.destructive))
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
        .premiumList()
        .navigationTitle("Me")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign out of your account?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
            Button("Sign Out", role: .destructive) { store.signOut() }
        }
        .sheet(isPresented: $isAddingPlate) { PlateEditorView(plate: nil) }
        .sheet(isPresented: $isCreatingAuction) { AuctionEditorView() }
    }

    // MARK: Header

    @ViewBuilder
    private var header: some View {
        if let user = store.currentUser {
            NavigationLink { ProfileView() } label: {
                profileHeader(user)
            }
            .buttonStyle(PressableStyle())
        } else {
            guestHeader
        }
    }

    private func profileHeader(_ user: AppUser) -> some View {
            HStack(spacing: 16) {
                UserAvatar(user: user, size: 68)
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: user.name).font(.title2.weight(.bold))
                    HStack(spacing: 6) {
                        StatusPill(title: user.role.title, tint: .primary)
                        if let code = user.agentCode {
                            Text(verbatim: code).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        } else {
                            Text(verbatim: "@\(user.username)").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
            }
            .padding(.vertical, 8)
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
    }

    private var guestHeader: some View {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.secondary)
                        .frame(width: 68, height: 68)
                        .background(Color(.secondarySystemBackground), in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Guest").font(.title2.weight(.bold))
                        Text("Sign in to bid on plates and track your applications.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Button("Sign In") { store.isShowingSignIn = true }
                    .buttonStyle(.capsulePrimary)
            }
            .padding(.vertical, 8)
    }

    // MARK: Role sections

    private var customerSection: some View {
        Section("Services") {
            ForEach(ApplicationKind.allCases) { kind in
                Button { store.start(kind) } label: {
                    Label(kind.title, systemImage: kind.symbol)
                }
            }
        }
        .premiumRows()
        .foregroundStyle(.primary)
    }

    @ViewBuilder
    private var agentSection: some View {
        if let agent = store.currentUser {
            Section {
                NavigationLink { ReferralView(agent: agent) } label: {
                    Label("My Referral Code", systemImage: "qrcode")
                }
                NavigationLink { CommissionsView() } label: {
                    Label("Commission", systemImage: "banknote")
                }
                NavigationLink { MyReferralsView() } label: {
                    Label("Referrals", systemImage: "person.2")
                }
                Button { store.open(.sell) } label: { Label("List a Plate for a Client", systemImage: "tag") }
                Button { store.open(.keep) } label: { Label("Keep Plate for a Client", systemImage: "lock.shield") }
                Button { store.present(.buy) } label: { Label("Buyer Request", systemImage: "cart") }
                Button { store.present(.agent) } label: { Label("Recruit an Agent", systemImage: "person.badge.plus") }
            } header: {
                Text("Agent Tools")
            }
            .premiumRows()
            .foregroundStyle(.primary)
        }
    }

    private var adminSection: some View {
        Section("Management") {
            if let admin = store.currentUser {
                NavigationLink { InviteCodesView(admin: admin) } label: {
                    Label("My Referral Code", systemImage: "qrcode")
                }
            }
            NavigationLink { UserManagementView() } label: {
                Label("Users & Agents", systemImage: "person.3")
            }
            NavigationLink { CommissionAdminView() } label: {
                Label("Commissions", systemImage: "banknote")
            }
            NavigationLink { WalletRequestsView() } label: {
                LabeledContent {
                    Text(verbatim: "\(store.pendingWalletRequests.count)")
                } label: {
                    Label("Wallet Requests", systemImage: "wallet.pass")
                }
            }
            Button { isAddingPlate = true } label: { Label("Add Plate", systemImage: "plus.rectangle") }
            Button { isCreatingAuction = true } label: { Label("New Auction", systemImage: "hammer") }
            Button { store.selectedTab = .records } label: {
                LabeledContent {
                    Text(verbatim: "\(store.pendingApplications.count)")
                } label: {
                    Label("Pending Applications", systemImage: "tray.full")
                }
            }
        }
        .premiumRows()
        .foregroundStyle(.primary)
    }
}
