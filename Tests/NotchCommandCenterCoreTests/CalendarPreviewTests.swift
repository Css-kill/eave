import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Calendar preview")
struct CalendarPreviewTests {
    @Test("keeps upcoming events sorted by start date")
    func keepsUpcomingEventsSortedByStartDate() {
        let now = Date(timeIntervalSince1970: 1_000)
        let past = CalendarEventPreview(
            title: "Past",
            calendarName: "Work",
            startsAt: now.addingTimeInterval(-120),
            endsAt: now.addingTimeInterval(-60),
            isAllDay: false
        )
        let later = CalendarEventPreview(
            title: "Later",
            calendarName: "Work",
            startsAt: now.addingTimeInterval(3_600),
            endsAt: now.addingTimeInterval(3_900),
            isAllDay: false
        )
        let soon = CalendarEventPreview(
            title: "Soon",
            calendarName: "Home",
            startsAt: now.addingTimeInterval(600),
            endsAt: now.addingTimeInterval(900),
            isAllDay: false
        )

        let preview = CalendarPreview(events: [past, later, soon], now: now, limit: 3)

        #expect(preview.events.map(\.title) == ["Soon", "Later"])
    }

    @Test("uses a concise time range label")
    func usesConciseTimeRangeLabel() {
        let event = CalendarEventPreview(
            title: "Review",
            calendarName: "Work",
            startsAt: Date(timeIntervalSince1970: 3_600),
            endsAt: Date(timeIntervalSince1970: 5_400),
            isAllDay: false
        )

        #expect(event.timeRangeLabel(timeZone: TimeZone(secondsFromGMT: 0)!) == "01:00-01:30")
    }
}
