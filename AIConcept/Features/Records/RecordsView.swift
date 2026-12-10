import SwiftUI

/// 记录: search → filter bar → hairline-separated list.
/// Customers see their own orders, agents their leads, admins every application.
struct RecordsView: View {
    @Environment(AppStore.self) private var store
    @State private var query = ""
    @State private var kind: ApplicationKind?
    @State private var status: ApplicationStatus?

    private var source: [PlateApplication] {
        switch store.role {
        case .customer: store.myApplications
        case .agent: store.currentUser.map { store.leads(for: $0) } ?? []
        case .admin: store.applications
        }
    }

    private var kinds: [ApplicationKind] {
        store.role == .customer ? [.sell, .consign, .keep, .buy] : ApplicationKind.allCases
    }

    private var items: [PlateApplication] {
        let search = query.replacingOccurrences(of: " ", with: "").uppercased()
        return source
            .filter { kind == nil || $0.kind == kind }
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
                filterBar
                    .padding(.bottom, 4)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if items.isEmpty {
                emptyState
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(items) { app in
                    NavigationLink {
                        ApplicationDetailView(applicationID: app.id)
                    } label: {
                        ApplicationRow(application: app, showsApplicant: store.role != .customer)
                    }
                    .listRowBackground(Color(.systemBackground))
                    .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 56 }
                    .swipeActions(edge: .trailing) {
                        if store.role == .admin {
                            Button { withAnimation { store.setStatus(.rejected, for: app.id) } } label: {
                                Label("Reject", systemImage: "xmark")
                            }
                            .tint(.red)
                            Button { withAnimation { store.setStatus(.approved, for: app.id) } } label: {
                                Label("Approve", systemImage: "checkmark")
                            }
                            .tint(.green)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .screenBackground()
        .animation(.snappy, value: items.map(\.id))
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ChipButton(title: "All", isSelected: kind == nil) { withAnimation(.snappy) { kind = nil } }
                    ForEach(kinds) { option in
                        ChipButton(title: option.shortTitle, isSelected: kind == option) {
                            withAnimation(.snappy) { kind = option }
                        }
                    }
                }
                .padding(.leading, 20)
                .padding(.trailing, 4)
            }

            Menu {
                Picker("Status", selection: $status.animation(.snappy)) {
                    Text("All Statuses").tag(ApplicationStatus?.none)
                    ForEach(ApplicationStatus.allCases) { Text($0.title).tag(ApplicationStatus?.some($0)) }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(status == nil ? Color.primary : Color(.systemBackground))
                    .frame(width: 38, height: 38)
                    .background(status == nil ? Color(.tertiarySystemFill) : Color.primary, in: Circle())
            }
            .accessibilityLabel(Text("Status"))
            .padding(.trailing, 20)
        }
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var emptyState: some View {
        if source.isEmpty, store.role == .customer {
            ContentUnavailableView {
                Label("No Orders Yet", systemImage: "doc.text")
            } description: {
                Text("Sell, consign, keep or buy a plate and track it here.")
            } actions: {
                Button("Go to Market") { store.selectedTab = .market }
                    .buttonStyle(.capsule(fullWidth: false))
            }
            .padding(.top, 40)
        } else {
            ContentUnavailableView("Nothing Here", systemImage: "tray",
                                   description: Text("No records match this filter."))
                .padding(.top, 40)
        }
    }
}
