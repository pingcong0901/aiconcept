import SwiftUI

/// Admin review queue for every application type.
struct AdminRecordsView: View {
    @Environment(AppStore.self) private var store
    @State private var kind: ApplicationKind?
    @State private var status: ApplicationStatus? = .pending

    private var items: [PlateApplication] {
        store.applications
            .filter { kind == nil || $0.kind == kind }
            .filter { status == nil || $0.status == status }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ChipButton(title: "All", isSelected: kind == nil) { withAnimation(.snappy) { kind = nil } }
                        ForEach(ApplicationKind.allCases) { option in
                            ChipButton(title: option.shortTitle, isSelected: kind == option) {
                                withAnimation(.snappy) { kind = option }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if items.isEmpty {
                ContentUnavailableView("Nothing Here", systemImage: "tray",
                                       description: Text("No applications match this filter."))
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(items) { app in
                        NavigationLink {
                            ApplicationDetailView(applicationID: app.id)
                        } label: {
                            ApplicationRow(application: app, showsApplicant: true)
                        }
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
                .premiumRows()
            }
        }
        .premiumList()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Status", selection: $status.animation(.snappy)) {
                        Text("All Statuses").tag(ApplicationStatus?.none)
                        ForEach(ApplicationStatus.allCases) { Text($0.title).tag(ApplicationStatus?.some($0)) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let status { Text(status.title) } else { Text("All Statuses") }
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                }
                .foregroundStyle(.primary)
            }
        }
    }
}
