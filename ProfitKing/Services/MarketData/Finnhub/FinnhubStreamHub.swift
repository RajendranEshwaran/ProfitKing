import Foundation

/// Live trades from Finnhub's WebSocket, shared by every screen that wants them.
///
/// Holds one connection (the free plan expects a single one), subscribes to the union of
/// the symbols its listeners want, and reconnects with backoff while anyone is listening.
/// Busy stocks trade many times a second, so each symbol is sent on at most every
/// `minimumInterval`, keeping the UI calm; the latest price always wins.
///
/// - Note: Finnhub only accepts the key as a `token` URL parameter on the WebSocket,
///   unlike its REST API, so this connection's URL contains the key.
actor FinnhubStreamHub {
    private struct Listener {
        let symbols: Set<String>
        let continuation: AsyncStream<PriceTick>.Continuation
    }

    private let url: URL?
    private let connector: any WebSocketConnecting
    private let minimumInterval: TimeInterval
    private let maximumBackoff: Duration

    private var listeners: [UUID: Listener] = [:]
    /// Listeners whose stream ended before they were registered.
    private var endedEarly: Set<UUID> = []
    private var connection: (any WebSocketConnection)?
    /// Identifies the current connection, so an old one shutting down can't clear a newer one.
    private var connectionToken = UUID()
    private var subscribed: Set<String> = []
    private var runTask: Task<Void, Never>?
    private var lastSent: [String: Date] = [:]

    init(
        apiKey: String,
        connector: any WebSocketConnecting = URLSessionWebSocketConnector(),
        minimumInterval: TimeInterval = 0.5,
        maximumBackoff: Duration = .seconds(30)
    ) {
        var components = URLComponents(string: "wss://ws.finnhub.io")
        components?.queryItems = [URLQueryItem(name: "token", value: apiKey)]
        self.url = components?.url
        self.connector = connector
        self.minimumInterval = minimumInterval
        self.maximumBackoff = maximumBackoff
    }

    /// Trades for `symbols` until the consumer stops listening.
    nonisolated func stream(for symbols: [String]) -> AsyncStream<PriceTick> {
        let wanted = Set(symbols.map { $0.uppercased() })
        return AsyncStream(bufferingPolicy: .bufferingNewest(32)) { continuation in
            let id = UUID()
            continuation.onTermination = { _ in
                Task { await self.removeListener(id) }
            }
            Task { await self.addListener(id, symbols: wanted, continuation: continuation) }
        }
    }

    /// Symbols currently subscribed on the socket. For tests.
    var subscribedSymbols: Set<String> { subscribed }

    // MARK: Listeners

    private func addListener(_ id: UUID, symbols: Set<String>, continuation: AsyncStream<PriceTick>.Continuation) async {
        if endedEarly.remove(id) != nil { return }
        listeners[id] = Listener(symbols: symbols, continuation: continuation)
        if runTask == nil {
            runTask = Task { await self.run() }
        }
        await syncSubscriptions()
    }

    private func removeListener(_ id: UUID) async {
        guard listeners.removeValue(forKey: id) != nil else {
            endedEarly.insert(id)
            return
        }
        if listeners.isEmpty {
            runTask?.cancel()
            runTask = nil
            connection?.close()
            connection = nil
            subscribed = []
        } else {
            await syncSubscriptions()
        }
    }

    // MARK: Connection

    private func run() async {
        var backoff = Duration.seconds(1)
        while !Task.isCancelled && !listeners.isEmpty {
            guard let url else { return }
            let socket = connector.connect(to: url)
            let token = UUID()
            connectionToken = token
            connection = socket
            subscribed = []
            await syncSubscriptions()
            do {
                while !Task.isCancelled {
                    let text = try await socket.receive()
                    backoff = .seconds(1)
                    handle(text)
                }
            } catch {
                // Dropped or refused; retry below while anyone is listening.
            }
            socket.close()
            if connectionToken == token {
                connection = nil
                subscribed = []
            }
            guard !Task.isCancelled, !listeners.isEmpty else { return }
            try? await Task.sleep(for: backoff)
            backoff = min(backoff * 2, maximumBackoff)
        }
    }

    private func syncSubscriptions() async {
        guard let connection else { return }
        let wanted = listeners.values.reduce(into: Set<String>()) { $0.formUnion($1.symbols) }
        for symbol in wanted.subtracting(subscribed).sorted() {
            try? await connection.send(Self.message("subscribe", symbol))
        }
        for symbol in subscribed.subtracting(wanted).sorted() {
            try? await connection.send(Self.message("unsubscribe", symbol))
        }
        subscribed = wanted
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let message = try? JSONDecoder().decode(Message.self, from: data),
              message.type == "trade",
              let trades = message.data else { return }
        // Keep only the newest trade per symbol in this batch.
        var latest: [String: Message.Trade] = [:]
        for trade in trades where (latest[trade.s]?.t ?? -1) <= trade.t {
            latest[trade.s] = trade
        }
        for trade in latest.values {
            let date = Date(timeIntervalSince1970: trade.t / 1000)
            if let last = lastSent[trade.s], date.timeIntervalSince(last) < minimumInterval { continue }
            lastSent[trade.s] = date
            let tick = PriceTick(symbol: trade.s, price: trade.p, date: date)
            for listener in listeners.values where listener.symbols.contains(trade.s) {
                listener.continuation.yield(tick)
            }
        }
    }

    nonisolated static func message(_ type: String, _ symbol: String) -> String {
        #"{"type":"\#(type)","symbol":"\#(symbol)"}"#
    }

    private nonisolated struct Message: Decodable {
        struct Trade: Decodable {
            let s: String
            let p: Double
            let t: TimeInterval
        }
        let type: String
        let data: [Trade]?
    }
}
