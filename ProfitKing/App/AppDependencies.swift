import Foundation

/// The services the app runs on, created once at launch and passed down to ViewModels.
@MainActor
struct AppDependencies {
    let authService: any AuthService
    let store: any AppDataStore
    let marketData: any MarketDataService
    /// The user's market-data API keys, kept in the Keychain.
    let keyService: any MarketDataKeyService
    let notifications: any NotificationService
}
