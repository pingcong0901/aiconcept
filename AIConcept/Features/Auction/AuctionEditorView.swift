import SwiftUI

/// Admin: create a new auction.
struct AuctionEditorView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var plateNumber = ""
    @State private var startingPrice = ""
    @State private var increment = "1000"
    @State private var deposit = "2000"
    @State private var consent: ConsentRequest?
    @State private var startsAt = Date.now
    @State private var hours = 24

    private let durations: [(Int, LocalizedStringKey)] = [
        (1, "1 Hour"), (6, "6 Hours"), (24, "1 Day"), (72, "3 Days"), (168, "7 Days"),
    ]

    private var isValid: Bool {
        !plateNumber.trimmingCharacters(in: .whitespaces).isEmpty
            && (Int(startingPrice) ?? 0) > 0 && (Int(increment) ?? 0) > 0 && Int(deposit) != nil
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

                Section {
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
                    LabeledContent("Deposit") {
                        TextField("Deposit", text: $deposit)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                } header: {
                    Text("Pricing (RM)")
                } footer: {
                    Text("Bidders need this deposit available in their wallet. It is frozen until the auction ends; the winner's stays frozen until the order is completed.")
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
            .consentSheet($consent)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Create") { store.withConsent([.auction], request: &consent, action: save) }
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
                              bids: [],
                              deposit: Int(deposit) ?? 0)
        withAnimation { store.save(auction) }
        dismiss()
    }
}
