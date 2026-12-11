import SwiftUI

// MARK: - Reading

/// One document, in the app's language.
struct LegalDocumentView: View {
    let doc: LegalDoc
    @Environment(\.locale) private var locale
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            if let document = LegalLibrary.document(doc, locale: locale) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: document.title)
                        .font(.title2.weight(.bold))
                        .padding(.bottom, 4)
                    if let date = store.consentDate(doc) {
                        Label {
                            Text("Agreed on \(Text(date, format: .dateTime.year().month().day().hour().minute()))")
                        } icon: {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                        LegalBlockView(block: block)
                    }
                }
                .textSelection(.enabled)
                .padding(20)
            } else {
                ContentUnavailableView("Not Found", systemImage: "doc")
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LegalBlockView: View {
    let block: LegalBlock

    var body: some View {
        switch block.t {
        case "h":
            Text(verbatim: block.x ?? "")
                .font(.headline)
                .padding(.top, 10)
        case "li":
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: "•")
                runs
            }
            .font(.subheadline)
        case "table":
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array((block.rows ?? []).enumerated()), id: \.offset) { index, row in
                    VStack(alignment: .leading, spacing: 4) {
                        if let first = row.first {
                            Text(verbatim: first).font(.subheadline.weight(.semibold))
                        }
                        ForEach(Array(row.dropFirst().enumerated()), id: \.offset) { _, cell in
                            Text(verbatim: cell).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    if index < (block.rows ?? []).count - 1 { Divider() }
                }
            }
            .card()
        default:
            runs.font(.subheadline)
        }
    }

    private var runs: Text {
        var string = AttributedString()
        for (text, bold) in block.runs {
            var part = AttributedString(text)
            if bold { part.inlinePresentationIntent = .stronglyEmphasized }
            string += part
        }
        return Text(string)
    }
}

/// All policies and agreements, with the date the user agreed to each.
struct LegalCenterView: View {
    @Environment(\.locale) private var locale
    @Environment(AppStore.self) private var store

    var body: some View {
        let documents = LegalLibrary.documents(locale: locale)
        List {
            Section {
                ForEach(LegalDoc.allCases.filter(\.isPolicy)) { doc in
                    row(doc, documents[doc.rawValue])
                }
            } header: {
                Text("Policies & Agreements")
            } footer: {
                Text("Version \(LegalDoc.version)")
            }
            .premiumRows()

            Section("Notes & Appendices") {
                ForEach(LegalDoc.allCases.filter { !$0.isPolicy }) { doc in
                    row(doc, documents[doc.rawValue])
                }
            }
            .premiumRows()
        }
        .premiumList()
        .navigationTitle("Legal & Policies")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ doc: LegalDoc, _ document: LegalDocument?) -> some View {
        NavigationLink { LegalDocumentView(doc: doc) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: document?.title ?? doc.rawValue)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                if let date = store.consentDate(doc) {
                    Text("Agreed on \(Text(date, format: .dateTime.year().month().day()))")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Agreeing

/// Tick box + "I have read and agree to <links>". Tapping a link opens that document.
struct ConsentCheckbox: View {
    let group: ConsentGroup
    @Binding var isOn: Bool

    @Environment(\.locale) private var locale
    @State private var reading: LegalDoc?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.2)) { isOn.toggle() }
            } label: {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isOn ? Color.blue : Color.secondary)
            }
            .buttonStyle(.borderless)
            .sensoryFeedback(.selection, trigger: isOn)
            .accessibilityLabel(Text("Agree"))
            .accessibilityValue(isOn ? Text("On") : Text("Off"))

            Text(sentence)
                .font(.subheadline)
                .tint(.blue)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.openURL, OpenURLAction { url in
                    if let doc = LegalDoc(rawValue: url.host() ?? "") { reading = doc }
                    return .handled
                })
        }
        .sheet(item: $reading) { doc in
            NavigationStack {
                LegalDocumentView(doc: doc)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { reading = nil } label: { Image(systemName: "xmark") }
                                .accessibilityLabel(Text("Close"))
                        }
                    }
            }
        }
    }

    /// "I have read and agree to %@" in the app language, with the titles as links.
    private var sentence: AttributedString {
        let format = AppLanguage.localized("I have read and agree to %@")
        let parts = format.components(separatedBy: "%@")
        var result = AttributedString(parts.first ?? "")
        result += links
        if parts.count > 1 { result += AttributedString(parts[1]) }
        return result
    }

    private var links: AttributedString {
        let documents = LegalDocs(locale: locale)
        var result = AttributedString()
        let separator = LegalLibrary.languageCode(for: locale) == "zh" ? "、" : ", "
        for (index, doc) in group.documents.enumerated() {
            if index > 0 { result += AttributedString(separator) }
            var part = AttributedString(documents.title(doc))
            part.link = URL(string: "legal://\(doc.rawValue)")
            part.underlineStyle = .single
            result += part
        }
        return result
    }
}

