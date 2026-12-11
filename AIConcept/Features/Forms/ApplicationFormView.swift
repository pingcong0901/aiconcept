import SwiftUI
import PhotosUI

/// Sell / Keep / Buy / Become-an-agent form, mirroring the website's flows.
struct ApplicationFormView: View {
    let request: FormRequest

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var kind: ApplicationKind = .sell
    @State private var plateNumber = ""
    @State private var name = ""
    @State private var phone = ""
    @State private var email = ""
    @State private var amount = ""
    @State private var state = ""
    @State private var social = ""
    @State private var referrer = ""
    @State private var remark = ""
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var photos: [Data] = []
    @State private var consent = false
    @State private var isSubmitted = false
    @State private var didLoad = false

    private static let maxPhotos = 6
    private static let maxPhotoBytes = 5 * 1_024 * 1_024

    private var isValid: Bool {
        let trimmed = { (value: String) in value.trimmingCharacters(in: .whitespaces) }
        guard consent, !trimmed(name).isEmpty, !trimmed(phone).isEmpty else { return false }
        switch kind {
        case .sell, .consign, .keep: return !trimmed(plateNumber).isEmpty && (Int(amount) ?? 0) > 0
        case .buy: return !trimmed(plateNumber).isEmpty
        case .agent: return true
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isSubmitted {
                    SubmittedView { dismiss() }
                } else {
                    form
                }
            }
            .navigationTitle(isSubmitted ? Text(verbatim: "") : Text(kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.circle(size: 32))
                        .accessibilityLabel(Text("Close"))
                }
            }
        }
        .onAppear(perform: prefill)
    }

    private var form: some View {
        Form {
            if kind == .sell || kind == .keep {
                Section {
                    Picker("Type", selection: $kind.animation(.snappy)) {
                        Text("Sell My Plate").tag(ApplicationKind.sell)
                        Text("Keep Plate").tag(ApplicationKind.keep)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section {
                Text(kind.explainer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }

            if kind.needsPlate {
                Section(kind == .buy ? LocalizedStringKey("Plate You Are Looking For") : LocalizedStringKey("Plate Number")) {
                    TextField("Plate Number", text: $plateNumber, prompt: Text(verbatim: "WXY 8888"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.body.weight(.semibold))
                }
                .premiumRows()
            }

            Section("Contact") {
                TextField("Full Name", text: $name)
                    .textContentType(.name)
                TextField("Phone (WhatsApp)", text: $phone, prompt: Text(verbatim: "012-345 6789"))
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                TextField("Email (Optional)", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .premiumRows()

            if kind != .agent {
                Section {
                    TextField(kind.amountLabel, text: $amount)
                        .keyboardType(.numberPad)
                } footer: {
                    if kind != .buy {
                        Text("For reference only. Our team will confirm the final amount.")
                    }
                }
                .premiumRows()
            }

            if kind == .agent {
                Section {
                    TextField("State", text: $state, prompt: Text(verbatim: "Selangor"))
                    TextField("TikTok / Facebook", text: $social)
                        .textInputAutocapitalization(.never)
                    TextField("Referral Code (Optional)", text: $referrer, prompt: Text(verbatim: "AC001"))
                        .textInputAutocapitalization(.characters)
                } footer: {
                    Text("If an agent referred you, enter their agent ID.")
                }
                .premiumRows()
            }

            if kind.acceptsPhotos {
                Section {
                    PhotosPicker(selection: $photoItems, maxSelectionCount: Self.maxPhotos, matching: .images) {
                        Label(photos.isEmpty ? LocalizedStringKey("Add Photos") : LocalizedStringKey("Change Photos"),
                              systemImage: "photo.on.rectangle.angled")
                    }
                    if !photos.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(photos.indices, id: \.self) { index in
                                    if let image = UIImage(data: photos[index]) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 72, height: 72)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    Text("Photos (Plate / Vehicle Registration Card)")
                } footer: {
                    Text("Up to 6 images, 5MB each. Only our admins can see these images.")
                }
                .premiumRows()
            }

            Section(kind == .agent ? LocalizedStringKey("Tell Us About Yourself") : LocalizedStringKey("Remarks")) {
                TextField("Optional", text: $remark, axis: .vertical)
                    .lineLimit(3...6)
            }
            .premiumRows()

            Section {
                ConsentCheckbox(group: .form(kind), isOn: $consent)
            } footer: {
                Text("We collect your name, contact details and this form only to process your application and contact you about it. Your details are never shown publicly.")
            }
            .premiumRows()
        }
        .premiumList()
        .bottomBar {
            Button(kind == .agent ? LocalizedStringKey("Submit Application") : LocalizedStringKey("Submit")) { submit() }
                .buttonStyle(.capsulePrimary)
                .disabled(!isValid)
        }
        .onChange(of: photoItems) { _, items in
            Task { await loadPhotos(items) }
        }
    }

    private func prefill() {
        guard !didLoad else { return }
        didLoad = true
        kind = request.kind
        plateNumber = request.plateNumber
        // Agents usually submit on behalf of a client, so leave the contact blank for them.
        if let user = store.currentUser, user.role == .customer {
            name = user.name
            phone = user.phone
            email = user.email
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        var loaded: [Data] = []
        for item in items.prefix(Self.maxPhotos) {
            if let data = try? await item.loadTransferable(type: Data.self), data.count <= Self.maxPhotoBytes {
                loaded.append(data)
            }
        }
        await MainActor.run { photos = loaded }
    }

    private func submit() {
        store.recordConsent([.form(kind)])
        let application = PlateApplication(
            id: UUID(),
            kind: kind,
            status: .pending,
            plateNumber: plateNumber.trimmingCharacters(in: .whitespaces).uppercased(),
            name: name.trimmingCharacters(in: .whitespaces),
            phone: phone.trimmingCharacters(in: .whitespaces),
            email: email.trimmingCharacters(in: .whitespaces),
            amount: Int(amount),
            remark: remark,
            state: state,
            social: social,
            referrerCode: referrer.trimmingCharacters(in: .whitespaces).uppercased(),
            attachments: kind.acceptsPhotos ? photos.map { Attachment(slot: .photo, data: $0) } : [],
            userID: nil,
            createdAt: .now)
        Task {
            do {
                try await store.submit(application)
                withAnimation(.snappy) { isSubmitted = true }
            } catch {
                store.backendError = (error as? SupabaseError)?.message ?? error.localizedDescription
            }
        }
    }
}

private struct SubmittedView: View {
    var onDone: () -> Void
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 104, height: 104)
                .background(Color.green, in: Circle())
                .scaleEffect(appeared ? 1 : 0.4)
                .opacity(appeared ? 1 : 0)
            VStack(spacing: 8) {
                Text("Application Submitted").font(.title2.weight(.bold))
                Text("Our team will contact you on WhatsApp shortly.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Button("Done", action: onDone)
                .buttonStyle(.capsule(.accent))
        }
        .padding(24)
        .screenBackground()
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { appeared = true }
        }
    }
}
