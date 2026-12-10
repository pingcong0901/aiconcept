import SwiftUI

/// 出售 / 寄卖 / 保管车牌: plate + expected price (+ photos), then WhatsApp customer service.
struct PlateRequestView: View {
    let kind: ApplicationKind

    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    @State private var plate = ""
    @State private var price = ""
    @State private var attachments: [DocumentSlot: Attachment] = [:]
    @State private var pickingSlot: DocumentSlot?
    @FocusState private var focus: Field?

    private enum Field { case plate, price }

    private var slots: [DocumentSlot] { kind.documentSlots }
    private var trimmedPlate: String { plate.trimmingCharacters(in: .whitespaces).uppercased() }
    private var isValid: Bool { !trimmedPlate.isEmpty && (Int(price) ?? 0) > 0 }

    private var title: LocalizedStringKey {
        switch kind {
        case .consign: "Consign Plate"
        case .keep: "Keep Plate"
        default: "Sell Plate"
        }
    }

    private var plateLabel: LocalizedStringKey {
        switch kind {
        case .consign: "Plate to Consign"
        case .keep: "Plate to Keep"
        default: "Plate to Sell"
        }
    }

    private var priceLabel: LocalizedStringKey {
        switch kind {
        case .consign: "Expected Asking Price (RM)"
        case .keep: "Expected Price (RM)"
        default: "Expected Selling Price (RM)"
        }
    }

    private var buttonTitle: LocalizedStringKey {
        switch kind {
        case .consign: "Consign & Contact Customer Service"
        case .keep: "Keep & Contact Customer Service"
        default: "Sell & Contact Customer Service"
        }
    }

    private var note: LocalizedStringKey {
        switch kind {
        case .sell: "Our customer service will confirm the price and the RM30 listing fee with you on WhatsApp."
        default: kind.explainer
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                field(plateLabel) {
                    TextField(text: $plate, prompt: Text(verbatim: "WXY 8888")) { Text(plateLabel) }
                        .font(.title3.weight(.semibold))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focus, equals: .plate)
                        .onSubmit { focus = .price }
                }

                field(priceLabel) {
                    HStack(spacing: 8) {
                        Text(verbatim: "RM")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField(text: $price, prompt: Text(verbatim: "0")) { Text(priceLabel) }
                            .font(.title3.weight(.semibold))
                            .keyboardType(.numberPad)
                            .focused($focus, equals: .price)
                    }
                }

                if !slots.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Photos & Documents").font(.headline)
                            Spacer()
                            Text(verbatim: "\(attachments.count)/\(slots.count)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                            ForEach(slots) { slot in
                                AttachmentTile(slot: slot, attachment: attachments[slot]) {
                                    focus = nil
                                    pickingSlot = slot
                                }
                            }
                        }
                        Text("Tap a box to take a photo, choose from the album or pick a file.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .bottomBar {
            Button(action: submit) {
                Label(buttonTitle, systemImage: "message.fill")
            }
            .buttonStyle(.capsulePrimary)
            .disabled(!isValid)
        }
        .onChange(of: price) { _, value in
            // Numbers only.
            let digits = String(value.filter { $0.isASCII && $0.isNumber }.prefix(9))
            if digits != value { price = digits }
        }
        .attachmentPickers(slot: $pickingSlot, attachments: $attachments)
    }

    private func field<Content: View>(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 18)
                .padding(.vertical, 15)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func submit() {
        guard let amount = Int(price), amount > 0 else { return }
        let user = store.currentUser
        store.submit(PlateApplication(
            id: UUID(), kind: kind, status: .pending, plateNumber: trimmedPlate,
            name: user?.name ?? "", phone: user?.phone ?? "", email: user?.email ?? "",
            amount: amount, remark: "", state: "", social: "", referrerCode: "",
            attachments: slots.compactMap { attachments[$0] },
            userID: nil, createdAt: .now))
        if let url = AppConfig.whatsappURL(message: WhatsAppText.request(kind, plate: trimmedPlate, price: amount)) {
            openURL(url)
        }
        dismiss()
    }
}