/// Titles without numbering, for inline use.
@MainActor
private struct LegalDocs {
    let map: [String: LegalDocument]
    init(locale: Locale) { map = LegalLibrary.documents(locale: locale) }
    func title(_ doc: LegalDoc) -> String { map[doc.rawValue]?.shortTitle ?? doc.rawValue }
}

/// "Please read and agree" sheet: one tick box per group, then Agree.
struct ConsentSheet: View {
    let groups: [ConsentGroup]
    var dismissible = true
    let onAgree: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var ticked: Set<String> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.blue, in: Circle())
                    Text("Please Read and Agree").font(.title2.weight(.bold))
                    Text("Tap a document's name to read it in full. Your agreement and its time are recorded.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    VStack(spacing: 16) {
                        ForEach(groups) { group in
                            ConsentCheckbox(group: group, isOn: Binding(
                                get: { ticked.contains(group.id) },
                                set: { if $0 { ticked.insert(group.id) } else { ticked.remove(group.id) } }))
                        }
                    }
                    .card()
                }
                .padding(24)
            }
            .screenBackground()
            .bottomBar {
                Button("Agree and Continue") {
                    onAgree()
                    dismiss()
                }
                .buttonStyle(.capsule(.accent))
                .disabled(ticked.count < groups.count)
            }
            .toolbar {
                if dismissible {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(Text("Close"))
                    }
                }
            }
        }
        .interactiveDismissDisabled(!dismissible)
    }
}

extension View {
    /// Presents a `ConsentRequest`; agreeing records the consent and runs its action.
    func consentSheet(_ request: Binding<ConsentRequest?>) -> some View {
        modifier(ConsentSheetModifier(request: request))
    }

    /// Asks a signed-in user for any account consents they haven't given (all roles).
    func accountConsentGate() -> some View { modifier(AccountConsentGate()) }
}

private struct ConsentSheetModifier: ViewModifier {
    @Binding var request: ConsentRequest?
    @Environment(AppStore.self) private var store

    func body(content: Content) -> some View {
        content.sheet(item: $request) { request in
            ConsentSheet(groups: request.groups) {
                store.recordConsent(request.groups)
                // Let this sheet close before the action presents anything.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { request.action() }
            }
        }
    }
}

private struct AccountConsentGate: ViewModifier {
    @Environment(AppStore.self) private var store

    /// Screenshots launch straight into a demo user.
    private var isEnabled: Bool { UserDefaults.standard.string(forKey: "demoUser") == nil }

    func body(content: Content) -> some View {
        let missing = isEnabled ? store.missingAccountConsents : []
        content.fullScreenCover(isPresented: Binding(get: { !missing.isEmpty }, set: { _ in })) {
            ConsentSheet(groups: missing, dismissible: false) {
                store.recordConsent(missing)
            }
        }
    }
}
