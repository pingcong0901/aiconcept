import SwiftUI

/// Admin export of an order: a PDF (details page + one page per photo) plus the original PDF files.
enum OrderExporter {
    private static let pageSize = CGSize(width: 595, height: 842)

    @MainActor
    static func files(for app: PlateApplication, locale: Locale) -> [URL] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export-\(app.id.uuidString)", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let baseName = app.orderNumber.isEmpty ? "Order" : app.orderNumber

        var urls: [URL] = []
        let summary = folder.appendingPathComponent("\(baseName).pdf")
        if renderSummary(app, locale: locale, to: summary) { urls.append(summary) }
        for (index, attachment) in app.attachments.enumerated() where attachment.isPDF {
            let url = folder.appendingPathComponent("\(baseName)-\(index + 1)-\(attachment.fileName)")
            if (try? attachment.data.write(to: url)) != nil { urls.append(url) }
        }
        return urls
    }

    /// Each uploaded photo / file written out on its own, so tapping it can share just that one.
    static func attachmentFiles(for app: PlateApplication) -> [UUID: URL] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Files-\(app.id.uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let baseName = app.orderNumber.isEmpty ? "Order" : app.orderNumber
        var urls: [UUID: URL] = [:]
        for (index, attachment) in app.attachments.enumerated() {
            let ext = attachment.isPDF ? "pdf" : "jpg"
            let url = folder.appendingPathComponent("\(baseName)-\(index + 1)-\(attachment.slot.rawValue).\(ext)")
            if (try? attachment.data.write(to: url)) != nil { urls[attachment.id] = url }
        }
        return urls
    }

    @MainActor
    private static func renderSummary(_ app: PlateApplication, locale: Locale, to url: URL) -> Bool {
        var box = CGRect(origin: .zero, size: pageSize)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return false }

        func page<Content: View>(_ content: Content) {
            let renderer = ImageRenderer(content: content
                .frame(width: pageSize.width, height: pageSize.height, alignment: .topLeading)
                .background(Color.white)
                .environment(\.locale, locale)
                .environment(\.colorScheme, .light))
            renderer.proposedSize = ProposedViewSize(pageSize)
            renderer.render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }

        page(OrderSummaryPage(app: app))
        for attachment in app.attachments where !attachment.isPDF {
            guard let image = UIImage(data: attachment.data) else { continue }
            page(OrderPhotoPage(app: app, slot: attachment.slot, image: image))
        }
        context.closePDF()
        return true
    }
}

private struct OrderSummaryPage: View {
    let app: PlateApplication

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: AppConfig.brandName).font(.system(size: 26, weight: .heavy))
                Spacer()
                Text(app.kind.title).font(.system(size: 18, weight: .semibold)).foregroundStyle(.secondary)
            }
            if !app.plateNumber.isEmpty {
                PlateView(number: app.plateNumber, size: .large)
            }
            VStack(spacing: 0) {
                if !app.orderNumber.isEmpty { row("Order Number", app.orderNumber) }
                row("Status") { Text(app.status.title) }
                row("Name", app.name)
                row("Phone", app.phone)
                if !app.email.isEmpty { row("Email", app.email) }
                if let amount = app.amount { row(app.kind.amountLabel, amount.ringgit) }
                if !app.state.isEmpty { row("State", app.state) }
                if !app.social.isEmpty { row("TikTok / Facebook", app.social) }
                if !app.referrerCode.isEmpty { row("Referral Code", app.referrerCode) }
                row("Submitted") { Text(app.createdAt, format: .dateTime.year().month().day().hour().minute()) }
                if !app.remark.isEmpty { row("Remarks", app.remark) }
                row("Photos & Documents", "\(app.attachments.count)")
            }
        }
        .padding(48)
        .foregroundStyle(.black)
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        row(title) { Text(verbatim: value) }
    }

    private func row<Value: View>(_ title: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).foregroundStyle(.secondary)
                Spacer(minLength: 16)
                value().fontWeight(.medium).multilineTextAlignment(.trailing)
            }
            .font(.system(size: 14))
            .padding(.vertical, 11)
            Divider()
        }
    }
}

private struct OrderPhotoPage: View {
    let app: PlateApplication
    let slot: DocumentSlot
    let image: UIImage

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(slot.title).font(.system(size: 20, weight: .bold))
                Spacer()
                Text(verbatim: app.orderNumber).font(.system(size: 13).monospaced()).foregroundStyle(.secondary)
            }
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(48)
        .foregroundStyle(.black)
    }
}
