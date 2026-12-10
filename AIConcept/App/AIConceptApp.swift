import SwiftUI

@main
struct AIConceptApp: App {
    @State private var store: AppStore
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .chinese
    private let demoPage: DemoPage?

    init() {
        // Launch arguments for demos & screenshots, e.g. `-demoUser admin -demoTab market`.
        let store = AppStore()
        let defaults = UserDefaults.standard
        if let user = defaults.string(forKey: "demoUser") {
            store.signIn(username: user, password: user)
        }
        if let tab = defaults.string(forKey: "demoTab").flatMap(AppTab.init(rawValue:)) {
            store.selectedTab = tab
        }
        if let form = defaults.string(forKey: "demoForm").flatMap(ApplicationKind.init(rawValue:)) {
            store.formRequest = FormRequest(kind: form)
        }
        if let route = defaults.string(forKey: "demoRoute").flatMap(MarketRoute.init(rawValue:)) {
            store.open(route)
        }
        demoPage = defaults.string(forKey: "demoPage").flatMap(DemoPage.init(rawValue:))
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let demoPage {
                    NavigationStack { demoPage.view(store: store) }
                } else {
                    MainTabView()
                }
            }
            .environment(store)
            .appLanguage(language)
            .id(language)
            // Light only: white everywhere.
            .preferredColorScheme(.light)
        }
    }
}

/// Screenshots: `-demoPage wallet` opens one page directly.
private enum DemoPage: String {
    case profile, wallet, transactions, transaction, notifications, bids

    @MainActor @ViewBuilder
    func view(store: AppStore) -> some View {
        switch self {
        case .profile: ProfileView()
        case .wallet: WalletView()
        case .transactions: TransactionsView()
        case .transaction:
            if let tx = store.myTransactions.first { TransactionDetailView(transactionID: tx.id) }
        case .notifications: NotificationsView()
        case .bids: BidHistoryView()
        }
    }
}
