import Foundation
import Observation

/// State for Add ticker: symbol search, recent searches, and adding to the watchlist.
@Observable
@MainActor
final class SearchViewModel {
    var query = "" {
        didSet {
            if query != oldValue { scheduleSearch() }
        }
    }
    private(set) var results: [SymbolMatch] = []
    private(set) var recentSearches: [String] = []
    private(set) var watchedSymbols: Set<String> = []
    private(set) var isSearching = false
    private(set) var errorMessage: String?

    let providerName: String

    private let marketData: any MarketDataService
    private let watchlistStore: any WatchlistStore
    private let preferencesStore: any PreferencesStore
    private let debounce: Duration
    private var searchTask: Task<Void, Never>?

    /// - Parameter debounce: Pause after typing before searching.
    init(
        marketData: any MarketDataService,
        watchlistStore: any WatchlistStore,
        preferencesStore: any PreferencesStore,
        debounce: Duration = .milliseconds(250)
    ) {
        self.marketData = marketData
        self.watchlistStore = watchlistStore
        self.preferencesStore = preferencesStore
        self.debounce = debounce
        self.providerName = marketData.providerName
    }

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// True when a search ran and found nothing.
    var showsNoResults: Bool { !trimmedQuery.isEmpty && !isSearching && results.isEmpty && errorMessage == nil }

    func load() {
        recentSearches = (try? preferencesStore.preferences().recentSearches) ?? []
        watchedSymbols = Set(((try? watchlistStore.watchlist()) ?? []).map(\.symbol))
    }

    func isWatched(_ symbol: String) -> Bool {
        watchedSymbols.contains(symbol)
    }

    /// Fills the field with a recent search.
    func useRecent(_ symbol: String) {
        query = symbol
    }

    /// Adds a match to the watchlist and remembers it as a recent search.
    func add(_ match: SymbolMatch) {
        guard !isWatched(match.symbol) else { return }
        do {
            try watchlistStore.addToWatchlist(
                WatchlistEntry(symbol: match.symbol, name: match.name, exchange: match.exchange, addedAt: .now)
            )
            watchedSymbols.insert(match.symbol)
            var preferences = try preferencesStore.preferences()
            preferences.recordSearch(match.symbol)
            try preferencesStore.savePreferences(preferences)
            recentSearches = preferences.recentSearches
        } catch {
            errorMessage = String(localized: "Couldn't add \(match.symbol). Try again.")
        }
    }

    /// Runs the search now, skipping the debounce. Returns when it finishes.
    func searchNow() async {
        searchTask?.cancel()
        await performSearch(for: trimmedQuery)
    }

    private func scheduleSearch() {
        searchTask?.cancel()
        let text = trimmedQuery
        guard !text.isEmpty else {
            results = []
            isSearching = false
            errorMessage = nil
            return
        }
        searchTask = Task { [debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            await performSearch(for: text)
        }
    }

    private func performSearch(for text: String) async {
        guard !text.isEmpty else {
            results = []
            return
        }
        isSearching = true
        errorMessage = nil
        do {
            let found = try await marketData.search(text)
            guard text == trimmedQuery else { return }
            results = found
        } catch {
            guard text == trimmedQuery else { return }
            results = []
            errorMessage = switch error {
            case .networkUnavailable: String(localized: "You're offline. Check your connection and try again.")
            case .unknownSymbol: String(localized: "No match for \(text).")
            }
        }
        isSearching = false
    }
}
