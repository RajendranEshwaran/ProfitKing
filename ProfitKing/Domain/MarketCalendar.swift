import Foundation

/// US stock market hours: 9:30 AM to 4:00 PM Eastern, Monday to Friday.
///
/// Market holidays and early closes are not modelled yet.
nonisolated struct MarketCalendar: Sendable {
    private let calendar: Calendar
    private let openMinutes = 9 * 60 + 30
    private let closeMinutes = 16 * 60

    init() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        self.calendar = calendar
    }

    /// Whether the market is open at `date`.
    func isOpen(at date: Date) -> Bool {
        guard isTradingDay(date) else { return false }
        let minutes = minutesIntoDay(date)
        return minutes >= openMinutes && minutes < closeMinutes
    }

    /// The market's state at `date`, with the time it next opens or closes.
    func status(at date: Date) -> MarketStatus {
        let open = isOpen(at: date)
        return MarketStatus(isOpen: open, nextChange: open ? close(on: date) : nextOpen(after: date))
    }

    /// Whether two dates fall on the same trading day, in Eastern time.
    func isSameTradingDay(_ first: Date, _ second: Date) -> Bool {
        calendar.isDate(first, inSameDayAs: second)
    }

    /// Midnight Eastern at the start of a day written as "2027-02-23", or nil if it isn't a date.
    func startOfDay(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The day of `date` in Eastern time, as "2027-02-23".
    func dayText(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day())
    }

    /// The day of `date` in Eastern time, as "Feb 23".
    func shortDay(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(timeZone: calendar.timeZone).month(.abbreviated).day())
    }

    private func isTradingDay(_ date: Date) -> Bool {
        !calendar.isDateInWeekend(date)
    }

    private func minutesIntoDay(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private func time(_ minutes: Int, on date: Date) -> Date {
        let start = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .minute, value: minutes, to: start) ?? date
    }

    /// 4:00 PM Eastern on the day of `date`.
    func close(on date: Date) -> Date {
        time(closeMinutes, on: date)
    }

    private func nextOpen(after date: Date) -> Date {
        var day = date
        if isTradingDay(day) && minutesIntoDay(day) < openMinutes {
            return time(openMinutes, on: day)
        }
        for _ in 0..<7 {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            if isTradingDay(day) {
                return time(openMinutes, on: day)
            }
        }
        return time(openMinutes, on: day)
    }
}
