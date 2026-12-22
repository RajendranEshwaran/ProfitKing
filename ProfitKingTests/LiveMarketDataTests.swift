import Foundation
import Testing
@testable import ProfitKing

// MARK: - HTTP status mapping

struct MarketDataHTTPTests {
    @Test(arguments: [
        (200, nil),
        (401, MarketDataError.invalidAPIKey(.finnhub)),
        (403, MarketDataError.notIncludedInPlan(.finnhub)),
        (429, MarketDataError.rateLimited(.finnhub)),
        (500, MarketDataError.badResponse),
    ])
    func statusMapsToError(status: Int, expected: MarketDataError?) {
        #expect(MarketDataHTTP.error(forStatus: status, provider: .finnhub) == expected)
    }
}

// MARK: - Finnhub REST

struct FinnhubClientTests {
    private static let quoteJSON = #"{"c":182.5,"d":1.5,"dp":0.8,"h":184,"l":180,"o":181,"pc":181,"t":1765900800}"#
    private static let profileJSON = #"{"name":"Apple Inc","exchange":"NASDAQ NMS - GLOBAL MARKET","ticker":"AAPL"}"#
    private static let metricJSON = #"{"metric":{"52WeekHigh":199.62}}"#

    private func appleRoutes() -> [String: StubHTTPClient.Response] {
        [
            "/quote": .init(status: 200, body: Self.quoteJSON),
            "/stock/profile2": .init(status: 200, body: Self.profileJSON),
            "/stock/metric": .init(status: 200, body: Self.metricJSON),
        ]
    }

    @Test func quoteCombinesPriceProfileAndYearHigh() async throws {
        let http = StubHTTPClient(appleRoutes())
        let client = FinnhubClient(apiKey: "secret-key", http: http)

        let quote = try #require(try await client.quote(for: "AAPL"))

        #expect(quote.name == "Apple Inc")
        #expect(quote.exchange == "NASDAQ")
        #expect(quote.price == 182.5)
        #expect(quote.previousClose == 181)
        #expect(quote.fiftyTwoWeekHigh == 199.62)
        #expect(quote.volume == nil)
        #expect(quote.updatedAt == Date(timeIntervalSince1970: 1_765_900_800))
    }

    @Test func keyIsSentInHeaderNeverInURL() async throws {
        let http = StubHTTPClient(appleRoutes())
        _ = try await FinnhubClient(apiKey: "secret-key", http: http).quote(for: "AAPL")

        #expect(!http.requests.isEmpty)
        for request in http.requests {
            #expect(request.value(forHTTPHeaderField: "X-Finnhub-Token") == "secret-key")
            #expect(request.url?.absoluteString.contains("secret-key") == false)
        }
    }

    @Test func profileIsFetchedOncePerSymbol() async throws {
        let http = StubHTTPClient(appleRoutes())
        let client = FinnhubClient(apiKey: "k", http: http)

        _ = try await client.quote(for: "AAPL")
        _ = try await client.quote(for: "AAPL")

        #expect(http.requests(to: "/quote").count == 2)
        #expect(http.requests(to: "/stock/profile2").count == 1)
        #expect(http.requests(to: "/stock/metric").count == 1)
    }

