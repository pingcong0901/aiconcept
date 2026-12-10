import SwiftUI

/// About two seconds of brand animation while the app gets its data ready.
struct SplashView: View {
    var onFinished: () -> Void

    @State private var appeared = false
    @State private var shine = false
    @State private var progress: CGFloat = 0
    @State private var leaving = false

    private let iconSize: CGFloat = 148

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 28) {
                Image("BrandIcon")
                    .resizable()
                    .scaledToFill()
                    .frame(width: iconSize, height: iconSize)
                    .overlay {
                        // A light sweep across the icon.
                        LinearGradient(colors: [.clear, .white.opacity(0.55), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: iconSize * 0.45)
                            .rotationEffect(.degrees(20))
                            .offset(x: shine ? iconSize : -iconSize)
                            .blendMode(.plusLighter)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.2237, style: .continuous))
                    .shadow(color: Color(red: 0.05, green: 0.25, blue: 0.75).opacity(appeared ? 0.35 : 0),
                            radius: 30, y: 16)
                    .scaleEffect(leaving ? 1.12 : (appeared ? 1 : 0.72))
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 14) {
                    Text(verbatim: AppConfig.brandName)
                        .font(.title2.weight(.bold))
                        .tracking(1)
                    Capsule()
                        .fill(Color(.tertiarySystemFill))
                        .frame(width: 120, height: 4)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary)
                                .frame(width: 120 * progress, height: 4)
                        }
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 12)
            }
        }
        .opacity(leaving ? 0 : 1)
        .task {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { appeared = true }
            withAnimation(.easeInOut(duration: 1.6)) { progress = 1 }
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.easeInOut(duration: 0.9)) { shine = true }
            try? await Task.sleep(for: .milliseconds(1_300))
            if UserDefaults.standard.bool(forKey: "demoSplashHold") { return }
            withAnimation(.easeIn(duration: 0.3)) { leaving = true }
            try? await Task.sleep(for: .milliseconds(300))
            onFinished()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: AppConfig.brandName))
    }
}
