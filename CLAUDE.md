# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

ProfitKing is a SwiftUI + SwiftData app for iPhone and iPad (`TARGETED_DEVICE_FAMILY = 1,2`). It requires iOS 26.0 or later. It is a stock price alert app: a watchlist with live prices, price alerts, and a log of alerts that fired.

## Build and run

Use the `Makefile`. It wraps `xcodebuild` with the shared `ProfitKing` scheme, the `iPhone 17` simulator, and `build/DerivedData`:

```sh
make build                                   # build for the simulator
make test                                    # run all unit tests
make test-one ONLY=AlertEvaluatorTests       # one suite
make test-one ONLY=AlertEvaluatorTests/aboveFiresAtOrOverTarget   # one test ("()" is appended automatically)
make run                                     # build, install and launch in the simulator
make clean
```

Use a different simulator with `SIM="iPhone 17 Pro"`. No linter is configured.

## Engineering Rules

### Architecture
- MVVM only. Views render state and forward user actions; no business logic in Views.
- ViewModels are `@Observable` and `@MainActor`. One ViewModel per screen or card.
- Every service (market data, alerts, persistence) is a protocol, injected into the ViewModel through its initializer. No singletons inside ViewModels.
- Networking lives in actors (Finnhub WebSocket, Polygon REST). Persistence uses SwiftData.

### Reusable UI components
- All UI is built from components in `DesignSystem/`: GlassCard, PrimaryButton, SecondaryButton, PricePill, SegmentedPicker, SparklineView.
- Components take configuration through parameters or styles (e.g. `ButtonStyle`) so they can be customized later.
- Colors, spacing, radii and fonts come from `DesignTokens.swift`. Never hard-code a color or a size in a View.

### Visual style
- Indigo glass theme: primary #5B4CF5, gradient #6D5BFF→#9B5CF6, gains #087F56, losses #D2412F.
- Cards use `.ultraThinMaterial` with a 1pt white border and a soft shadow.
- Buttons: gradient fill, glow shadow, pressed-state scale animation, haptic feedback, minimum 44pt tap target.

### Dashboard and cards
- Every feature is a card conforming to `DashboardCard` (id, title, view, ViewModel).
- Cards are registered in `CardRegistry`; the Dashboard renders whatever the registry holds, so cards can be added, removed and reordered while the app runs.
- The user's card order is saved with SwiftData.

### Multi-device
- Support iPhone and iPad in portrait and landscape. Use size classes, `ViewThatFits` and adaptive grids; never fixed screen widths.
- iPad uses `NavigationSplitView`; iPhone uses `NavigationStack`.

### Code quality
- Swift 6 strict concurrency, async/await only. No force unwraps, no `try!`.
- Small, single-purpose types. Document public APIs with `///`.
- Accessibility: Dynamic Type, VoiceOver labels on icon-only buttons.

### Testing
- Every ViewModel and service gets unit tests (Swift Testing, `@Test`), using mock services.
- Every component has a SwiftUI Preview, including dark mode and large text.
- A change is done only when `make test` passes (scheme `ProfitKing`, iPhone 17 simulator).

## Automation

- **Tests**: `ProfitKingTests/` is a hosted unit-test target (Swift Testing, `@testable import ProfitKing`). Tests build a fresh in-memory `ModelContainer` per test. Mark suites `@MainActor`, because app types are main-actor isolated by default and the test target doesn't have that default.
- **Claude Code hook**: `.claude/settings.json` runs `.claude/hooks/build-on-swift-edit.sh` after every Swift edit made with the Edit or Write tools. Swift files changed through Bash (`sed`, scripts) don't trigger it, so run `make build` after those. It does an incremental `build-for-testing` (about 3s), and on failure the compiler errors come back to Claude as a blocking message. Fix them before moving on.
- **CI**: `.github/workflows/ci.yml` runs `make test` on `macos-26` for pushes to `main` and for pull requests. It uploads the `.xcresult` when a run fails.
- **Signing**: `make` and the hook build with ad-hoc signing (`CODE_SIGN_IDENTITY=-`). Don't switch back to `CODE_SIGNING_ALLOWED=NO`: unsigned simulator builds lose Keychain access (`errSecMissingEntitlement`, -34018), so saving API keys and the Keychain tests fail.
- The scheme is shared (`ProfitKing.xcodeproj/xcshareddata/xcschemes/`) so CI can see it. A new test target must be added to its `<Testables>`.

