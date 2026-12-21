import Foundation

public struct CalendarEventPreview: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var calendarName: String
    public var startsAt: Date
    public var endsAt: Date
    public var isAllDay: Bool
    /// The calendar's own colour as `#RRGGBB`, when the source provides one.
    public var calendarColorHex: String?

    public init(
        id: UUID = UUID(),
        title: String,
        calendarName: String,
        startsAt: Date,
        endsAt: Date,
        isAllDay: Bool,
        calendarColorHex: String? = nil
    ) {
        self.id = id
        self.title = title.isEmpty ? ProductText.text(.untitledEvent) : title
        self.calendarName = calendarName
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.isAllDay = isAllDay
        self.calendarColorHex = calendarColorHex
    }

    public func timeRangeLabel(timeZone: TimeZone = .current) -> String {
        if isAllDay {
            return ProductText.text(.allDay)
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = timeZone
        return "\(formatter.string(from: startsAt))-\(formatter.string(from: endsAt))"
    }
}

public struct CalendarPreview: Codable, Equatable, Sendable {
    public var events: [CalendarEventPreview]

    public init(events: [CalendarEventPreview] = [], now: Date = Date(), limit: Int = 4) {
        self.events = events
            .filter { $0.endsAt >= now || $0.isAllDay }
            .sorted { lhs, rhs in
                if lhs.startsAt == rhs.startsAt {
                    return lhs.title < rhs.title
                }
                return lhs.startsAt < rhs.startsAt
            }
            .prefix(max(1, limit))
            .map { $0 }
    }
}
