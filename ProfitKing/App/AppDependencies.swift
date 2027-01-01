import Foundation

/// The services the app runs on, created once at launch and passed down to ViewModels.
@MainActor
struct AppDependencies {
    let authService: any AuthService
    let store: any AppDataStore
    let marketData: any MarketDataService
    /// Reads alerts the user describes in words.
    let alertInterpreter: any AlertInterpreter
    let notifications: any NotificationService
}
