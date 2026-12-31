import Foundation

/// Sends HTTP requests. Injected so API clients can be tested with canned responses.
nonisolated protocol HTTPClient: Sendable {
    /// The response body and status code. Throws only for transport failures (offline, timeout).
    func data(for request: URLRequest) async throws -> (Data, Int)
}

/// Sends requests with a `URLSession` that never caches responses (they can carry account data).
nonisolated struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    init(session: URLSession = URLSessionHTTPClient.makeSession()) {
        self.session = session
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: configuration)
    }

    func data(for request: URLRequest) async throws -> (Data, Int) {
        let (data, response) = try await session.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

/// Shared request and response handling for the market-data REST clients.
nonisolated enum MarketDataHTTP {
    /// Sends `request` and decodes a successful JSON body, mapping failures to `MarketDataError`.
    static func get<Response: Decodable>(
        _ request: URLRequest,
        as type: Response.Type,
        provider: MarketDataProvider,
        client: any HTTPClient
    ) async throws(MarketDataError) -> Response {
        let data: Data
        let status: Int
        do {
            (data, status) = try await client.data(for: request)
        } catch {
            throw .networkUnavailable
        }
        if let failure = error(forStatus: status, provider: provider) {
            throw failure
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw .badResponse
        }
    }

    /// The error for an HTTP status, or nil for success.
    static func error(forStatus status: Int, provider: MarketDataProvider) -> MarketDataError? {
        switch status {
        case 200..<300: nil
        case 401: .invalidAPIKey(provider)
        case 403: .notIncludedInPlan(provider)
        case 429: .rateLimited(provider)
        default: .badResponse
        }
    }
}
