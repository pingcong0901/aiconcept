import SwiftUI

/// 流水: search → filter bar → hairline-separated list → detail.
struct TransactionsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var direction: Filter = .all
    @State private var purpose: TransactionPurpose?

    enum Filter: Hashable {
        case all, income, expense
        case purpose(TransactionPurpose)

        var title: LocalizedStringKey {
            switch self {
            case .all: "All"
            case .income: "Income"
            case .expense: "Expense"
            case .purpose(let purpose): purpose.title
            }
        }

        func matches(_ tx: WalletTransaction) -> Bool {
            switch self {
            case .all: true
            case .income: tx.isIncome
            case .expense: !tx.isIncome
            case .purpose(let purpose): tx.purpose == purpose
            }
        }
    }

    private var items: [WalletTransaction] {
        let search = query.replacingOccurrences(of: " ", with: "").uppercased()
        return store.myTransactions.filter { tx in
            guard direction.matches(tx) else { return false }
            if let purpose, tx.purpose != purpose { return false }
            guard !search.isEmpty else { return true }
            return [tx.transactionNumber, tx.receiptNumber, tx.note, tx.from, tx.to, String(tx.amount.magnitude)]
                .contains { $0.replacingOccurrences(of: " ", with: "").uppercased().contains(search) }
        }
    }

    var body: some View {
        let items = items

        List {
            Group {
                SearchField(prompt: "Search transaction number, receipt or note", text: $query)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                HStack(spacing: 8) {
                    Picker("Type", selection: $direction.animation(.snappy)) {
                        Text("All").tag(Filter.all)
                        Text("Income").tag(Filter.income)
                        Text("Expense").tag(Filter.expense)
                    }
                    .pickerStyle(.segmented)

                    Menu {
                        Picker("Purpose", selection: $purpose.animation(.snappy)) {
                            Text("All Purposes").tag(TransactionPurpose?.none)
                            ForEach(TransactionPurpose.allCases) { option in
                                Label(option.title, systemImage: option.symbol).tag(TransactionPurpose?.some(option))
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(purpose == nil ? Color.primary : Color(.systemBackground))
                            .frame(width: 38, height: 38)
                            .background(purpose == nil ? Color(.tertiarySystemFill) : Color.primary, in: Circle())
                    }
                    .accessibilityLabel(Text("Purpose"))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if items.isEmpty {
                ContentUnavailableView("No Transactions", systemImage: "list.bullet.rectangle",
                                       description: Text("No transactions match this filter."))
                    .padding(.top, 40)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(items) { tx in
                    NavigationLink { TransactionDetailView(transactionID: tx.id) } label: {
                        TransactionRow(transaction: tx)
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 54 }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .screenBackground()
        .navigationTitle("Transactions")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy, value: items.map(\.id))
    }
}

/// 流水详情 with export / print receipt and Done.
struct TransactionDetailView: View {
    let transactionID: UUID

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var receiptURL: URL?

    var body: some View {
        if let tx = store.transaction(transactionID) {
            content(tx)
        } else {
            ContentUnavailableView("Not Found", systemImage: "doc")
        }
    }

    private func content(_ tx: WalletTransaction) -> some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    SymbolCircle(symbol: tx.purpose.symbol, size: 60)
                    Text(tx.purpose.title).font(.headline)
                    Text(verbatim: tx.amount.signedRinggit)
                        .font(.system(size: 38, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(tx.isIncome ? Color.green : Color.primary)
                    StatusPill(title: "Successful", tint: .green)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)

                TransactionFields(transaction: tx)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Transaction Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let receiptURL {
                        ShareLink(item: receiptURL) {
                            Label("Export Receipt", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button { printReceipt() } label: {
                        Label("Print", systemImage: "printer")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(Text("Receipt"))
            }
        }
        .bottomBar {
            Button("Done") { dismiss() }
                .buttonStyle(.capsule(.accent))
        }
        .task(id: tx.id) {
            receiptURL = ReceiptRenderer.pdf(for: tx, locale: locale)
        }
    }

    private func printReceipt() {
        guard let receiptURL else { return }
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = receiptURL.deletingPathExtension().lastPathComponent
        controller.printInfo = info
        controller.printingItem = receiptURL
        controller.present(animated: true)
    }
}

/// The labelled fields, shared by the screen and the PDF receipt.
struct TransactionFields: View {
    let transaction: WalletTransaction

    var body: some View {
        let tx = transaction
        VStack(spacing: 0) {
            row("Amount") { Text(verbatim: tx.amount.signedRinggit).monospacedDigit() }
            row("Date") { Text(tx.date, format: .dateTime.year().month().day()) }
            row("Time") { Text(tx.date, format: .dateTime.hour().minute().second()) }
            row("From") { Text(verbatim: tx.from).monospaced() }
            row("To") { Text(verbatim: tx.to).monospaced() }
            row("Transaction No.") { Text(verbatim: tx.transactionNumber).monospaced() }
            row("Receipt No.") { Text(verbatim: tx.receiptNumber).monospaced() }
            row("Purpose") { Text(tx.purpose.title) }
            row("Note", last: true) { Text(verbatim: tx.note.isEmpty ? "—" : tx.note) }
        }
    }

    private func row<Value: View>(_ title: LocalizedStringKey, last: Bool = false,
                                  @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).foregroundStyle(.secondary)
                Spacer(minLength: 16)
                value()
                    .fontWeight(.medium)
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
            .font(.subheadline)
            .padding(.vertical, 14)
            if !last { Divider() }
        }
    }
}

// MARK: - Receipt PDF

enum ReceiptRenderer {
    @MainActor
    static func pdf(for tx: WalletTransaction, locale: Locale) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Receipt-\(tx.receiptNumber).pdf")
        let renderer = ImageRenderer(content: ReceiptDocument(transaction: tx)
            .environment(\.locale, locale)
            .environment(\.colorScheme, .light))
        renderer.proposedSize = ProposedViewSize(width: 595, height: 842)
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: CGSize(width: 595, height: 842))
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}

/// A4 receipt page.
private struct ReceiptDocument: View {
    let transaction: WalletTransaction

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: AppConfig.brandName).font(.system(size: 26, weight: .heavy))
                Spacer()
                Text("Receipt").font(.system(size: 20, weight: .semibold)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(transaction.purpose.title).font(.system(size: 15)).foregroundStyle(.secondary)
                Text(verbatim: transaction.amount.signedRinggit).font(.system(size: 34, weight: .bold))
            }
            TransactionFields(transaction: transaction)
            Spacer()
            Text("This receipt was generated electronically and needs no signature.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(48)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
        .foregroundStyle(.black)
    }
}
