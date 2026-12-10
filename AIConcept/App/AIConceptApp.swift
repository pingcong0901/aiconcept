import SwiftUI

@main
struct AIConceptApp: App {
    @State private var store: AppStore
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .chinese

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
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(store)
                .appLanguage(language)
                .id(language)
        }
    }
}
