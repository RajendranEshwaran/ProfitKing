import Foundation
import Testing
@testable import ProfitKing

struct MarketCalendarTests {
    private let market = MarketCalendar()

    @Test func openDuringRegularHoursOnWeekdays() {
        #expect(market.isOpen(at: Fixtures.newYork(hour: 9, minute: 30)))
        #expect(market.isOpen(at: Fixtures.newYork(hour: 15, minute: 59)))
    }

    @Test func closedBeforeOpenAfterCloseAndOnWeekends() {
        #expect(!market.isOpen(at: Fixtures.newYork(hour: 9, minute: 29)))
        #expect(!market.isOpen(at: Fixtures.newYork(hour: 16)))
        #expect(!market.isOpen(at: Fixtures.newYork(hour: 12, weekday: 17)))
    }

    @Test func statusGivesTheNextChange() {
        let open = market.status(at: Fixtures.newYork(hour: 11))
        #expect(open.isOpen)
        #expect(open.nextChange == Fixtures.newYork(hour: 16))

        let weekend = market.status(at: Fixtures.newYork(hour: 11, weekday: 17))
        #expect(!weekend.isOpen)
        #expect(weekend.nextChange == Fixtures.newYork(hour: 9, minute: 30, weekday: 19))
    }
}

struct AlertEvaluatorTests {
    private let evaluator = AlertEvaluator()
    private let midday = Fixtures.newYork(hour: 12)

    @Test func aboveFiresAtOrOverTarget() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 145)
        #expect(evaluator.shouldTrigger(alert, previousPrice: 144, price: 145, previousClose: 140, at: midday))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: 144, price: 144.99, previousClose: 140, at: midday))
    }

    @Test func belowFiresAtOrUnderTarget() {
        let alert = PriceAlert(symbol: "TSLA", condition: .below, value: 300)
        #expect(evaluator.shouldTrigger(alert, previousPrice: 301, price: 299, previousClose: 310, at: midday))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: 301, price: 300.5, previousClose: 310, at: midday))
    }

    @Test func percentMoveFiresEitherWay() {
        let alert = PriceAlert(symbol: "AAPL", condition: .percentMove, value: 3)
        #expect(evaluator.shouldTrigger(alert, previousPrice: nil, price: 103, previousClose: 100, at: midday))
        #expect(evaluator.shouldTrigger(alert, previousPrice: nil, price: 97, previousClose: 100, at: midday))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: nil, price: 102, previousClose: 100, at: midday))
    }

    @Test func marketHoursOnlyIgnoresAfterHours() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 1)
        let evening = Fixtures.newYork(hour: 18)
        #expect(!evaluator.shouldTrigger(alert, previousPrice: nil, price: 5, previousClose: 1, at: evening))

        var anyTime = alert
        anyTime.marketHoursOnly = false
        #expect(evaluator.shouldTrigger(anyTime, previousPrice: nil, price: 5, previousClose: 1, at: evening))
    }

    @Test func oncePerDayWaitsForTheNextTradingDay() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 1, lastTriggeredAt: Fixtures.newYork(hour: 10))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: nil, price: 5, previousClose: 1, at: midday))
        let nextDay = Fixtures.newYork(hour: 12, weekday: 15)
        #expect(evaluator.shouldTrigger(alert, previousPrice: nil, price: 5, previousClose: 1, at: nextDay))
    }

    @Test func everyCrossingFiresOnlyWhenEnteringTheCondition() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 100, repeatRule: .everyCrossing)
        #expect(evaluator.shouldTrigger(alert, previousPrice: 99, price: 101, previousClose: 95, at: midday))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: 101, price: 102, previousClose: 95, at: midday))
        #expect(!evaluator.shouldTrigger(alert, previousPrice: nil, price: 102, previousClose: 95, at: midday))
    }

    @Test func pausedAlertsNeverFire() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 1, isEnabled: false)
        #expect(!evaluator.shouldTrigger(alert, previousPrice: nil, price: 5, previousClose: 1, at: midday))
    }

    @Test func onceTurnsTheAlertOffAfterFiring() {
        let alert = PriceAlert(symbol: "NVDA", condition: .above, value: 1, repeatRule: .once)
        let fired = evaluator.applyingTrigger(to: alert, at: midday)
        #expect(!fired.isEnabled)
        #expect(fired.lastTriggeredAt == midday)
        #expect(evaluator.applyingTrigger(to: PriceAlert(symbol: "X", condition: .above, value: 1), at: midday).isEnabled)
    }

    @Test func quietHoursWrapPastMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        let local = AlertEvaluator(localCalendar: calendar)
        var preferences = UserPreferences()
        preferences.muteOnWeekends = false

        #expect(local.isMuted(at: Fixtures.newYork(hour: 22), preferences: preferences))
        #expect(local.isMuted(at: Fixtures.newYork(hour: 6, minute: 59), preferences: preferences))
        #expect(!local.isMuted(at: Fixtures.newYork(hour: 7), preferences: preferences))

        preferences.quietHoursEnabled = false
        #expect(!local.isMuted(at: Fixtures.newYork(hour: 22), preferences: preferences))
    }

    @Test func weekendMuting() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        let local = AlertEvaluator(localCalendar: calendar)
        var preferences = UserPreferences()
        preferences.quietHoursEnabled = false

        #expect(local.isMuted(at: Fixtures.newYork(hour: 12, weekday: 17), preferences: preferences))
        preferences.muteOnWeekends = false
        #expect(!local.isMuted(at: Fixtures.newYork(hour: 12, weekday: 17), preferences: preferences))
    }
}

struct DomainModelTests {
    @Test func distanceToTrigger() {
        let above = PriceAlert(symbol: "N", condition: .above, value: 110)
        #expect(abs(above.distancePercent(price: 100, previousClose: 100) - 10) < 0.0001)
        #expect(above.distancePercent(price: 120, previousClose: 100) == 0)

        let move = PriceAlert(symbol: "N", condition: .percentMove, value: 5)
        #expect(abs(move.distancePercent(price: 102, previousClose: 100) - 3) < 0.0001)
    }

    @Test func recentSearchesAreUniqueNewestFirstAndCapped() {
        var preferences = UserPreferences()
        for symbol in ["A", "B", "C", "D", "E", "F", "G"] {
            preferences.recordSearch(symbol)
        }
        preferences.recordSearch("D")
        #expect(preferences.recentSearches == ["D", "G", "F", "E", "C", "B"])
    }

    @Test func quoteUpdateWidensRange() {
        let quote = Fixtures.quote("N", price: 100, previousClose: 98)
        let higher = quote.updating(price: 130, at: .now)
        #expect(higher.high == 130)
        #expect(higher.fiftyTwoWeekHigh >= 130)
        let lower = quote.updating(price: 90, at: .now)
        #expect(lower.low == 90)
    }

    @Test(arguments: [
        ("", PasswordStrength.empty),
        ("short1!", .weak),
        ("abcdefgh", .weak),
        ("abcdefg1", .fair),
        ("Abcdefg1", .good),
        ("Abcdefg1!", .strong),
    ])
    func passwordStrength(password: String, expected: PasswordStrength) {
        #expect(PasswordStrength.evaluate(password) == expected)
    }

    @Test func priceFormatting() {
        #expect(PriceFormat.price(1234.5) == "$1,234.50")
        #expect(PriceFormat.percent(3.42).hasPrefix("+"))
        #expect(PriceFormat.percent(-1.2).hasPrefix("−"))
    }
}
