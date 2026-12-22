import Foundation

/// One open WebSocket carrying text messages. Injected so the stream hub can be tested.
nonisolated protocol WebSocketConnection: Sendable {
    func send(_ text: String) async throws
    /// The next text message. Throws when the socket closes or fails.
    func receive() async throws -> String
    func close()
}

/// Opens WebSocket connections.
nonisolated protocol WebSocketConnecting: Sendable {
    func connect(to url: URL) -> any WebSocketConnection
}

/// Opens WebSockets with `URLSession`.
nonisolated struct URLSessionWebSocketConnector: WebSocketConnecting {
    private let session: URLSession

    init(session: URLSession = URLSessionHTTPClient.makeSession()) {
        self.session = session
    }

    func connect(to url: URL) -> any WebSocketConnection {
        let task = session.webSocketTask(with: url)
        task.resume()
        return URLSessionWebSocket(task: task)
    }
}

private nonisolated struct URLSessionWebSocket: WebSocketConnection {
    let task: URLSessionWebSocketTask

    func send(_ text: String) async throws {
        try await task.send(.string(text))
    }

    func receive() async throws -> String {
        switch try await task.receive() {
        case .string(let text):
            return text
        case .data(let data):
            return String(decoding: data, as: UTF8.self)
        @unknown default:
            return ""
        }
    }

    func close() {
        task.cancel(with: .normalClosure, reason: nil)
    }
}
