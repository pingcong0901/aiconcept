import SwiftUI

struct PlateDetailView: View {
    let plateID: UUID

    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var isConfirmingDelete = false

    var body: some View {
        if let plate = store.plate(plateID) {
            content(plate)
        } else {
            ContentUnavailableView("Plate Not Found", systemImage: "rectangle.slash")
        }
    }

    private func content(_ plate: Plate) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PlateView(number: plate.number, size: .hero)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Asking Price").font(.subheadline).foregroundStyle(.secondary)
                        Spacer()
                        StatusPill(title: plate.status.title, tint: plate.status.tint)
                    }
                    Text(verbatim: plate.price.ringgit)
                        .font(.system(size: 38, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }

                VStack(spacing: 14) {
                    InfoRow(title: "Plate Number", value: plate.number.uppercased())
                    Divider()
                    InfoRow(title: "Digits", value: "\(plate.digits)")
                    Divider()
                    InfoRow(title: "Prefix", value: plate.prefix.isEmpty ? "—" : plate.prefix)
                    Divider()
                    InfoRow(title: "Listed", value: plate.listedAt.formatted(date: .abbreviated, time: .omitted))
                    Divider()
                    InfoRow(title: "Views", value: plate.views.formatted())
                }
                .card()

                if !plate.note.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Notes").font(.headline)
                        Text(verbatim: plate.note).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .card()
                }

                if store.role == .customer {
                    HowItWorks()
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: ReferralText.plate(plate, code: store.currentUser?.agentCode)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(.circle(size: 34))
                if store.role == .admin {
                    Menu {
                        Button { isEditing = true } label: { Label("Edit", systemImage: "pencil") }
                        Button(role: .destructive) { isConfirmingDelete = true } label: { Label("Delete", systemImage: "trash") }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(width: 34, height: 34)
                            .background(Color(.tertiarySystemFill), in: Circle())
                    }
                }
            }
        }
        .bottomBar { actions(plate) }
        .sheet(isPresented: $isEditing) { PlateEditorView(plate: plate) }
        .confirmationDialog("Delete this plate?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                store.deletePlate(plate.id)
                dismiss()
            }
        }
    }

    @ViewBuilder
    private func actions(_ plate: Plate) -> some View {
        switch store.role {
        case .customer:
            HStack(spacing: 12) {
                Button {
                    if let url = AppConfig.whatsappURL(message: "Hi, I'm interested in plate \(plate.number.uppercased()) (\(plate.price.ringgit)).") {
                        openURL(url)
                    }
                } label: { Image(systemName: "message.fill") }
                .buttonStyle(.circle(size: 52))
                .accessibilityLabel(Text("WhatsApp"))

                Button(plate.status == .sold ? LocalizedStringKey("Sold") : LocalizedStringKey("I Want This Plate")) {
                    store.present(.buy, plateNumber: plate.number)
                }
                .buttonStyle(.capsulePrimary)
                .disabled(plate.status == .sold)
            }
        case .agent:
            HStack(spacing: 12) {
                Button { store.present(.buy, plateNumber: plate.number) } label: { Image(systemName: "cart.fill") }
                    .buttonStyle(.circle(size: 52))
                    .accessibilityLabel(Text("Buyer Request"))
                ShareLink(item: ReferralText.plate(plate, code: store.currentUser?.agentCode)) {
                    Label("Share to Client", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.capsulePrimary)
            }
        case .admin:
            HStack(spacing: 12) {
                Menu {
                    ForEach(PlateStatus.allCases) { status in
                        Button { withAnimation { store.setStatus(status, for: plate.id) } } label: { Text(status.title) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(plate.status.title)
                        Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.bold))
                    }
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 22)
                    .padding(.vertical, 15)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(.primary)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                }
                Button("Edit") { isEditing = true }
                    .buttonStyle(.capsulePrimary)
            }
        }
    }
}

private struct HowItWorks: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("How It Works").font(.headline)
            step(1, "Send an enquiry", "Tap \"I Want This Plate\" or message us on WhatsApp.")
            step(2, "Confirm & pay deposit", "Our team verifies ownership and confirms the price with you.")
            step(3, "JPJ transfer", "We handle the paperwork. The plate is yours.")
        }
        .card()
    }

    private func step(_ number: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(verbatim: "\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color(.systemBackground))
                .frame(width: 28, height: 28)
                .background(Color.primary, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
