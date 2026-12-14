import SwiftUI

/// Live auction updates over Supabase Realtime (Phoenix channels on a WebSocket).
/// The database broadcasts on the public channel "auctions":
///   • "bid"     – { auction_id, ends_at, bid_count, bid: { id, user_id, bidder_name, amount, placed_at } }
///   • "auction" – { auction_id, op: INSERT/UPDATE/DELETE, ends_at, closed_manually }
///   • "pool"    – { pool_id, op, entries_count, drawn_at, refunded_at }
/// The socket is open only while an auction screen is on screen and the app is active.
@MainActor
final class AuctionRealtime {
    static let shared = AuctionRealtime()

    weak var store: AppStore?

    private var viewers = 0
    private var isActive = true
    private var task: URLSessionWebSocketTask?
    private var loop: Task<Void, Never>?
    private var ref = 0

    private let topic = "realtime:auctions"

    /// A screen that shows live prices appeared / disappeared.
    func addViewer() {
        viewers += 1
        update()
    }

    func removeViewer() {
        viewers = max(0, viewers - 1)
        update()
    }

    func setActive(_ active: Bool) {
        isActive = active
        update()
    }

    private var wanted: Bool { viewers > 0 && isActive && store?.isLive == true }

    private func update() {
        if wanted, loop == nil {
            loop = Task { await run() }
        } else if !wanted, loop != nil {
            loop?.cancel()
            loop = nil
            task?.cancel(with: .goingAway, reason: nil)
            task = nil
        }
    }

    /// Connects, joins the channel, and reconnects (catching up with a refresh) until no longer wanted.
    private func run() async {
        var isReconnect = false
        while !Task.isCancelled && wanted {
            let url = SupabaseConfig.url
                .appending(path: "realtime/v1/websocket")
                .appending(queryItems: [URLQueryItem(name: "apikey", value: SupabaseConfig.publishableKey),
                                        URLQueryItem(name: "vsn", value: "1.0.0")])
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.scheme = "wss"
            guard let socketURL = components?.url else { return }
            let socket = URLSession.shared.webSocketTask(with: socketURL)
            task = socket
            socket.resume()
            send(["topic": topic, "event": "phx_join", "join_ref": "1",
                  "payload": ["config": ["broadcast": ["self": true], "presence": ["key": ""],
                                         "postgres_changes": [] as [Any], "private": false]]])
            // Bids placed while we were disconnected.
            if isReconnect { await store?.refresh() }
            isReconnect = true

            let heartbeat = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(25))
                    send(["topic": "phoenix", "event": "heartbeat", "payload": [String: Any]()])
                }
            }
            while !Task.isCancelled {
                guard let message = try? await socket.receive() else { break }
                if case .string(let text) = message { handle(text) }
            }
            heartbeat.cancel()
            socket.cancel(with: .goingAway, reason: nil)
            if Task.isCancelled { break }
            try? await Task.sleep(for: .seconds(3))
        }
    }

    private func send(_ object: [String: Any]) {
        guard let task else { return }
        ref += 1
        var message = object
        message["ref"] = String(ref)
        guard let data = try? JSONSerialization.data(withJSONObject: message),
              let text = String(data: data, encoding: .utf8) else { return }
        task.send(.string(text)) { _ in }
    }

    private struct Envelope: Decodable {
        struct Broadcast: Decodable {
            var event: String
            var payload: Payload
        }
        var event: String
        var payload: Broadcast?
    }

    struct Payload: Decodable {
        struct BidRow: Decodable {
            var id: UUID
            var userId: UUID?
            var bidderName: String
            var amount: Int
            var placedAt: Date
        }
        var auctionId: UUID?
        var poolId: UUID?
        var entriesCount: Int?
        var drawnAt: Date?
        var refundedAt: Date?
        var op: String?
        var endsAt: Date?
        var closedManually: Bool?
        var bidCount: Int?
        var bid: BidRow?
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let envelope = try? SupabaseClient.decoder.decode(Envelope.self, from: data),
              envelope.event == "broadcast", let broadcast = envelope.payload else { return }
        store?.applyRealtime(event: broadcast.event, broadcast.payload)
    }
}

extension View {
    /// Keeps auction prices live (Realtime) while this screen is visible.
    func liveAuctionUpdates() -> some View { modifier(LiveAuctionModifier()) }
}

private struct LiveAuctionModifier: ViewModifier {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear {
                AuctionRealtime.shared.store = store
                AuctionRealtime.shared.addViewer()
            }
            .onDisappear { AuctionRealtime.shared.removeViewer() }
            .onChange(of: scenePhase) { _, phase in AuctionRealtime.shared.setActive(phase == .active) }
    }
}
