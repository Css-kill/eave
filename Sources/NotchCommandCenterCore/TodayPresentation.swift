import Foundation

public enum TodayDatePresentation {
    public static func weekdayLabel(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        formatter.dateFormat = "EEE"
        let label = formatter.string(from: date)
        return language == .english ? label.uppercased() : label
    }

    public static func monthDayLabel(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        switch language {
        case .english:
            formatter.dateFormat = "MMM d"
        case .simplifiedChinese:
            formatter.dateFormat = "M月d日"
        }
        return formatter.string(from: date)
    }

    /// The month on its own, for layouts that set the day as a large numeral.
    public static func monthLabel(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        formatter.dateFormat = language == .simplifiedChinese ? "M月" : "MMM"
        return formatter.string(from: date)
    }

    public static func dayLabel(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        formatter.dateFormat = "d"
        return formatter.string(from: date)
    }

    /// Header for the month grid, e.g. "2026年12月" or "December 2026".
    public static func monthYearLabel(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        formatter.dateFormat = language == .simplifiedChinese ? "yyyy年M月" : "MMMM yyyy"
        return formatter.string(from: date)
    }

    /// Full heading for the day, e.g. "12月10日 周四" or "Thursday, Dec 10".
    public static func dayHeading(
        for date: Date,
        language: ProductLanguage = .current,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = dateFormatter(language: language, timeZone: timeZone)
        formatter.dateFormat = language == .simplifiedChinese ? "M月d日 EEEE" : "EEEE, MMM d"
        return formatter.string(from: date)
    }

    private static func dateFormatter(language: ProductLanguage, timeZone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language == .simplifiedChinese ? "zh_Hans_CN" : "en_US_POSIX")
        formatter.timeZone = timeZone
        return formatter
    }
}


/// The days of one month laid out in week rows for a small calendar grid.
public struct MonthGrid: Equatable, Sendable {
    /// Day numbers by row; `nil` marks a cell that belongs to another month.
    public var weeks: [[Int?]]
    /// Short weekday symbols in display order, starting with the calendar's first weekday.
    public var weekdaySymbols: [String]
    /// Column indexes (0-based, in display order) that fall on a weekend.
    public var weekendColumns: Set<Int>
    /// Today's day number when today falls in this month.
    public var today: Int?

    public init(
        month: Date,
        today: Date = Date(),
        calendar: Calendar = .current,
        language: ProductLanguage = .current
    ) {
        var calendar = calendar
        calendar.locale = Locale(identifier: language == .simplifiedChinese ? "zh_Hans_CN" : "en_US_POSIX")

        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let firstWeekday = calendar.firstWeekday
        let startWeekday = calendar.component(.weekday, from: monthStart)
        let leadingBlanks = (startWeekday - firstWeekday + 7) % 7

        var cells: [Int?] = Array(repeating: nil, count: leadingBlanks) + (1...dayCount).map { Optional($0) }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }

        let symbols = language == .simplifiedChinese
            ? ["日", "一", "二", "三", "四", "五", "六"]
            : calendar.veryShortWeekdaySymbols
        let order = (0..<7).map { (firstWeekday - 1 + $0) % 7 }

        self.weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }
        self.weekdaySymbols = order.map { symbols[$0] }
        // Calendar weekdays are 1 = Sunday ... 7 = Saturday.
        self.weekendColumns = Set(order.enumerated().compactMap { column, weekdayIndex in
            weekdayIndex == 0 || weekdayIndex == 6 ? column : nil
        })
        self.today = calendar.isDate(today, equalTo: monthStart, toGranularity: .month)
            ? calendar.component(.day, from: today)
            : nil
    }
}

/// Picks one day's events out of a month of events.
public enum CalendarDaySelection {
    /// Events that touch `day`, all-day ones first, then by start time.
    public static func events(
        on day: Date,
        from events: [CalendarEventPreview],
        calendar: Calendar = .current
    ) -> [CalendarEventPreview] {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return events
            .filter { $0.startsAt < end && $0.endsAt > start || ($0.isAllDay && calendar.isDate($0.startsAt, inSameDayAs: start)) }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                if lhs.startsAt != rhs.startsAt { return lhs.startsAt < rhs.startsAt }
                return lhs.title < rhs.title
            }
    }

    /// Day numbers in `month` that have at least one event, for the grid dots.
    public static func daysWithEvents(
        in month: Date,
        from events: [CalendarEventPreview],
        calendar: Calendar = .current
    ) -> Set<Int> {
        guard
            let interval = calendar.dateInterval(of: .month, for: month)
        else { return [] }
        var days = Set<Int>()
        for event in events {
            var cursor = max(calendar.startOfDay(for: event.startsAt), interval.start)
            let last = min(event.endsAt, interval.end)
            repeat {
                guard cursor < interval.end else { break }
                days.insert(calendar.component(.day, from: cursor))
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            } while cursor < last
        }
        return days
    }
}
