import Foundation
import Synchronization
@testable import ProfitKing

/// Answers HTTP requests from a table keyed by URL path, and records every request.
final class StubHTTPClient: HTTPClient {
    struct Response: Sendable {
        let status: Int
        let body: String
    }

    private let routes: Mutex<[String: Response]>
    private let log = Mutex<[URLRequest]>([])
    private let offline: Bool

    /// - Parameters:
    ///   - routes: Responses by URL path suffix, e.g. `"/quote"`.
    ///   - offline: Every request fails like a dropped connection.
    init(_ routes: [String: Response] = [:], offline: Bool = false) {
        self.routes = Mutex(routes)
        self.offline = offline
    }

    var requests: [URLRequest] { log.withLock { $0 } }

    func requests(to pathSuffix: String) -> [URLRequest] {
        requests.filter { $0.url?.path().hasSuffix(pathSuffix) == true }
    }

    func data(for request: URLRequest) async throws -> (Data, Int) {
        log.withLock { $0.append(request) }
        if offline { throw URLError(.notConnectedToInternet) }
        let path = request.url?.path() ?? ""
        let match = routes.withLock { routes in
            routes.first { path.hasSuffix($0.key) }?.value
        }
        guard let match else { return (Data(), 404) }
        return (Data(match.body.utf8), match.status)
    }
}

/// An `APIKeyStore` in memory, so tests never touch the real Keychain.
final class InMemoryAPIKeyStore: APIKeyStore {
    private let keys: Mutex<[MarketDataProvider: String]>

    init(_ keys: [MarketDataProvider: String] = [:]) {
        self.keys = Mutex(keys)
    }

    func key(for provider: MarketDataProvider) -> String? { keys.withLock { $0[provider] } }
    func save(_ key: String, for provider: MarketDataProvider) throws(APIKeyStoreError) { keys.withLock { $0[provider] = key } }
    func delete(for provider: MarketDataProvider) throws(APIKeyStoreError) { _ = keys.withLock { $0.removeValue(forKey: provider) } }
}

/// A key service with a scripted save result.
final class MockMarketDataKeyService: MarketDataKeyService {
    private let saved: Mutex<Set<MarketDataProvider>>
    private let saveError: MarketDataKeyError?
    private let attempts = Mutex<[String]>([])

    init(saved: Set<MarketDataProvider> = [], saveError: MarketDataKeyError? = nil) {
        self.saved = Mutex(saved)
        self.saveError = saveError
    }

    /// Keys passed to `save`, in order.
    var savedKeys: [String] { attempts.withLock { $0 } }

    func hasKey(for provider: MarketDataProvider) -> Bool { saved.withLock { $0.contains(provider) } }

    func save(_ key: String, for provider: MarketDataProvider) async throws(MarketDataKeyError) {
        attempts.withLock { $0.append(key) }
        if let saveError { throw saveError }
        _ = saved.withLock { $0.insert(provider) }
    }

    func remove(for provider: MarketDataProvider) throws(MarketDataKeyError) {
        _ = saved.withLock { $0.remove(provider) }
    }
}

/// A WebSocket the test feeds messages into and reads sent messages from.
actor FakeSocket {
    private var inbox: [String] = []
    private var waiter: CheckedContinuation<String, any Error>?
    private(set) var sent: [String] = []
    private(set) var isClosed = false

    /// Delivers `text` as if the server sent it.
    func push(_ text: String) {
        if let waiter {
            self.waiter = nil
            waiter.resume(returning: text)
        } else {
            inbox.append(text)
        }
    }

    fileprivate func record(_ text: String) { sent.append(text) }

    fileprivate func next() async throws -> String {
        if isClosed { throw URLError(.networkConnectionLost) }
        if !inbox.isEmpty { return inbox.removeFirst() }
        return try await withCheckedThrowingContinuation { waiter = $0 }
    }

    /// Closes the socket; a pending receive fails like a dropped connection.
    func close() {
        isClosed = true
        waiter?.resume(throwing: URLError(.networkConnectionLost))
        waiter = nil
    }
}

/// Hands out `FakeSocket`s and remembers each one and the URL it was opened with.
final class FakeSocketConnector: WebSocketConnecting {
    private let sockets = Mutex<[(url: URL, socket: FakeSocket)]>([])

    var opened: [(url: URL, socket: FakeSocket)] { sockets.withLock { $0 } }

    func connect(to url: URL) -> any WebSocketConnection {
        let socket = FakeSocket()
        sockets.withLock { $0.append((url, socket)) }
        return Connection(socket: socket)
    }

    private struct Connection: WebSocketConnection {
        let socket: FakeSocket
        func send(_ text: String) async throws { await socket.record(text) }
        func receive() async throws -> String { try await socket.next() }
        func close() { Task { await socket.close() } }
    }
}

/// Polls `condition` until it holds or about two seconds pass.
func eventually(_ condition: @Sendable () async -> Bool) async -> Bool {
    for _ in 0..<200 {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return false
}
