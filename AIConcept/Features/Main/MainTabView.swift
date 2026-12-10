import SwiftUI

/// One app, three roles: every tab swaps its content by the signed-in role.
struct MainTabView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store

        TabView(selection: $store.selectedTab) {
            NavigationStack { HomeTab() }
                .tabItem { Label("Home", systemImage: "house") }
                .tag(AppTab.home)

            NavigationStack(path: $store.marketPath) { MarketView() }
                .tabItem { Label("Market", systemImage: "bag") }
                .tag(AppTab.market)

            NavigationStack { AuctionListView() }
                .tabItem { Label("Bidding", systemImage: "hammer") }
                .badge(store.auctions(.live).count)
                .tag(AppTab.bidding)

            NavigationStack { RecordsTab() }
                .tabItem { Label("Records", systemImage: "list.bullet.rectangle.portrait") }
                .badge(store.role == .admin ? store.pendingApplications.count : 0)
                .tag(AppTab.records)

            NavigationStack { MeView() }
                .tabItem { Label("Me", systemImage: "person") }
                .tag(AppTab.me)
        }
        .tint(.primary)
        .sheet(item: $store.formRequest) { request in
            ApplicationFormView(request: request)
        }
        .sheet(isPresented: $store.isShowingSignIn) {
            SignInView()
        }
        .animation(.snappy, value: store.role)
    }
}

private struct HomeTab: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        switch store.role {
        case .customer: CustomerHomeView()
        case .agent: AgentHomeView()
        case .admin: AdminHomeView()
        }
    }
}

private struct RecordsTab: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            if !store.isSignedIn {
                SignInPrompt()
            } else {
                switch store.role {
                case .customer: CustomerRecordsView()
                case .agent: AgentRecordsView()
                case .admin: AdminRecordsView()
                }
            }
        }
        .navigationTitle("Records")
        .navigationBarTitleDisplayMode(.inline)
    }
}
