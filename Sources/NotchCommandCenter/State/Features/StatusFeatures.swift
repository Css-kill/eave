import Foundation
import NotchCommandCenterCore
import Observation

/// Calendar and weather data shown by the Today module.
@MainActor
@Observable
final class TodayFeature {
    private(set) var calendar = CalendarPreview()
    private(set) var weather: WeatherSnapshot?
    private(set) var weatherDiagnostic: DiagnosticItem?
    /// The month the grid shows, as its first day.
    private(set) var displayedMonth = TodayFeature.monthStart(of: Date())
    /// The day picked in the grid; `nil` means today.
    private(set) var selectedDay: Date?
    /// Events of `displayedMonth`, once loaded.
    private(set) var monthEvents: [CalendarEventPreview] = []
    private(set) var monthEventsLoadedFor: Date?

    static func monthStart(of date: Date) -> Date {
        let calendar = Calendar.current
        return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    var isShowingToday: Bool {
        selectedDay.map { Calendar.current.isDateInToday($0) } ?? true
    }

    var isOnCurrentMonth: Bool {
        Calendar.current.isDate(displayedMonth, equalTo: Date(), toGranularity: .month)
    }

    /// Browsing months drops the picked day: its events belong to another month.
    func showMonth(offset: Int) {
        selectedDay = nil
        displayedMonth = Calendar.current.date(byAdding: .month, value: offset, to: displayedMonth) ?? displayedMonth
    }

    func select(day: Date) {
        selectedDay = Calendar.current.isDateInToday(day) ? nil : Calendar.current.startOfDay(for: day)
        displayedMonth = Self.monthStart(of: day)
    }

    func returnToToday() {
        selectedDay = nil
        displayedMonth = Self.monthStart(of: Date())
    }

    func updateMonthEvents(month: Date, events: [CalendarEventPreview]) {
        guard Calendar.current.isDate(month, equalTo: displayedMonth, toGranularity: .month) else { return }
        monthEvents = events
        monthEventsLoadedFor = displayedMonth
    }

    func updateCalendar(_ preview: CalendarPreview) {
        guard calendar != preview else { return }
        calendar = preview
    }

    func updateWeather(_ snapshot: WeatherSnapshot?, diagnostic: DiagnosticItem) {
        if weather != snapshot {
            weather = snapshot
        }
        if weatherDiagnostic != diagnostic {
            weatherDiagnostic = diagnostic
        }
    }
}

@MainActor
@Observable
final class StatsFeature {
    private(set) var snapshot: SystemStatsSnapshot = .empty
    /// Recent samples behind the history bars. Every sample is recorded, even
    /// one equal to the last, so the bars keep moving at the sampling rate.
    private(set) var history = StatsHistory()

    func update(_ snapshot: SystemStatsSnapshot) {
        history.record(snapshot)
        guard self.snapshot != snapshot else { return }
        self.snapshot = snapshot
    }
}

/// Health report shown in Settings, plus the Bluetooth status that feeds it.
@MainActor
@Observable
final class DiagnosticsFeature {
    private(set) var report = DiagnosticsReport()
    private(set) var bluetooth: BluetoothStatus = .unknown

    func update(_ report: DiagnosticsReport) {
        guard self.report != report else { return }
        self.report = report
    }

    func updateBluetooth(_ status: BluetoothStatus) {
        guard bluetooth != status else { return }
        bluetooth = status
    }

    func addOrReplace(_ item: DiagnosticItem) {
        var items = report.items.filter { $0.name != item.name }
        items.append(item)
        update(DiagnosticsReport(items: items))
    }
}
