import Foundation
import Observation

/// State for the Activity tab: alerts that fired, grouped by day.
@Observable
@MainActor
final class ActivityViewModel {
    /// Events from one calendar day.
    struct DaySection: Identifiable, Equatable {
        var id: Date { day }
        let day: Date
        let title: String
        let events: [AlertEvent]
    }

    private(set) var events: [AlertEvent] = []
    private(set) var errorMessage: String?

    private let activityStore: any ActivityStore
    private let calendar: Calendar
    private let now: () -> Date
    private let onOpenStock: (String) -> Void

    init(
        activityStore: any ActivityStore,
        calendar: Calendar = .current,
        now: @escaping () -> Date = { .now },
        onOpenStock: @escaping (String) -> Void
    ) {
        self.activityStore = activityStore
        self.calendar = calendar
        self.now = now
        self.onOpenStock = onOpenStock
    }

    var unreadCount: Int { events.filter { !$0.isRead }.count }
    var hasUnread: Bool { unreadCount > 0 }

    /// Newest day first; "Today", "Yesterday", then dates.
    var sections: [DaySection] {
        let grouped = Dictionary(grouping: events) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { day in
            DaySection(
                day: day,
                title: title(for: day),
                events: (grouped[day] ?? []).sorted { $0.date > $1.date }
            )
        }
    }

    func timeText(for event: AlertEvent) -> String {
        event.date.formatted(date: .omitted, time: .shortened)
    }

    func load() {
        events = (try? activityStore.events()) ?? []
    }

    func open(_ event: AlertEvent) {
        if !event.isRead {
            try? activityStore.markEventRead(id: event.id)
            if let index = events.firstIndex(where: { $0.id == event.id }) {
                events[index].isRead = true
            }
        }
        onOpenStock(event.symbol)
    }

    func markAllRead() {
        do {
            try activityStore.markAllEventsRead()
            for index in events.indices {
                events[index].isRead = true
            }
        } catch {
            errorMessage = String(localized: "Couldn't update activity. Try again.")
        }
    }

    private func title(for day: Date) -> String {
        if calendar.isDate(day, inSameDayAs: now()) { return String(localized: "Today") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now()),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}
