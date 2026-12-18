//
//  ProfitKingApp.swift
//  ProfitKing
//
//  Created by RajayGoms on 12/17/26.
//

import SwiftUI
import SwiftData

@main
struct ProfitKingApp: App {
    // DevelopmentAuthService accepts any login; it is replaced with the security work.
    @State private var appViewModel = AppViewModel(authService: DevelopmentAuthService())

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView(viewModel: appViewModel)
        }
        .modelContainer(sharedModelContainer)
    }
}
