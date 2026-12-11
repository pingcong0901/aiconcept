import SwiftUI

/// Malaysian-style tax invoice for a completed order. English only.
enum InvoiceRenderer {
    private static let pageSize = CGSize(width: 595, height: 842)

    @MainActor
    static func pdf(for app: PlateApplication) -> URL? {
        guard let number = app.invoiceNumber else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Invoice-\(number).pdf")
        let renderer = ImageRenderer(content: InvoiceDocument(app: app)
            .frame(width: pageSize.width, height: pageSize.height, alignment: .topLeading)
            .background(Color.white)
            .environment(\.locale, Locale(identifier: "en_MY"))
            .environment(\.colorScheme, .light))
        renderer.proposedSize = ProposedViewSize(pageSize)
        var ok = false
        renderer.render { _, draw in
            var box = CGRect(origin: .zero, size: pageSize)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            ok = true
        }
        return ok ? url : nil
    }
}

struct InvoiceDocument: View {
    let app: PlateApplication

    private typealias Company = AppConfig.Company

    private var unitPrice: Double { Double(app.amount ?? 0) }
    private var tax: Double { (unitPrice * Company.sstRate * 100).rounded() / 100 }

    private var itemDescription: String {
        let plate = app.plateNumber.isEmpty ? "" : " – \(app.plateNumber)"
        let service = switch app.kind {
        case .sell: "Car plate sale"
        case .consign: "Car plate consignment"
        case .keep: "Car plate keeping service"
        case .buy: app.auctionID == nil ? "Car plate purchase" : "Car plate purchase (auction)"
        case .agent: "Agent registration"
        }
        return service + plate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // Seller
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: Company.name).font(.system(size: 18, weight: .heavy))
                    line("Registration No. (BRN)", Company.registrationNumber)
                    line("TIN", Company.tin)
                    line("SST Registration No.", Company.sstNumber ?? "N/A")
                    line("Address", Company.address)
                    line("Phone", Company.phone)
                    line("Email", Company.email)
                }
                Spacer(minLength: 16)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(verbatim: "INVOICE").font(.system(size: 26, weight: .heavy)).tracking(2)
                    line("Invoice No.", app.invoiceNumber ?? "—")
                    line("Date", Self.date(app.completedAt ?? .now))
                    line("Order No.", app.orderNumber)
                }
            }

            Rectangle().fill(Color.black).frame(height: 1)

            // Customer
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "BILL TO / CUSTOMER").font(.system(size: 11, weight: .bold)).foregroundStyle(.gray)
                    .padding(.bottom, 2)
                line("Customer Name", app.name)
                line("Company Name", "N/A")
                line("Registration No.", "N/A")
                line("TIN", "N/A")
                line("Address", app.state.isEmpty ? "N/A" : app.state)
                line("Phone / Email", [app.phone, app.email].filter { !$0.isEmpty }.joined(separator: " / "))
            }

            // Items
            VStack(spacing: 0) {
                HStack {
                    Text(verbatim: "Description").frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "Qty").frame(width: 40, alignment: .trailing)
                    Text(verbatim: "Unit Price").frame(width: 100, alignment: .trailing)
                    Text(verbatim: "Amount").frame(width: 100, alignment: .trailing)
                }
                .font(.system(size: 11, weight: .bold))
                .padding(.vertical, 8)
                .padding(.horizontal, 8)
                .background(Color(white: 0.93))

                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: itemDescription)
                        Text(verbatim: "Order No. \(app.orderNumber)").font(.system(size: 10)).foregroundStyle(.gray)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: "1").frame(width: 40, alignment: .trailing)
                    Text(verbatim: Self.money(unitPrice)).frame(width: 100, alignment: .trailing)
                    Text(verbatim: Self.money(unitPrice)).frame(width: 100, alignment: .trailing)
                }
                .font(.system(size: 12))
                .padding(.vertical, 10)
                .padding(.horizontal, 8)

                Rectangle().fill(Color(white: 0.8)).frame(height: 0.5)
            }

            // Totals
            VStack(alignment: .trailing, spacing: 6) {
                total("Subtotal", unitPrice)
                total(Company.sstNumber == nil ? "Tax / SST (Not applicable)" : "Tax / SST (\(Int(Company.sstRate * 100))%)", tax)
                Rectangle().fill(Color.black).frame(width: 240, height: 1)
                total("Grand Total", unitPrice + tax, bold: true)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)

            Spacer(minLength: 0)

            Text(verbatim: "All amounts are in Malaysian Ringgit (MYR). This is a computer-generated invoice; no signature is required.")
                .font(.system(size: 9))
                .foregroundStyle(.gray)
        }
        .padding(44)
        .foregroundStyle(.black)
    }

    private func line(_ label: String, _ value: String) -> some View {
        Text(verbatim: "\(label): \(value)").font(.system(size: 10.5))
    }

    private func total(_ label: String, _ value: Double, bold: Bool = false) -> some View {
        HStack {
            Text(verbatim: label)
            Spacer()
            Text(verbatim: Self.money(value))
        }
        .font(.system(size: bold ? 14 : 12, weight: bold ? .bold : .regular))
        .frame(width: 240)
    }

    static func money(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_MY")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return "RM " + (formatter.string(from: NSNumber(value: value)) ?? "0.00")
    }

    static func date(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter.string(from: date)
    }
}