    @Test func unknownSymbolIsNil() async throws {
        let http = StubHTTPClient(["/quote": .init(status: 200, body: #"{"c":0,"d":null,"dp":null,"h":0,"l":0,"o":0,"pc":0,"t":0}"#)])
        let quote = try await FinnhubClient(apiKey: "k", http: http).quote(for: "ZZZZ")
        #expect(quote == nil)
    }

    @Test func rejectedKeyThrows() async {
        let http = StubHTTPClient(["/quote": .init(status: 401, body: #"{"error":"Invalid API key"}"#)])
        await #expect(throws: MarketDataError.invalidAPIKey(.finnhub)) {
            try await FinnhubClient(apiKey: "bad", http: http).validateKey()
        }
    }

    @Test func offlineThrowsNetworkUnavailable() async {
        await #expect(throws: MarketDataError.networkUnavailable) {
            try await FinnhubClient(apiKey: "k", http: StubHTTPClient(offline: true)).search("app")
        }
    }

    @Test func searchKeepsUSStocksAndTitleCasesNames() async throws {
        let body = #"""
        {"count":4,"result":[
          {"description":"APPLE INC","displaySymbol":"AAPL","symbol":"AAPL","type":"Common Stock"},
          {"description":"APPLE INC","displaySymbol":"AAPL.MX","symbol":"AAPL.MX","type":"Common Stock"},
          {"description":"APPLE HOSPITALITY REIT INC","displaySymbol":"APLE","symbol":"APLE","type":"REIT"},
          {"description":"AAPL 2X LONG","displaySymbol":"AAPLW","symbol":"AAPLW","type":"Warrant"}
        ]}
        """#
        let http = StubHTTPClient(["/search": .init(status: 200, body: body)])

        let matches = try await FinnhubClient(apiKey: "k", http: http).search("apple")

        #expect(matches.map(\.symbol) == ["AAPL", "APLE"])
        #expect(matches.first?.name == "Apple Inc")
    }

    @Test(arguments: [
        ("NASDAQ NMS - GLOBAL MARKET", "NASDAQ"),
        ("NEW YORK STOCK EXCHANGE, INC.", "NYSE"),
        ("NYSE ARCA", "NYSE Arca"),
        ("LSE", "LSE"),
    ])
    func exchangeNamesAreShortened(raw: String, short: String) {
        #expect(FinnhubClient.shortExchange(raw) == short)
    }
}

// MARK: - Polygon REST

struct PolygonClientTests {
    /// Two bars on Mon 15 Dec 2025 and one on Tue 16 Dec 2025, New York time.
    private static let barsJSON = #"""
    {"ticker":"AAPL","resultsCount":3,"results":[
      {"t":1765809000000,"c":180.1,"o":180,"h":181,"l":179,"v":1000},
      {"t":1765812600000,"c":181.2,"o":180,"h":182,"l":179,"v":1000},
      {"t":1765895400000,"c":183.4,"o":182,"h":184,"l":181,"v":1000}
    ]}
    """#

    private static let now = Date(timeIntervalSince1970: 1_765_920_000) // Tue 16 Dec 2025, evening ET

    @Test func historyParsesBarsWithBearerKey() async throws {
        let http = StubHTTPClient(["/2025-12-16": .init(status: 200, body: Self.barsJSON)])
        let client = PolygonClient(apiKey: "poly-key", http: http, now: { Self.now })

        let points = try await client.history(for: "AAPL", range: .month)

        #expect(points.map(\.price) == [180.1, 181.2, 183.4])
        let request = try #require(http.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer poly-key")
        #expect(request.url?.absoluteString.contains("poly-key") == false)
        #expect(request.url?.path().contains("/range/1/day/2025-11-15/2025-12-16") == true)
    }

    @Test func dayRangeKeepsOnlyTheLatestSession() async throws {
        let http = StubHTTPClient(["/2025-12-16": .init(status: 200, body: Self.barsJSON)])
        let client = PolygonClient(apiKey: "k", http: http, now: { Self.now })

        let points = try await client.history(for: "AAPL", range: .day)

        #expect(points.map(\.price) == [183.4])
    }

    @Test func historyIsCached() async throws {
        let http = StubHTTPClient(["/2025-12-16": .init(status: 200, body: Self.barsJSON)])
        let client = PolygonClient(apiKey: "k", http: http, now: { Self.now })

        _ = try await client.history(for: "AAPL", range: .year)
        _ = try await client.history(for: "AAPL", range: .year)

        #expect(http.requests.count == 1)
    }

    @Test func planWithoutAccessThrows() async {
        let http = StubHTTPClient(["/2025-12-16": .init(status: 403, body: #"{"status":"NOT_AUTHORIZED"}"#)])
        let client = PolygonClient(apiKey: "k", http: http, now: { Self.now })
        await #expect(throws: MarketDataError.notIncludedInPlan(.polygon)) {
            try await client.history(for: "AAPL", range: .week)
        }
    }
}

// MARK: - Finnhub WebSocket

struct FinnhubStreamHubTests {
    private static func trade(_ symbol: String, _ price: Double, ms: Int) -> String {
        #"{"type":"trade","data":[{"s":"\#(symbol)","p":\#(price),"t":\#(ms),"v":10}]}"#
    }

    @Test func subscribesAndForwardsTrades() async throws {
        let connector = FakeSocketConnector()
        let hub = FinnhubStreamHub(apiKey: "ws-key", connector: connector, minimumInterval: 0)
        var iterator = hub.stream(for: ["nvda"]).makeAsyncIterator()

        #expect(await eventually { await connector.opened.first?.socket.sent.count == 1 })
        let (url, socket) = try #require(connector.opened.first)
        #expect(url.absoluteString == "wss://ws.finnhub.io?token=ws-key")
        #expect(await socket.sent == [#"{"type":"subscribe","symbol":"NVDA"}"#])

        await socket.push(#"{"type":"ping"}"#)
        await socket.push(Self.trade("NVDA", 140.25, ms: 1_765_900_800_000))
        let tick = try #require(await iterator.next())
        #expect(tick.symbol == "NVDA")
        #expect(tick.price == 140.25)
        #expect(tick.date == Date(timeIntervalSince1970: 1_765_900_800))
    }

    @Test func throttlesBurstsPerSymbol() async throws {
        let connector = FakeSocketConnector()
        let hub = FinnhubStreamHub(apiKey: "k", connector: connector, minimumInterval: 1)
        var iterator = hub.stream(for: ["NVDA"]).makeAsyncIterator()
        #expect(await eventually { await connector.opened.first?.socket.sent.count == 1 })
        let socket = try #require(connector.opened.first?.socket)

        await socket.push(Self.trade("NVDA", 1, ms: 1_000))
        await socket.push(Self.trade("NVDA", 2, ms: 1_200)) // within 1 s: dropped
        await socket.push(Self.trade("NVDA", 3, ms: 2_100))

        #expect(await iterator.next()?.price == 1)
        #expect(await iterator.next()?.price == 3)
    }

    @Test func sharesOneSocketAndUnsubscribesWhenAListenerLeaves() async throws {
        let connector = FakeSocketConnector()
        let hub = FinnhubStreamHub(apiKey: "k", connector: connector, minimumInterval: 0)
        let keep = Task { for await _ in hub.stream(for: ["AAPL"]) {} }
        let leave = Task { for await _ in hub.stream(for: ["AAPL", "TSLA"]) {} }

        #expect(await eventually { await hub.subscribedSymbols == ["AAPL", "TSLA"] })
        #expect(connector.opened.count == 1)

        leave.cancel()
        #expect(await eventually { await hub.subscribedSymbols == ["AAPL"] })
        let socket = try #require(connector.opened.first?.socket)
        #expect(await socket.sent.contains(#"{"type":"unsubscribe","symbol":"TSLA"}"#))

        keep.cancel()
        #expect(await eventually { await socket.isClosed })
    }

    @Test func reconnectsAfterADrop() async throws {
        let connector = FakeSocketConnector()
        let hub = FinnhubStreamHub(apiKey: "k", connector: connector, minimumInterval: 0, maximumBackoff: .milliseconds(50))
        let listening = Task { for await _ in hub.stream(for: ["AAPL"]) {} }
        defer { listening.cancel() }
        #expect(await eventually { connector.opened.count == 1 })

        await connector.opened[0].socket.close()

        #expect(await eventually { connector.opened.count == 2 })
        #expect(await eventually { await connector.opened.last?.socket.sent == [#"{"type":"subscribe","symbol":"AAPL"}"#] })
    }
}

// MARK: - Combined service

struct LiveMarketDataServiceTests {
    @Test func withoutAFinnhubKeyItServesTheFallback() async throws {
        let fallback = MockMarketDataService(quotes: [Fixtures.quote("NVDA", price: 100, previousClose: 98)])
        let http = StubHTTPClient()
        let service = LiveMarketDataService(keys: InMemoryAPIKeyStore(), fallback: fallback, http: http)

        #expect(!service.isLive)
        #expect(service.providerName == "Mock data")
        #expect(try await service.quotes(for: ["NVDA"]).map(\.price) == [100])
        #expect(http.requests.isEmpty)
    }

    @Test func withAFinnhubKeyQuotesComeFromFinnhub() async throws {
        let http = StubHTTPClient([
            "/quote": .init(status: 200, body: #"{"c":182.5,"h":184,"l":180,"o":181,"pc":181,"t":0}"#),
            "/stock/profile2": .init(status: 200, body: #"{"name":"Apple Inc","exchange":"NASDAQ"}"#),
            "/stock/metric": .init(status: 200, body: #"{"metric":{}}"#),
        ])
        let service = LiveMarketDataService(
            keys: InMemoryAPIKeyStore([.finnhub: "k"]), fallback: MockMarketDataService(), http: http
        )

        #expect(service.isLive)
        #expect(service.providerName == "Finnhub")
        let quotes = try await service.quotes(for: ["AAPL", "MSFT"])
        #expect(quotes.map(\.symbol) == ["AAPL", "MSFT"])
        #expect(quotes.first?.price == 182.5)
    }

    @Test func chartsNeedAPolygonKeyOnceLive() async {
        let service = LiveMarketDataService(
            keys: InMemoryAPIKeyStore([.finnhub: "k"]), fallback: MockMarketDataService(), http: StubHTTPClient()
        )
        await #expect(throws: MarketDataError.missingAPIKey(.polygon)) {
            try await service.history(for: "AAPL", range: .day)
        }
    }

    @Test func everyQuoteFailingThrowsTheReason() async {
        let http = StubHTTPClient(["/quote": .init(status: 429, body: "{}")])
        let service = LiveMarketDataService(
            keys: InMemoryAPIKeyStore([.finnhub: "k"]), fallback: MockMarketDataService(), http: http
        )
        await #expect(throws: MarketDataError.rateLimited(.finnhub)) {
            try await service.quotes(for: ["AAPL", "MSFT"])
        }
    }

    @Test func savingAKeyLaterSwitchesToLive() async throws {
        let keys = InMemoryAPIKeyStore()
        let service = LiveMarketDataService(keys: keys, fallback: MockMarketDataService(), http: StubHTTPClient())
        #expect(!service.isLive)

        try keys.save("k", for: .finnhub)
        try keys.save("p", for: .polygon)

        #expect(service.isLive)
        #expect(service.providerName == "Finnhub · Polygon")
    }
}

// MARK: - Keys

struct ValidatingMarketDataKeyServiceTests {
    @Test func validKeyIsTrimmedAndSaved() async throws {
        let store = InMemoryAPIKeyStore()
        let http = StubHTTPClient(["/quote": .init(status: 200, body: #"{"c":1,"h":1,"l":1,"o":1,"pc":1,"t":0}"#)])
        let service = ValidatingMarketDataKeyService(store: store, http: http)

        try await service.save("  abc123 \n", for: .finnhub)

        #expect(store.key(for: .finnhub) == "abc123")
        #expect(service.hasKey(for: .finnhub))
        #expect(http.requests.first?.value(forHTTPHeaderField: "X-Finnhub-Token") == "abc123")
    }

    @Test func rejectedKeyIsNotSaved() async {
        let store = InMemoryAPIKeyStore()
        let http = StubHTTPClient(["/prev": .init(status: 401, body: "{}")])
        let service = ValidatingMarketDataKeyService(store: store, http: http)

        await #expect(throws: MarketDataKeyError.rejected(.invalidAPIKey(.polygon))) {
            try await service.save("wrong", for: .polygon)
        }
        #expect(store.key(for: .polygon) == nil)
    }

    @Test func blankKeyIsRefusedWithoutARequest() async {
        let http = StubHTTPClient()
        let service = ValidatingMarketDataKeyService(store: InMemoryAPIKeyStore(), http: http)
        await #expect(throws: MarketDataKeyError.empty) {
            try await service.save("   ", for: .finnhub)
        }
        #expect(http.requests.isEmpty)
    }

    @Test func removeDeletesTheKey() throws {
        let store = InMemoryAPIKeyStore([.finnhub: "k"])
        let service = ValidatingMarketDataKeyService(store: store, http: StubHTTPClient())
        try service.remove(for: .finnhub)
        #expect(!service.hasKey(for: .finnhub))
    }
}

struct KeychainAPIKeyStoreTests {
    @Test func savesReplacesAndDeletes() throws {
        let store = KeychainAPIKeyStore(service: "com.profitking.tests.\(UUID().uuidString)")
        defer { try? store.delete(for: .finnhub) }

        #expect(store.key(for: .finnhub) == nil)
        try store.save("first", for: .finnhub)
        #expect(store.key(for: .finnhub) == "first")
        try store.save("second", for: .finnhub)
        #expect(store.key(for: .finnhub) == "second")
        #expect(store.key(for: .polygon) == nil)
        try store.delete(for: .finnhub)
        #expect(store.key(for: .finnhub) == nil)
        try store.delete(for: .finnhub)
    }
}