## Current code

All screens from the design canvas "Stock alerts iOS app screens" (Indigo glass page) are built: Log in, Sign up, Onboarding, Watchlist dashboard, Add ticker, Stock detail, New/Edit alert, Alerts, Activity, Settings. Password reset has no design yet and shows a "Not built yet" alert.

- **App flow**: `ProfitKingApp` builds `AppDependencies` (auth, `SwiftDataStore`, market data, notifications) and an `AppViewModel`, whose `phase` drives `RootView`: login → signup → onboarding (first sign-in only) → main. Screens report back through event enums (`LoginEvent`, `SignupEvent`, `SettingsEvent`) or closures; ViewModels never reach up to their owner directly.
- **Main app**: `MainViewModel` exists only while signed in. It owns the tab ViewModels, one `NavigationRouter` per tab, the `CardRegistry`, and the `AlertMonitor`. `MainView` is a `TabView` (`.sidebarAdaptable`); each tab uses `AdaptiveNavigation`, which is a `NavigationSplitView` in regular width and a `NavigationStack` in compact width. Push screens with `router.show(.stock(symbol:))`, never with `NavigationLink`, so both layouts work.
- **Dashboard**: cards conform to `DashboardCard` (`Features/Dashboard/`) and are registered in `CardRegistry`, which saves the visible order through `DashboardLayoutStore`. Each card has its own ViewModel and view in `Features/Dashboard/Cards/`. Add a card by registering it in `MainViewModel.init`; give it a new stable `DashboardCardID` (saved on disk, never rename). If it shows stored data, also call its ViewModel's `refresh()` from `MainViewModel.refresh()`. Once a user has customized the dashboard, a newly registered card starts hidden: `CardRegistry.register` shows only the IDs in the saved layout.
- **Reloading**: ViewModels that load in `.task` expose `refreshID` and `refresh()`; views use `.task(id: viewModel.refreshID)`. `MainViewModel.refresh()` runs on tab switches, pops and sheet dismissals so data changed on one screen shows on the others.
- **ViewModel ownership**: a view handed a ViewModel that its parent builds in `body` (e.g. `StockDetailView` from a navigation destination) must keep it in `@State`, or every parent redraw swaps in a fresh, unloaded ViewModel.
- **Services** (`Services/`) are protocols with typed throws. `DevelopmentAuthService` is a stand-in that accepts any login; it gets replaced with the planned security work. Previews use `PreviewAuthService`, `PreviewNotificationService`, `PreviewAlertInterpreter` and `PreviewData` (all `#if DEBUG`); tests use `ProfitKingTests/Mocks/` plus `SwiftDataStore.inMemory()`.
- **Market data**: `LiveMarketDataService` combines `FinnhubClient` (quotes, search), `FinnhubStreamHub` (one shared WebSocket for live trades) and `PolygonClient` (chart history). Keys are never entered in the app: they come from the git-ignored `Config/Secrets.xcconfig` (copy `Secrets.example.xcconfig`), pass through `Config/App.xcconfig` and `Config/Info.plist` at build time, and `APIKeyProvisioner` copies them into `KeychainAPIKeyStore` at each launch (changed keys replaced, blank ones deleted). The store encrypts them with `DeviceBoundCipher`: AES-GCM with a Secure Enclave key on devices, a software key in the simulator. Keys remain readable in the built app's Info.plist, so don't distribute a build that contains them; a public release needs a server that holds the keys. Without a Finnhub key it serves `SampleMarketDataService` and reports `isLive == false`. Never put API keys in code. REST keys go in headers, never URLs; Finnhub's WebSocket is the exception, because it only accepts the key in the URL. Network types take an injected `HTTPClient` / `WebSocketConnecting`, so tests use `StubHTTPClient` and `FakeSocketConnector`.
- **Alerts** only fire while the app is open: `AlertMonitor` evaluates live ticks with the pure `AlertEvaluator` and records events in Activity. Firing while closed needs a push server.
- **Describe an alert**: the card on the Alerts tab (`DescribeAlertViewModel`) turns a sentence into a draft the user reviews before it's saved. `OnDeviceAlertInterpreter` (Apple's FoundationModels) only finds the stock and direction; `AlertPhraseReader` reads the amount, unit, frequency and end date in code, because the model gets those wrong. Keep that split, and try any prompt change on real sentences. It understands English only. The card hides on devices that can't run the model. "Before earnings" sets `PriceAlert.activeUntil` from Finnhub's earnings calendar; `AlertMonitor` turns ended alerts off.
- **Persistence**: `Services/Persistence/Records.swift` holds the `@Model` types and `AppSchema.models`; `ProfitKingApp` builds its container from `Schema(AppSchema.models)`. **Every new `@Model` type must be added to `AppSchema.models`.** Records stay inside `SwiftDataStore`; everything else uses the value types in `Domain/`, so a new persisted field goes in both the value type and its record's mappings. There is no migration plan and a container that fails to open is a `fatalError` at launch, so give new record properties a default value or make them optional. `SwiftDataStore` keeps a strong reference to its `ModelContainer`; a `ModelContext` alone does not, and fetching after the container is freed crashes.
- **Concurrency**: with main-actor default isolation, plain data types used from actors are marked `nonisolated` (see `Domain/`), as are static members inside actors.
- **DesignSystem** components all have Light, Dark and Large-text Previews wrapped in `PreviewSurface`. Fixed-size icon frames use `@ScaledMetric` seeded from a token so they grow with Dynamic Type. Fonts are system text styles; the design's Plus Jakarta Sans isn't bundled.
- `GlassTextField` and `GlassSearchField` placeholders are `LocalizedStringResource`, not `LocalizedStringKey`. A `LocalizedStringKey` is parsed as Markdown, which turns an email placeholder into a blue link.
- **Check UI in the simulator**: `make run`, then `xcrun simctl io "iPhone 17" screenshot <file>.png`. Debug builds have a demo launch (`App/DemoLaunch.swift`) that skips Log in with sample data: `SIMCTL_CHILD_PROFITKING_DEMO=1 xcrun simctl launch "iPhone 17" Rajendran-Eshwaran.ProfitKing`, plus `SIMCTL_CHILD_PROFITKING_TAB=alerts|activity|settings` or `SIMCTL_CHILD_PROFITKING_SCREEN=stock|search|signup|onboarding`. `SIMCTL_CHILD_PROFITKING_DESCRIBE="<sentence>"` (with `TAB=alerts`) submits a sentence to Describe an alert. The model fails in the iOS 26.0 simulator on newer macOS versions ("no underlying assets"); `SIMCTL_CHILD_PROFITKING_AI=sample` uses a fixed answer there. Switch appearance and text size with `xcrun simctl ui "iPhone 17" appearance dark` and `content_size accessibility-extra-large`.

## Project configuration to keep in mind

- **File-system synchronized groups** (`objectVersion = 77`): files you add under `ProfitKing/` join the target automatically. Don't edit `project.pbxproj` to register source files.
- **Default actor isolation is `MainActor`** (`SWIFT_DEFAULT_ACTOR_ISOLATION`), with `SWIFT_APPROACHABLE_CONCURRENCY` turned on. Types are main-actor isolated unless marked otherwise, so mark background work explicitly (`nonisolated`, `@concurrent`, or a custom actor).
- `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY` is on: every file must import the modules whose members it uses.
- Language mode is Swift 6 (`SWIFT_VERSION = 6.0`) for both targets, so data-race errors fail the build.
