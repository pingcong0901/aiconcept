import SwiftUI

struct LegalView: View {
    enum Document { case privacy, terms }
    let document: Document

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                switch document {
                case .privacy:
                    paragraph("What We Collect", "We collect your name, contact details and the information you submit in our forms, only to process your application and contact you about it.")
                    paragraph("How We Use It", "Your details are used by our team and your agent to handle your request. They are never shown publicly in the app.")
                    paragraph("Photos", "Photos of plates and registration cards are visible only to our admins.")
                    paragraph("Your Choices", "Providing information is voluntary, but without it we cannot process your application. Contact us anytime to update or delete your data.")
                case .terms:
                    paragraph("Listings", "Prices shown are asking prices. The final price is confirmed by our team with both parties.")
                    paragraph("Listing Fee", "Selling a plate carries a RM30 listing fee, confirmed with you on WhatsApp before listing.")
                    paragraph("Keep Plate", "Plates kept with us can be redeemed by returning the same amount within the agreed period. Monthly interest applies.")
                    paragraph("Auctions", "Every bid is binding. The highest bid when an auction ends wins, subject to verification.")
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle(document == .privacy ? Text("Privacy Policy") : Text("Terms & Conditions"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func paragraph(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(body).font(.subheadline).foregroundStyle(.secondary)
        }
        .card()
    }
}
