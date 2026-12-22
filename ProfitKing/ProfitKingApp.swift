//
//  ProfitKingApp.swift
//  ProfitKing
//
//  Created by RajayGoms on 12/17/26.
//

import SwiftData
import SwiftUI
import UserNotifications

@main
struct ProfitKingApp: App {
    private let container: ModelContainer
    private let notificationPresenter = ForegroundNotificationPresenter()
    @State private var appViewModel: AppViewModel

    init() {
        let schema = Schema(AppSchema.models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
        UNUserNotificationCenter.current().delegate = notificationPresenter

        var store: any AppDataStore = SwiftDataStore(container: container)
        let keyStore = KeychainAPIKeyStore()
        // Live with the user's own Finnhub/Polygon keys; sample prices until a Finnhub key is saved.
        var marketData: any MarketDataService = LiveMarketDataService(keys: keyStore, fallback: SampleMarketDataService())
        #if DEBUG
        let demo = DemoLaunch(environment: ProcessInfo.processInfo.environment)
        if demo.isEnabled {
            store = PreviewData.store(onboarded: !demo.showsOnboarding)
            marketData = SampleMarketDataService()
        }
        #endif

        let dependencies = AppDependencies(
            // Accepts any login; replaced with the planned security work.
            authService: DevelopmentAuthService(),
            store: store,
            marketData: marketData,
            keyService: ValidatingMarketDataKeyService(store: keyStore),
            notifications: UserNotificationService()
        )
        let appViewModel = AppViewModel(dependencies: dependencies)
        #if DEBUG
        demo.apply(to: appViewModel)
        #endif
        _appViewModel = State(initialValue: appViewModel)
    }

    var body: some Scene {
        WindowGroup {
            RootView(viewModel: appViewModel)
        }
        .modelContainer(container)
    }
}
