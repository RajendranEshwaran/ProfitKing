#if DEBUG
import Foundation

/// Debug-only launch shortcut for checking screens in the simulator without typing a login.
///
/// `PROFITKING_DEMO=1` uses an in-memory store filled with sample data and signs in.
/// `PROFITKING_TAB=alerts|activity|settings` picks the first tab.
/// `PROFITKING_SCREEN=signup|onboarding|search|stock` opens that screen instead.
/// `PROFITKING_DESCRIBE=<sentence>` submits it in the Alerts tab's Describe an alert card.
/// `PROFITKING_AI=sample` replaces the on-device model with one fixed answer, for simulators that can't run it.
/// Launch with `SIMCTL_CHILD_PROFITKING_DEMO=1 xcrun simctl launch …`. Not compiled into release builds.
@MainActor
struct DemoLaunch {
    let isEnabled: Bool
    /// Use `PreviewAlertInterpreter` instead of the on-device model.
    let usesSampleInterpreter: Bool
    private let tab: String?
    private let screen: String?
    private let sentence: String?

    init(environment: [String: String]) {
        isEnabled = environment["PROFITKING_DEMO"] == "1"
        usesSampleInterpreter = environment["PROFITKING_AI"] == "sample"
        tab = environment["PROFITKING_TAB"]
        screen = environment["PROFITKING_SCREEN"]
        sentence = environment["PROFITKING_DESCRIBE"]
    }

    /// The demo store should start with onboarding unfinished.
    var showsOnboarding: Bool { screen == "onboarding" }

    func apply(to app: AppViewModel) {
        guard isEnabled else { return }
        switch screen {
        case "signup":
            app.handle(LoginEvent.createAccount)
            return
        case "onboarding":
            app.handle(LoginEvent.createAccount)
            app.handle(SignupEvent.signedUp(UserSession.preview))
            return
        default:
            app.handle(LoginEvent.signedIn(UserSession.preview))
        }
        guard let main = app.main else { return }
        switch tab {
        case "alerts": main.selectedTab = .alerts
        case "activity": main.selectedTab = .activity
        case "settings": main.selectedTab = .settings
        default: break
        }
        switch screen {
        case "search": main.showAddTicker()
        case "stock": main.showStock("NVDA", from: main.selectedTab)
        default: break
        }
        if let sentence {
            Task { await main.alerts.describe.useSuggestion(sentence) }
        }
    }
}
#endif
