import SwiftUI

struct MarketFilter: Equatable {
    var prefix = ""
    var minPrice = ""
    var maxPrice = ""
    var status: PlateStatus?
    var sort: PlateSort = .newest

    var isActive: Bool { !prefix.isEmpty || !minPrice.isEmpty || !maxPrice.isEmpty || status != nil }
}

struct MarketView: View {
    @Environment(AppStore.self) private var store

    @State private var query = ""
    @State private var digits: Int?
    @State private var filter = MarketFilter()
    @State private var isShowingFilter = false
    @State private var isAddingPlate = false
    @State private var editingPlate: Plate?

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
            VStack(alignment: .leading, spacing: 18) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(digitOptions.indices, id: \.self) { index in
                            let option = digitOptions[index]
                            ChipButton(title: option.1, isSelected: digits == option.0) {
                                withAnimation(.snappy) { digits = option.0 }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .scrollClipDisabled()

                HStack {
                    Text("\(plates.count) plates")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        Picker("Sort", selection: $filter.sort) {
                            ForEach(PlateSort.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(filter.sort.title)
                            Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                    }
                }
                .padding(.horizontal, 20)

                if plates.isEmpty {
                    ContentUnavailableView.search(text: query)
                        .padding(.top, 40)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(plates) { plate in
                            NavigationLink {
                                PlateDetailView(plateID: plate.id)
                            } label: {
                                PlateCard(plate: plate)
                            }
                            .buttonStyle(PressableStyle())
                            .contextMenu { contextMenu(for: plate) }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
            .padding(.bottom, 24)
            .animation(.snappy, value: plates.map(\.id))
        }
        .screenBackground()
        .navigationTitle("Market")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Text("Search plate number, e.g. 8888"))
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { isShowingFilter = true } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                }
                .buttonStyle(.circle(size: 34, prominent: filter.isActive))
                .accessibilityLabel(Text("Filters"))

                if store.role == .admin {
                    Button { isAddingPlate = true } label: { Image(systemName: "plus") }
                        .buttonStyle(.circle(size: 34))
                        .accessibilityLabel(Text("Add Plate"))
                }
            }
        }
        .sheet(isPresented: $isShowingFilter) {
            MarketFilterSheet(filter: $filter)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $isAddingPlate) { PlateEditorView(plate: nil) }
        .sheet(item: $editingPlate) { PlateEditorView(plate: $0) }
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
            if plate.status != .sold {
                Button { store.present(.buy, plateNumber: plate.number) } label: {
                    Label("I Want This Plate", systemImage: "cart")
                }
            }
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
