import SwiftUI

/// Admin: record agent commissions and mark them paid.
struct CommissionAdminView: View {
    @Environment(AppStore.self) private var store
    @State private var filter: CommissionStatus?
    @State private var isAdding = false
    @State private var deleting: Commission?

    var body: some View {
        let all = store.commissions.sorted { $0.date > $1.date }
        let items = all.filter { filter == nil || $0.status == filter }
        let paid = all.filter { $0.status == .paid }.reduce(0) { $0 + $1.amount }
        let pending = all.filter { $0.status == .pending }.reduce(0) { $0 + $1.amount }

        List {
            Section {
                HStack(spacing: 12) {
                    StatTile(title: "Paid", value: paid.ringgit, symbol: "checkmark.circle")
                    StatTile(title: "Pending", value: pending.ringgit, symbol: "hourglass")
                }
                Picker(selection: $filter) {
                    Text("All").tag(CommissionStatus?.none)
                    Text("Pending").tag(CommissionStatus?.some(.pending))
                    Text("Paid").tag(CommissionStatus?.some(.paid))
                } label: { EmptyView() }
                .pickerStyle(.segmented)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if items.isEmpty {
                ContentUnavailableView("No Commission Yet", systemImage: "banknote",
                                       description: Text("Tap + to record a commission for an agent."))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(items) { item in
                    row(item)
                        .listRowBackground(Color(.systemBackground))
                        .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { deleting = item } label: { Label("Delete", systemImage: "trash") }
                        }
                        .swipeActions(edge: .leading) {
                            statusButton(item)
                        }
                        .contextMenu {
                            statusButton(item)
                            Button(role: .destructive) { deleting = item } label: { Label("Delete", systemImage: "trash") }
                        }
                }
            }
        }
        .listStyle(.plain)
        .screenBackground()
        .navigationTitle("Commissions")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { isAdding = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel(Text("Add Commission"))
            }
        }
        .sheet(isPresented: $isAdding) { CommissionEditorView() }
        .confirmationDialog("Delete this commission?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { item in
            Button("Delete", role: .destructive) { withAnimation { store.deleteCommission(item.id) } }
        }
    }

    private func row(_ item: Commission) -> some View {
        let agent = store.user(item.agentID)
        return HStack(spacing: 14) {
            PlateView(number: item.plateNumber.isEmpty ? "—" : item.plateNumber, size: .small)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: [agent?.name, agent?.agentCode].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(item.date, format: .dateTime.day().month().year())
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(verbatim: item.amount.ringgit).font(.subheadline.weight(.bold)).monospacedDigit()
                StatusPill(title: item.status.title, tint: item.status.tint)
            }
        }
    }

    private func statusButton(_ item: Commission) -> some View {
        Button {
            withAnimation { store.setCommissionStatus(item.status == .paid ? .pending : .paid, for: item.id) }
        } label: {
            if item.status == .paid {
                Label("Mark Pending", systemImage: "hourglass")
            } else {
                Label("Mark Paid", systemImage: "checkmark.circle")
            }
        }
        .tint(item.status == .paid ? .orange : .green)
    }
}

/// New commission: agent, plate, amount, status.
struct CommissionEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var agentID: UUID?
    @State private var plate = ""
    @State private var amount = ""
    @State private var status: CommissionStatus = .pending

    private var agents: [AppUser] {
        store.users.filter { $0.role == .agent }.sorted { ($0.agentCode ?? "") < ($1.agentCode ?? "") }
    }

    private var isValid: Bool { agentID != nil && (Int(amount) ?? 0) > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Agent", selection: $agentID) {
                        Text("Select").tag(UUID?.none)
                        ForEach(agents) { agent in
                            Text(verbatim: "\(agent.agentCode ?? "") · \(agent.name)").tag(UUID?.some(agent.id))
                        }
                    }
                    TextField("Plate Number", text: $plate)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Amount (RM)", text: $amount)
                        .keyboardType(.numberPad)
                } footer: {
                    if agents.isEmpty { Text("No agents yet.") }
                }
                Section {
                    Picker("Status", selection: $status) {
                        ForEach(CommissionStatus.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Add Commission")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let agentID else { return }
                        store.addCommission(agentID: agentID, plateNumber: plate.trimmingCharacters(in: .whitespaces).uppercased(),
                                            amount: Int(amount) ?? 0, status: status)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!isValid)
                }
            }
            .onChange(of: amount) { _, new in
                let digits = String(new.filter { $0.isASCII && $0.isNumber }.prefix(7))
                if digits != new { amount = digits }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
