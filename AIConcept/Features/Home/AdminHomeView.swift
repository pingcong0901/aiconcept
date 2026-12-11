import SwiftUI

struct AdminHomeView: View {
    @Environment(AppStore.self) private var store
    @State private var isAddingPlate = false
    @State private var isCreatingAuction = false

    var body: some View {
        let listed = store.plates.filter { $0.status == .available }
        let agents = store.users.filter { $0.role == .agent }

        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                AdCarousel()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    StatTile(title: "Pending Review", value: "\(store.pendingApplications.count)", symbol: "tray.full")
                    StatTile(title: "Live Auctions", value: "\(store.auctions(.live).count)", symbol: "hammer")
                    StatTile(title: "Plates Listed", value: "\(listed.count)", symbol: "rectangle.on.rectangle")
                    StatTile(title: "Agents", value: "\(agents.count)", symbol: "person.2")
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("Quick Actions").font(.title3.weight(.bold))
                    HStack(spacing: 4) {
                        QuickActionButton(title: "Add Plate", symbol: "plus", prominent: true) { isAddingPlate = true }
                        QuickActionButton(title: "New Auction", symbol: "hammer.fill") { isCreatingAuction = true }
                        QuickActionButton(title: "Review", symbol: "tray.full.fill") { store.selectedTab = .records }
                        NavigationLink {
                            UserManagementView()
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "person.3.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(width: 58, height: 58)
                                    .background(Color(.secondarySystemBackground), in: Circle())
                                Text("Users").font(.caption.weight(.medium))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PressableStyle())
                        .foregroundStyle(.primary)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Awaiting Review") { store.selectedTab = .records }
                    let pending = Array(store.pendingApplications.prefix(5))
                    if pending.isEmpty {
                        Label("All caught up", systemImage: "checkmark.circle")
                            .font(.subheadline).foregroundStyle(.secondary).card()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(pending) { app in
                                NavigationLink {
                                    ApplicationDetailView(applicationID: app.id)
                                } label: {
                                    ApplicationRow(application: app, showsApplicant: true)
                                        .padding(.horizontal, 14).padding(.vertical, 10)
                                }
                                .buttonStyle(.plain)
                                if app.id != pending.last?.id { Divider().padding(.leading, 68) }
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
        .navigationTitle("Dashboard")
        .notificationBell()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isAddingPlate) { PlateEditorView(plate: nil) }
        .sheet(isPresented: $isCreatingAuction) { AuctionEditorView() }
    }
}
