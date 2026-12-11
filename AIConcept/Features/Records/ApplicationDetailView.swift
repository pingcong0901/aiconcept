import SwiftUI

struct ApplicationDetailView: View {
    let applicationID: UUID

    @Environment(AppStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var createdAgent: AppUser?
    @State private var exportFiles: [URL] = []
    @State private var attachmentURLs: [UUID: URL] = [:]
    @State private var invoiceURL: URL?
    @Environment(\.locale) private var locale

    var body: some View {
        if let app = store.application(applicationID) {
            content(app)
        } else {
            ContentUnavailableView("Not Found", systemImage: "doc")
        }
    }

    private func content(_ app: PlateApplication) -> some View {
        let isAdmin = store.role == .admin

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 16) {
                    if app.kind.needsPlate, !app.plateNumber.isEmpty {
                        PlateView(number: app.plateNumber, size: .large)
                    } else {
                        AvatarView(name: app.name, size: 72)
                    }
                    VStack(spacing: 6) {
                        Text(app.kind.title).font(.title3.weight(.bold))
                        StatusPill(title: app.status.title, tint: app.status.tint)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 28, style: .continuous))

                if isAdmin || store.role == .agent {
                    HStack(spacing: 20) {
                        contactButton("message.fill", "WhatsApp", store.staffWhatsAppURL(to: app.phone, orderNumber: app.orderNumber.isEmpty ? nil : app.orderNumber))
                        contactButton("phone.fill", "Call", AppConfig.phoneURL(app.phone))
                        contactButton("envelope.fill", "Email", app.email.isEmpty ? nil : AppConfig.mailURL(app.email))
                        exportButton
                    }
                    .frame(maxWidth: .infinity)
                }

                VStack(spacing: 14) {
                    if !app.orderNumber.isEmpty {
                        InfoRow(title: "Order Number", value: app.orderNumber)
                        Divider()
                    }
                    InfoRow(title: "Name", value: app.name)
                    Divider()
                    InfoRow(title: "Phone", value: app.phone)
                    if !app.email.isEmpty {
                        Divider()
                        InfoRow(title: "Email", value: app.email)
                    }
                    if let amount = app.amount {
                        Divider()
                        InfoRow(title: app.kind.amountLabel, value: amount.ringgit)
                    }
                    if !app.state.isEmpty {
                        Divider()
                        InfoRow(title: "State", value: app.state)
                    }
                    if !app.social.isEmpty {
                        Divider()
                        InfoRow(title: "TikTok / Facebook", value: app.social)
                    }
                    if !app.referrerCode.isEmpty {
                        Divider()
                        InfoRow(title: "Referral Code", value: app.referrerCode)
                    }
                    Divider()
                    DateInfoRow(title: "Submitted", date: app.createdAt)
                    if app.kind == .keep || !app.attachments.isEmpty {
                        Divider()
                        attachmentsSection(app)
                    }
                }
                .card()

                if !app.remark.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Remarks").font(.headline)
                        Text(verbatim: app.remark).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .card()
                }

                if !isAdmin {
                    Text("Our team will contact you on WhatsApp. Your details are never shown on the app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if app.status == .completed, let invoiceURL {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: invoiceURL) {
                        Image(systemName: "doc.text")
                    }
                    .accessibilityLabel(Text("Export Receipt"))
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isAdmin {
                adminActions(app)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(.bar)
            }
        }
        .task(id: app.id) { await store.loadAttachments(app.id) }
        .task(id: app) {
            exportFiles = OrderExporter.files(for: app, locale: locale)
            attachmentURLs = OrderExporter.attachmentFiles(for: app)
            invoiceURL = app.status == .completed ? InvoiceRenderer.pdf(for: app) : nil
        }
        .alert("Agent Account Created", isPresented: Binding(get: { createdAgent != nil }, set: { if !$0 { createdAgent = nil } })) {
            Button("OK") {}
        } message: {
            if let agent = createdAgent {
                if store.isLive {
                    Text("Agent ID \(agent.agentCode ?? ""). \(agent.username) can now sign in with their own password.")
                } else {
                    Text("Agent ID \(agent.agentCode ?? ""). Username \(agent.username), password \(agent.password).")
                }
            }
        }
    }

    private func attachmentsSection(_ app: PlateApplication) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Photos & Documents").font(.subheadline.weight(.semibold))
            if app.attachments.isEmpty {
                Text("No photos or documents uploaded.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                    ForEach(app.attachments) { attachment in
                        // Tap a photo or file to export it.
                        if let url = attachmentURLs[attachment.id] {
                            ShareLink(item: url) {
                                AttachmentTile(slot: attachment.slot, attachment: attachment) {}
                                    .allowsHitTesting(false)
                            }
                            .buttonStyle(.plain)
                        } else {
                            AttachmentTile(slot: attachment.slot, attachment: attachment) {}
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Shares a PDF of the order (details + photos) and the original files.
    private var exportButton: some View {
        ShareLink(items: exportFiles) {
            VStack(spacing: 6) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 54, height: 54)
                    .background(Color(.secondarySystemBackground), in: Circle())
                Text("Export").font(.caption)
            }
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.primary)
        .disabled(exportFiles.isEmpty)
        .opacity(exportFiles.isEmpty ? 0.35 : 1)
    }

    private func contactButton(_ symbol: String, _ title: LocalizedStringKey, _ url: URL?) -> some View {
        Button {
            if let url { openURL(url) }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 54, height: 54)
                    .background(Color(.secondarySystemBackground), in: Circle())
                Text(title).font(.caption)
            }
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.primary)
        .disabled(url == nil)
        .opacity(url == nil ? 0.35 : 1)
    }

    @ViewBuilder
    private func adminActions(_ app: PlateApplication) -> some View {
        switch app.status {
        case .pending, .contacted:
            HStack(spacing: 12) {
                Button("Reject") { withAnimation { store.setStatus(.rejected, for: app.id) } }
                    .buttonStyle(.capsule(.destructive))
                if app.status == .pending {
                    Button("Contacted") { withAnimation { store.setStatus(.contacted, for: app.id) } }
                        .buttonStyle(.capsuleSecondary)
                }
                Button("Approve") { withAnimation { store.setStatus(.approved, for: app.id) } }
                    .buttonStyle(.capsule(.success))
            }
        case .approved:
            switch app.kind {
            case .sell, .consign:
                Button("Publish to Market") { withAnimation { store.publishToMarket(app.id) } }
                    .buttonStyle(.capsulePrimary)
            case .agent:
                Button("Create Agent Account") { Task { createdAgent = await store.createAgent(from: app.id) } }
                    .buttonStyle(.capsulePrimary)
            case .keep, .buy:
                Button("Mark Completed") { withAnimation { store.setStatus(.completed, for: app.id) } }
                    .buttonStyle(.capsulePrimary)
            }
        case .rejected, .completed:
            Button("Reopen") { withAnimation { store.setStatus(.pending, for: app.id) } }
                .buttonStyle(.capsuleSecondary)
        }
    }
}
