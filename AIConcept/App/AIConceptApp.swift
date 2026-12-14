import SwiftUI

@main
struct AIConceptApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: AppStore
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .chinese
    private let demoPage: DemoPage?
    @State private var isShowingSplash = !UserDefaults.standard.bool(forKey: "skipSplash")

    init() {
        // Launch arguments for demos & screenshots, e.g. `-demoUser admin -demoTab market`.
        let defaults = UserDefaults.standard
        // Any demo argument (screenshots) runs on sample data; otherwise the app is live on Supabase.
        let isDemo = ["demoUser", "demoTab", "demoPage", "demoForm", "demoRoute"].contains { defaults.string(forKey: $0) != nil }
        let store = AppStore(data: isDemo ? .make() : nil)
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
                } else if !store.isLive || store.isSignedIn {
                    MainTabView()
                } else if store.isRestoringSession {
                    // Saved login being checked with the server.
                    ProgressView().controlSize(.large)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.systemBackground))
                } else {
                    // Splash → sign in / register → home: an account is required.
                    SignInView(isRoot: true)
                        .transition(.opacity)
                }
                if isShowingSplash {
                    SplashView { isShowingSplash = false }
                        .transition(.identity)
                        .zIndex(1)
                }
            }
            .liveSync()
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
    case profile, wallet, transactions, transaction, notifications, bids, signIn, register, prizeEditor, participants, orders, inviteCodes, result, keepOrder, completedOrder, invoice, legal, legalDoc, consent

    @MainActor @ViewBuilder
    func view(store: AppStore) -> some View {
        switch self {
        case .signIn: SignInView()
        case .register: NavigationStack { RegisterView {} }
        case .result:
            MainTabView().sheet(isPresented: .constant(true)) {
                ResultNoticeView(notice: Self.demoResult) {}
            }
        default: NavigationStack { page(store: store) }
        }
    }

    private static var demoResult: ResultNotice {
        let order = "WB-" + Date.now.formatted(.iso8601.year().month().day().dateSeparator(.omitted))
        switch UserDefaults.standard.string(forKey: "demoResult") {
        case "auctionLost": return ResultNotice(id: "demo", plateNumber: "VIP 9", kind: .auctionLost)
        case "prizeWon": return ResultNotice(id: "demo", plateNumber: "WXY 8", kind: .prizeWon(orderNumber: order.replacingOccurrences(of: "WB", with: "DP") + "-0001"))
        case "prizeLost": return ResultNotice(id: "demo", plateNumber: "WXY 8", kind: .prizeLost)
        default: return ResultNotice(id: "demo", plateNumber: "VIP 9", kind: .auctionWon(amount: 96_000, orderNumber: order + "-0001"))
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
        case .prizeEditor: PrizePoolEditorView(poolID: store.prizePools.first?.id)
        case .participants: if let pool = store.prizePools.first { PrizeParticipantsView(poolID: pool.id) }
        case .orders: OrderListView(kind: .sell)
        case .inviteCodes: if let admin = store.currentUser { InviteCodesView(admin: admin) }
        case .keepOrder:
            if let app = store.applications.first(where: { $0.kind == .keep }) { ApplicationDetailView(applicationID: app.id) }
        case .completedOrder:
            if let app = store.applications.first(where: { $0.status == .completed && $0.kind != .agent }) {
                ApplicationDetailView(applicationID: app.id)
            }
        case .invoice:
            if let app = store.applications.first(where: { $0.status == .completed && $0.kind != .agent }) {
                ScrollView([.horizontal, .vertical]) {
                    InvoiceDocument(app: app)
                        .frame(width: 595, height: 842)
                        .background(Color.white)
                        .scaleEffect(0.66, anchor: .topLeading)
                        .frame(width: 393, height: 556, alignment: .topLeading)
                }
                .background(Color.gray.opacity(0.2))
            }
        case .legal: LegalCenterView()
        case .legalDoc: LegalDocumentView(doc: .terms)
        case .consent: ConsentSheet(groups: ConsentGroup.account(for: .agent), dismissible: false) {}
        case .signIn, .register, .result: EmptyView()
        }
    }
}
