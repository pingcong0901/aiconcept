import SwiftUI

@main
struct AIConceptApp: App {
    @State private var store: AppStore
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .chinese
    private let demoPage: DemoPage?
    @State private var isShowingSplash = !UserDefaults.standard.bool(forKey: "skipSplash")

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
            ZStack {
                if let demoPage {
                    demoPage.view(store: store)
                } else {
                    MainTabView()
                }
                if isShowingSplash {
                    SplashView { isShowingSplash = false }
                        .transition(.identity)
                        .zIndex(1)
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
    case profile, wallet, transactions, transaction, notifications, bids, signIn, register, prizeEditor, participants, orders, inviteCodes

    @MainActor @ViewBuilder
    func view(store: AppStore) -> some View {
        switch self {
        case .signIn: SignInView()
        case .register: NavigationStack { RegisterView {} }
        default: NavigationStack { page(store: store) }
        }
    }

    @MainActor @ViewBuilder
    private func page(store: AppStore) -> some View {
        switch self {
        case .profile: ProfileView()
        case .wallet: WalletView()
        case .transactions: TransactionsView()
        case .transaction:
            if let tx = store.myTransactions.first { TransactionDetailView(transactionID: tx.id) }
        case .notifications: NotificationsView()
        case .bids: BidHistoryView()
        case .prizeEditor: PrizePoolEditorView()
        case .participants: PrizeParticipantsView()
        case .orders: OrderListView(kind: .sell)
        case .inviteCodes: if let admin = store.currentUser { InviteCodesView(admin: admin) }
        case .signIn, .register: EmptyView()
        }
    }
}
