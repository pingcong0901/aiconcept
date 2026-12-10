import SwiftUI

/// Admin: add or edit a listing.
struct PlateEditorView: View {
    let plate: Plate?

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var number = ""
    @State private var price = ""
    @State private var status: PlateStatus = .available
    @State private var isFeatured = false
    @State private var note = ""

    private var isValid: Bool {
        !number.trimmingCharacters(in: .whitespaces).isEmpty && (Int(price) ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PlateView(number: number.isEmpty ? "ABC 1" : number, size: .large)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .opacity(number.isEmpty ? 0.3 : 1)
                        .listRowBackground(Color.clear)
                }

                Section("Plate") {
                    TextField("Plate Number", text: $number, prompt: Text(verbatim: "WXY 8888"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Price (RM)", text: $price)
                        .keyboardType(.numberPad)
                }
                .premiumRows()

                Section("Listing") {
                    Picker("Status", selection: $status) {
                        ForEach(PlateStatus.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle("Featured on Home", isOn: $isFeatured)
                    TextField("Notes", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
                .premiumRows()
            }
            .premiumList()
            .navigationTitle(plate == nil ? Text("Add Plate") : Text("Edit Plate"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save", action: save)
                        .buttonStyle(.capsule(fullWidth: false, compact: true))
                        .disabled(!isValid)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let plate else { return }
        number = plate.number
        price = String(plate.price)
        status = plate.status
        isFeatured = plate.isFeatured
        note = plate.note
    }

    private func save() {
        let saved = Plate(id: plate?.id ?? UUID(),
                          number: number.trimmingCharacters(in: .whitespaces).uppercased(),
                          price: Int(price) ?? 0,
                          status: status,
                          isFeatured: isFeatured,
                          listedAt: plate?.listedAt ?? .now,
                          views: plate?.views ?? 0,
                          note: note)
        withAnimation { store.save(saved) }
        dismiss()
    }
}
