import SwiftUI

struct MarketFilter: Equatable {
    var prefix = ""
    var minPrice = ""
    var maxPrice = ""
    var status: PlateStatus?
    var sort: PlateSort = .newest

    var isActive: Bool { !prefix.isEmpty || !minPrice.isEmpty || !maxPrice.isEmpty || status != nil }
}

/// 购买车牌: search, filter bar, two-column plate grid; tapping a plate offers WhatsApp customer service.
struct BuyPlatesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL

    @State private var query = ""
    @State private var digits: Int?
    @State private var filter = MarketFilter()
    @State private var isShowingFilter = false
    @State private var isAddingPlate = false
    @State private var editingPlate: Plate?
    @State private var selectedPlate: Plate?

    private let digitOptions: [(Int?, LocalizedStringKey)] = [
        (nil, "All"), (1, "1 Digit"), (2, "2 Digits"), (3, "3 Digits"), (4, "4 Digits"),
    ]

    private var results: [Plate] {
        let search = query.replacingOccurrences(of: " ", with: "").uppercased()
        let minPrice = Int(filter.minPrice)
        let maxPrice = Int(filter.maxPrice)
        let prefix = filter.prefix.uppercased().trimmingCharacters(in: .whitespaces)

        let list = store.plates.filter { plate in
            if !search.isEmpty, !plate.number.replacingOccurrences(of: " ", with: "").uppercased().contains(search) { return false }
            if let digits, plate.digits != digits { return false }
            if !prefix.isEmpty, !plate.prefix.hasPrefix(prefix) { return false }
            if let minPrice, plate.price < minPrice { return false }
            if let maxPrice, plate.price > maxPrice { return false }
            if let status = filter.status, plate.status != status { return false }
            return true
        }
        switch filter.sort {
        case .newest: return list.sorted { $0.listedAt > $1.listedAt }
        case .priceLow: return list.sorted { $0.price < $1.price }
        case .priceHigh: return list.sorted { $0.price > $1.price }
        case .number: return list.sorted { $0.number.localizedStandardCompare($1.number) == .orderedAscending }
        }
    }

    var body: some View {
        let plates = results

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                searchField
                    .padding(.horizontal, 20)

                filterBar

                if plates.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .padding(.top, 40)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(plates) { plate in
                            Button { selectedPlate = plate } label: {
                                PlateCard(plate: plate)
                            }
                            .buttonStyle(PressableStyle())
                            .contextMenu { contextMenu(for: plate) }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
            .animation(.snappy, value: plates.map(\.id))
        }
        .scrollDismissesKeyboard(.immediately)
        .screenBackground()
        .navigationTitle("Buy Plate")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.role == .admin {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isAddingPlate = true } label: { Image(systemName: "plus") }
                        .buttonStyle(.circle(size: 34))
                        .accessibilityLabel(Text("Add Plate"))
                }
            }
        }
        .plateInquiryAlert($selectedPlate)
        .sheet(isPresented: $isShowingFilter) {
            MarketFilterSheet(filter: $filter)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $isAddingPlate) { PlateEditorView(plate: nil) }
        .sheet(item: $editingPlate) { PlateEditorView(plate: $0) }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(text: $query, prompt: Text("Search plate number, e.g. 8888")) { Text("Search") }
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(digitOptions.indices, id: \.self) { index in
                        let option = digitOptions[index]
                        ChipButton(title: option.1, isSelected: digits == option.0) {
                            withAnimation(.snappy) { digits = option.0 }
                        }
                    }
                }
                .padding(.leading, 20)
                .padding(.trailing, 4)
            }

            Menu {
                Picker("Sort", selection: $filter.sort) {
                    ForEach(PlateSort.allCases) { Text($0.title).tag($0) }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 38, height: 38)
                    .background(Color(.tertiarySystemFill), in: Circle())
            }
            .accessibilityLabel(Text("Sort"))

            Button { isShowingFilter = true } label: {
                Image(systemName: "line.3.horizontal.decrease")
            }
            .buttonStyle(.circle(size: 38, prominent: filter.isActive))
            .accessibilityLabel(Text("Filters"))
            .padding(.trailing, 20)
        }
    }

    @ViewBuilder
    private func contextMenu(for plate: Plate) -> some View {
        switch store.role {
        case .admin:
            Button { editingPlate = plate } label: { Label("Edit", systemImage: "pencil") }
            Menu {
                ForEach(PlateStatus.allCases) { status in
                    Button { store.setStatus(status, for: plate.id) } label: { Text(status.title) }
                }
            } label: { Label("Status", systemImage: "flag") }
            Button(role: .destructive) { store.deletePlate(plate.id) } label: { Label("Delete", systemImage: "trash") }
        case .agent:
            ShareLink(item: ReferralText.plate(plate, code: store.currentUser?.agentCode)) {
                Label("Share to Client", systemImage: "square.and.arrow.up")
            }
        case .customer:
            EmptyView()
        }
    }
}

struct MarketFilterSheet: View {
    @Binding var filter: MarketFilter
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Prefix") {
                    TextField("Letter prefix (W, VAA…)", text: $filter.prefix)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                .premiumRows()

                Section("Price (RM)") {
                    TextField("Minimum", text: $filter.minPrice).keyboardType(.numberPad)
                    TextField("Maximum", text: $filter.maxPrice).keyboardType(.numberPad)
                }
                .premiumRows()

                Section("Status") {
                    Picker("Status", selection: $filter.status) {
                        Text("All").tag(PlateStatus?.none)
                        ForEach(PlateStatus.allCases) { Text($0.title).tag(PlateStatus?.some($0)) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            .premiumList()
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { filter = MarketFilter(sort: filter.sort) }
                        .disabled(!filter.isActive)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .buttonStyle(.capsule(fullWidth: false, compact: true))
                }
            }
        }
    }
}

// MARK: - Plate inquiry alert

extension View {
    /// Tapping a plate: alert with Cancel and Contact Customer Service (WhatsApp, "我想了解"车牌"").
    func plateInquiryAlert(_ plate: Binding<Plate?>) -> some View {
        modifier(PlateInquiryAlert(selected: plate))
    }
}

private struct PlateInquiryAlert: ViewModifier {
    @Binding var selected: Plate?
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content.alert(Text(verbatim: selected?.number.uppercased() ?? ""),
                      isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } }),
                      presenting: selected) { plate in
            Button("Cancel", role: .cancel) {}
            Button("Contact Customer Service") {
                if let url = AppConfig.whatsappURL(message: WhatsAppText.inquire(plate: plate.number.uppercased())) {
                    openURL(url)
                }
            }
        } message: { plate in
            Text(verbatim: plate.price.ringgit)
        }
    }
}
