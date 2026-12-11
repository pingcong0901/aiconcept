import SwiftUI
import CoreImage.CIFilterBuiltins

/// Agent referral card with a native Core Image QR code.
struct ReferralView: View {
    let agent: AppUser

    var body: some View {
        ScrollView {
            ReferralCodeCard(code: agent.agentCode ?? "", label: "Agent ID", name: agent.name,
                             explainer: "Clients and new agents enter your ID when they sign up or submit a form. Their applications then show up in your Records.")
                .padding(20)
        }
        .screenBackground()
        .navigationTitle("My Referral Code")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Admin: two invite codes, one that signs people up as customers and one as agents.
struct InviteCodesView: View {
    let admin: AppUser

    private enum Audience: String, CaseIterable, Identifiable {
        case customer, agent
        var id: String { rawValue }
        var title: LocalizedStringKey { self == .customer ? "Customer Invite Code" : "Agent Invite Code" }
        var shortTitle: LocalizedStringKey { self == .customer ? "Customer" : "Agent" }
    }

    @State private var audience: Audience = .customer

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Picker("Invite Code", selection: $audience.animation(.snappy)) {
                    ForEach(Audience.allCases) { Text($0.shortTitle).tag($0) }
                }
                .pickerStyle(.segmented)

                switch audience {
                case .customer:
                    ReferralCodeCard(code: admin.customerInviteCode ?? "", label: "Customer Invite Code", name: admin.name,
                                     explainer: "People who sign up with this code become customers.")
                case .agent:
                    ReferralCodeCard(code: admin.agentInviteCode ?? "", label: "Agent Invite Code", name: admin.name,
                                     explainer: "People who sign up with this code become agents and get their own agent ID.")
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("My Referral Code")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// QR code, big code, copy and share.
struct ReferralCodeCard: View {
    let code: String
    let label: LocalizedStringKey
    let name: String
    let explainer: LocalizedStringKey
    @State private var copied = false

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 22) {
                if let qr = QRCode.image(for: ReferralText.message(code: code)) {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 210, height: 210)
                        .padding(18)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                VStack(spacing: 6) {
                    Text(label).font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: code)
                        .font(.system(size: 40, weight: .heavy))
                        .tracking(4)
                    Text(verbatim: name).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 32, style: .continuous))

            Text(explainer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button {
                    UIPasteboard.general.string = code
                    copied.toggle()
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.circle(size: 52))
                .accessibilityLabel(Text("Copy"))
                .sensoryFeedback(.success, trigger: copied)

                ShareLink(item: ReferralText.message(code: code)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.capsulePrimary)
            }
        }
    }
}

@MainActor
enum QRCode {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static var cache: [String: UIImage] = [:]

    static func image(for string: String) -> UIImage? {
        if let cached = cache[string] { return cached }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = context.createCGImage(output, from: output.extent)
        else { return nil }
        let image = UIImage(cgImage: cgImage)
        cache[string] = image
        return image
    }
}
