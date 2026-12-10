import SwiftUI
import CoreImage.CIFilterBuiltins

/// Agent referral card with a native Core Image QR code.
struct ReferralView: View {
    let agent: AppUser
    @State private var copied = false

    private var code: String { agent.agentCode ?? "" }

    var body: some View {
        ScrollView {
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
                        Text("Agent ID").font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: code)
                            .font(.system(size: 40, weight: .heavy))
                            .tracking(4)
                        Text(verbatim: agent.name).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 32, style: .continuous))

                Text("Clients and new agents enter your ID when they sign up or submit a form. Their applications then show up in your Records.")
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
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("My Referral Code")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum QRCode {
    static func image(for string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cgImage = CIContext().createCGImage(output, from: output.extent)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
