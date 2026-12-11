import SwiftUI

/// Capsule search field used at the top of list pages.
struct SearchField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(text: $text, prompt: Text(prompt)) { Text(prompt) }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }
}

/// Avatar: the user's photo if set, otherwise initials.
struct UserAvatar: View {
    let user: AppUser
    var size: CGFloat = 44

    var body: some View {
        if let data = user.avatarData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            AvatarView(name: user.name, size: size)
        }
    }
}

/// Pop-up after submitting a sell / consign / keep / buy order.
struct OrderPlacedSheet: View {
    let orderNumber: String
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "checkmark")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Color.green, in: Circle())
                .padding(.top, 8)

            VStack(spacing: 8) {
                Text("Order Number").font(.subheadline).foregroundStyle(.secondary)
                Text(verbatim: orderNumber)
                    .font(.title2.weight(.bold))
                    .monospaced()
                    .textSelection(.enabled)
            }

            Text("We will contact you within 24 hours quoting this order number. Please make sure the phone number linked to your account has WhatsApp. If anyone contacts you without an order number, please be careful: they are not our official customer service.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            Button("Done", action: onDone)
                .buttonStyle(.capsule(.accent))
        }
        .padding(24)
        .presentationDetents([.height(470)])
        .presentationCornerRadius(32)
        .presentationBackground(Color(.systemBackground))
        .interactiveDismissDisabled()
    }
}

/// Hairline-separated list row container (no cards).
struct SeparatedRows<Data: RandomAccessCollection, Row: View>: View where Data.Element: Identifiable {
    let data: Data
    var inset: CGFloat = 56
    @ViewBuilder let row: (Data.Element) -> Row

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(data.enumerated()), id: \.element.id) { index, item in
                row(item)
                    .padding(.vertical, 12)
                if index < data.count - 1 {
                    Divider().padding(.leading, inset)
                }
            }
        }
    }
}

// MARK: - Notification bell

extension View {
    /// Top-right bell with an unread dot; opens the notifications page.
    func notificationBell() -> some View {
        modifier(NotificationBell())
    }
}

private struct NotificationBell: ViewModifier {
    @Environment(AppStore.self) private var store
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isShowing = true } label: {
                        Image(systemName: "bell")
                            .overlay(alignment: .topTrailing) {
                                if store.isSignedIn, store.unreadNotifications > 0 {
                                    Circle()
                                        .fill(.red)
                                        .frame(width: 8, height: 8)
                                        .offset(x: 2, y: -1)
                                }
                            }
                    }
                    .accessibilityLabel(Text("Notifications"))
                }
            }
            .navigationDestination(isPresented: $isShowing) { NotificationsView() }
    }
}

struct NotificationsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            if !store.isSignedIn {
                SignInPrompt()
            } else if store.notifications.isEmpty {
                ContentUnavailableView("No Notifications", systemImage: "bell.slash")
            } else {
                List {
                    ForEach(store.notifications) { item in
                        Button { store.markRead(item.id) } label: { NotificationRow(item: item) }
                            .listRowBackground(Color(.systemBackground))
                    }
                }
                .listStyle(.plain)
            }
        }
        .screenBackground()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.isSignedIn, store.unreadNotifications > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark All Read") { withAnimation { store.markAllRead() } }
                }
            }
        }
    }
}

private struct NotificationRow: View {
    let item: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SymbolCircle(symbol: item.symbol, size: 40)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    item.title.font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(item.date, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                item.body
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Circle()
                .fill(item.isRead ? Color.clear : Color.red)
                .frame(width: 8, height: 8)
                .padding(.top, 6)
        }
        .padding(.vertical, 4)
        .foregroundStyle(.primary)
        .contentShape(Rectangle())
    }
}

/// Identifiable wrapper so an order number can drive `.sheet(item:)`.
struct OrderID: Identifiable, Hashable {
    let id: String
}

extension View {
    /// Tapping a plate in the Market: alert with Cancel and Buy → BY order number pop-up.
    func plateBuyAlert(_ plate: Binding<Plate?>) -> some View {
        modifier(PlateBuyAlert(selected: plate))
    }
}

private struct PlateBuyAlert: ViewModifier {
    @Binding var selected: Plate?
    @Environment(AppStore.self) private var store
    @State private var order: OrderID?
    @State private var consent: ConsentRequest?

    func body(content: Content) -> some View {
        content
            .consentSheet($consent)
            .alert(Text(verbatim: selected?.number.uppercased() ?? ""),
                   isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } }),
                   presenting: selected) { plate in
                Button("Cancel", role: .cancel) {}
                Button("Buy") { buy(plate) }
            } message: { plate in
                Text(verbatim: plate.price.ringgit)
            }
            .sheet(item: $order) { order in
                OrderPlacedSheet(orderNumber: order.id) { self.order = nil }
            }
    }

    private func buy(_ plate: Plate) {
        guard store.requireSignIn() else { return }
        store.withConsent([.buyer], request: &consent) { placeOrder(plate) }
    }

    private func placeOrder(_ plate: Plate) {
        Task {
            do {
                let application = try await store.submit(PlateApplication(
                    id: UUID(), kind: .buy, status: .pending, plateNumber: plate.number.uppercased(),
                    name: "", phone: "", email: "", amount: plate.price, remark: "", state: "", social: "",
                    referrerCode: "", attachments: [], userID: nil, createdAt: .now))
                order = OrderID(id: application.orderNumber)
            } catch {
                store.backendError = (error as? SupabaseError)?.message ?? error.localizedDescription
            }
        }
    }
}

extension UIImage {
    /// Scales down (keeping the aspect ratio) so the longest side is at most `maxSide` points.
    func resized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

/// InfoRow for a date, formatted in the app language.
struct DateInfoRow: View {
    let title: LocalizedStringKey
    let date: Date
    var showsTime = true

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Group {
                if showsTime {
                    Text(date, format: .dateTime.year().month().day().hour().minute())
                } else {
                    Text(date, format: .dateTime.year().month().day())
                }
            }
            .fontWeight(.medium)
        }
        .font(.subheadline)
    }
}
