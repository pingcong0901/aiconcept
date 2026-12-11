import SwiftUI

/// Admin order list for one service (sell / consign / keep / buy):
/// search → native segmented status filter → orders.
struct OrderListView: View {
    let kind: ApplicationKind

    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var status: ApplicationStatus?

    private var title: LocalizedStringKey {
        switch kind {
        case .sell: "Sell Orders"
        case .consign: "Consign Orders"
        case .keep: "Keep Orders"
        case .buy: "Buy Orders"
        case .agent: "Agent Applications"
        }
    }

    private var orders: [PlateApplication] { store.applications.filter { $0.kind == kind } }

    private var items: [PlateApplication] {
        let search = query.replacingOccurrences(of: " ", with: "").uppercased()
        return orders
            .filter { status == nil || $0.status == status }
            .filter { app in
                guard !search.isEmpty else { return true }
                return [app.orderNumber, app.plateNumber, app.name, app.phone]
                    .contains { $0.replacingOccurrences(of: " ", with: "").uppercased().contains(search) }
            }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        let items = items

        List {
            Group {
                SearchField(prompt: "Search order number, plate or name", text: $query)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                Picker("Status", selection: $status.animation(.snappy)) {
                    Text("All").tag(ApplicationStatus?.none)
                    ForEach(ApplicationStatus.allCases) { option in
                        Text(option.title).tag(ApplicationStatus?.some(option))
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if items.isEmpty {
                ContentUnavailableView("No Orders", systemImage: "doc.text",
                                       description: Text("No orders match this filter."))
                    .padding(.top, 40)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(items) { app in
                    NavigationLink {
                        ApplicationDetailView(applicationID: app.id)
                    } label: {
                        ApplicationRow(application: app, showsApplicant: true)
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 56 }
                    .swipeActions(edge: .trailing) {
                        Button { withAnimation { store.setStatus(.rejected, for: app.id) } } label: {
                            Label("Reject", systemImage: "xmark")
                        }
                        .tint(.red)
                        Button { withAnimation { store.setStatus(.approved, for: app.id) } } label: {
                            Label("Approve", systemImage: "checkmark")
                        }
                        .tint(.green)
                    }
                    .swipeActions(edge: .leading) {
                        Button { withAnimation { store.setStatus(.contacted, for: app.id) } } label: {
                            Label("Contacted", systemImage: "phone")
                        }
                        .tint(.blue)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .screenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy, value: items.map(\.id))
    }
}

extension View {
    /// Admin: top-right button to the order list of this service.
    func adminOrdersButton(_ kind: ApplicationKind) -> some View {
        modifier(AdminOrdersButton(kind: kind))
    }
}

private struct AdminOrdersButton: ViewModifier {
    let kind: ApplicationKind
    @Environment(AppStore.self) private var store
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if store.role == .admin {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { isShowing = true } label: {
                            Image(systemName: "list.clipboard")
                                .overlay(alignment: .topTrailing) {
                                    let pending = store.applications.filter { $0.kind == kind && $0.status == .pending }.count
                                    if pending > 0 {
                                        Circle().fill(.red).frame(width: 8, height: 8).offset(x: 3, y: -2)
                                    }
                                }
                        }
                        .accessibilityLabel(Text("Orders"))
                    }
                }
            }
            .navigationDestination(isPresented: $isShowing) { OrderListView(kind: kind) }
    }
}
