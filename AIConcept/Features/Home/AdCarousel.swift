import SwiftUI
import Combine

/// 首页广告位: paged banners that advance on their own; tap opens the advertised page.
struct AdCarousel: View {
    @Environment(AppStore.self) private var store
    var ads: [AdBanner] = AdBanner.all

    @State private var page = 0
    private let timer = Timer.publish(every: 4.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            TabView(selection: $page) {
                ForEach(ads.indices, id: \.self) { index in
                    Button { store.open(ads[index].route) } label: {
                        AdSlide(ad: ads[index])
                    }
                    .buttonStyle(PressableStyle())
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 188)

            HStack(spacing: 6) {
                ForEach(ads.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? Color.primary : Color(.tertiaryLabel))
                        .frame(width: index == page ? 18 : 6, height: 6)
                }
            }
            .animation(.snappy, value: page)
        }
        .onReceive(timer) { _ in
            guard ads.count > 1 else { return }
            withAnimation(.smooth) { page = (page + 1) % ads.count }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Ads"))
    }
}

private struct AdSlide: View {
    let ad: AdBanner

    private var background: Color {
        switch ad.style {
        case .dark: .black
        case .graphite: Color(white: 0.17)
        case .light: Color(.secondarySystemBackground)
        }
    }

    private var foreground: Color { ad.style == .light ? .primary : .white }

    var body: some View {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text("AD")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(Capsule().strokeBorder(foreground.opacity(0.4), lineWidth: 1))
                        Text(ad.eyebrow)
                            .font(.caption.weight(.semibold))
                            .textCase(.uppercase)
                            .tracking(1)
                    }
                    .opacity(0.7)
                    Spacer(minLength: 0)
                    Text(ad.title)
                        .font(.title2.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(ad.subtitle)
                        .font(.subheadline)
                        .opacity(0.7)
                        .lineLimit(2)
                }
                Spacer(minLength: 12)
                Image(systemName: ad.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(ad.style == .light ? Color.white : Color.black)
                    .frame(width: 52, height: 52)
                    .background(foreground, in: Circle())
            }
            .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(foreground)
        .background {
            // Soft light spots for depth (in the background so they never affect layout).
            ZStack {
                background
                Circle()
                    .fill(foreground.opacity(0.10))
                    .frame(width: 220, height: 220)
                    .blur(radius: 30)
                    .offset(x: 150, y: -70)
                Circle()
                    .fill(foreground.opacity(0.06))
                    .frame(width: 160, height: 160)
                    .blur(radius: 24)
                    .offset(x: -130, y: 80)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}
