import SwiftUI

struct ApplicationRow: View {
    let application: PlateApplication
    var showsApplicant = false

    var body: some View {
        HStack(spacing: 14) {
            SymbolCircle(symbol: application.kind.symbol, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(application.kind.shortTitle).font(.subheadline.weight(.semibold))
                    if !application.plateNumber.isEmpty {
                        Text(verbatim: application.plateNumber.uppercased())
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Group {
                    if showsApplicant {
                        Text(verbatim: application.name)
                    } else {
                        Text(application.createdAt, format: .dateTime.day().month().year())
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                StatusPill(title: application.status.title, tint: application.status.tint)
                if let amount = application.amount {
                    Text(verbatim: amount.ringgit)
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contentShape(Rectangle())
    }
}
