import SwiftUI

/// Admin: create a new auction.
struct AuctionEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var plateNumber = ""
    @State private var startingPrice = ""
    @State private var increment = "1000"
    @State private var startsAt = Date.now
    @State private var hours = 24

    private let durations: [(Int, LocalizedStringKey)] = [
        (1, "1 Hour"), (6, "6 Hours"), (24, "1 Day"), (72, "3 Days"), (168, "7 Days"),
    ]

    private var isValid: Bool {
        !plateNumber.trimmingCharacters(in: .whitespaces).isEmpty
            && (Int(startingPrice) ?? 0) > 0 && (Int(increment) ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PlateView(number: plateNumber.isEmpty ? "ABC 1" : plateNumber, size: .large)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .opacity(plateNumber.isEmpty ? 0.3 : 1)
                        .listRowBackground(Color.clear)
                }

                Section("Plate") {
                    TextField("Plate Number", text: $plateNumber, prompt: Text(verbatim: "WXY 8888"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    let available = store.plates.filter { $0.status == .available }
                    Menu {
                        ForEach(available) { plate in
                            Button {
                                plateNumber = plate.number
                                startingPrice = String(plate.price)
                            } label: {
                                Text(verbatim: "\(plate.number) · \(plate.price.ringgit)")
                            }
                        }
                    } label: {
                        Label("Pick from Listings", systemImage: "rectangle.stack")
                    }
                }
                .premiumRows()

                Section("Pricing (RM)") {
                    LabeledContent("Starting Bid") {
                        TextField("Starting Bid", text: $startingPrice)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Bid Increment") {
                        TextField("Bid Increment", text: $increment)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .premiumRows()

                Section("Schedule") {
                    DatePicker("Starts", selection: $startsAt, in: Date.now.addingTimeInterval(-60)...)
                    Picker("Duration", selection: $hours) {
                        ForEach(durations.indices, id: \.self) { index in
                            Text(durations[index].1).tag(durations[index].0)
                        }
                    }
                }
                .premiumRows()
            }
            .premiumList()
            .navigationTitle("New Auction")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Create", action: save)
                        .buttonStyle(.capsule(fullWidth: false, compact: true))
                        .disabled(!isValid)
                }
            }
        }
    }

    private func save() {
        let auction = Auction(id: UUID(),
                              plateNumber: plateNumber.trimmingCharacters(in: .whitespaces).uppercased(),
                              startingPrice: Int(startingPrice) ?? 0,
                              increment: Int(increment) ?? 1_000,
                              startsAt: startsAt,
                              endsAt: startsAt.addingTimeInterval(TimeInterval(hours) * 3_600),
                              bids: [])
        withAnimation { store.save(auction) }
        dismiss()
    }
}
