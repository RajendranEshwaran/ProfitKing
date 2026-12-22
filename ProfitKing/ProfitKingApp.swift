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
        #if DEBUG
        let demo = DemoLaunch(environment: ProcessInfo.processInfo.environment)
        if demo.isEnabled { store = PreviewData.store(onboarded: !demo.showsOnboarding) }
        #endif

        let dependencies = AppDependencies(
            // Accepts any login; replaced with the planned security work.
            authService: DevelopmentAuthService(),
            store: store,
            // Sample prices; replaced with the Finnhub / Polygon actors.
            marketData: SampleMarketDataService(),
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
