public enum TodayModuleLayout {
    public static let calendarCellWidth: Double = 24
    public static let calendarRowHeight: Double = 16
    public static let calendarHeaderHeight: Double = 18
    public static let columnSpacing: Double = 18
    public static let headerHeight: Double = 24
    public static let maxVisibleEvents = 3
    public static let eventRowHeight: Double = 34
    public static let eventRowSpacing: Double = 4
    public static let eventTimeWidth: Double = 40
    public static let eventAccentWidth: Double = 3

    public static var calendarWidth: Double {
        calendarCellWidth * 7
    }

    /// Header, weekday row and the most weeks a month can span.
    public static var calendarHeight: Double {
        calendarHeaderHeight + 4 + calendarRowHeight * 7
    }

    public static var timelineHeight: Double {
        headerHeight + 8
            + eventRowHeight * Double(maxVisibleEvents)
            + eventRowSpacing * Double(maxVisibleEvents - 1)
    }

    public static func timelineWidth(expandedWidth: Double) -> Double {
        expandedWidth - NotchContentLayout.horizontalInset * 2 - calendarWidth - columnSpacing
    }
}
