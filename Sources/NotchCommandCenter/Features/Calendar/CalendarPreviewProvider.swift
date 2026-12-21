import AppKit
@preconcurrency import EventKit
import Foundation
import NotchCommandCenterCore

final class CalendarPreviewProvider: @unchecked Sendable {
    private let store = EKEventStore()

    func refresh(
        requestAccessIfNeeded: Bool,
        completion: @escaping @MainActor (CalendarPreview, DiagnosticItem) -> Void
    ) {
        let status = EKEventStore.authorizationStatus(for: .event)

        switch status {
        case .fullAccess, .authorized:
            completeWithCurrentEvents(completion: completion)
        case .notDetermined:
            if requestAccessIfNeeded {
                requestAccess(completion: completion)
            } else {
                Task { @MainActor in
                    completion(
                        CalendarPreview(),
                        DiagnosticItem(
                            name: ProductText.text(.permissionCalendar),
                            status: .warning,
                            detail: ProductText.text(.diagnosticCalendarPermissionDenied)
                        )
                    )
                }
            }
        case .writeOnly, .denied, .restricted:
            Task { @MainActor in
                    completion(
                        CalendarPreview(),
                        DiagnosticItem(
                            name: ProductText.text(.permissionCalendar),
                            status: .warning,
                            detail: ProductText.text(.diagnosticCalendarPermissionDenied)
                        )
                    )
            }
        @unknown default:
            Task { @MainActor in
                    completion(
                        CalendarPreview(),
                        DiagnosticItem(
                            name: ProductText.text(.permissionCalendar),
                            status: .warning,
                            detail: ProductText.text(.permissionNotGranted)
                        )
                    )
            }
        }
    }

    private func requestAccess(completion: @escaping @MainActor (CalendarPreview, DiagnosticItem) -> Void) {
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { [weak self] granted, error in
                self?.handleAccessResult(granted: granted, error: error, completion: completion)
            }
        } else {
            store.requestAccess(to: .event) { [weak self] granted, error in
                self?.handleAccessResult(granted: granted, error: error, completion: completion)
            }
        }
    }

    private func handleAccessResult(
        granted: Bool,
        error: Error?,
        completion: @escaping @MainActor (CalendarPreview, DiagnosticItem) -> Void
    ) {
        if granted {
            completeWithCurrentEvents(completion: completion)
        } else {
            let detail = error?.localizedDescription ?? "Calendar permission was declined"
            Task { @MainActor in
                completion(CalendarPreview(), DiagnosticItem(name: ProductText.text(.permissionCalendar), status: .warning, detail: detail))
            }
        }
    }

    private static func hexColor(of calendar: EKCalendar?) -> String? {
        guard
            let cgColor = calendar?.cgColor,
            let color = NSColor(cgColor: cgColor)?.usingColorSpace(.sRGB)
        else { return nil }
        return PickedColor(
            red: Double(color.redComponent),
            green: Double(color.greenComponent),
            blue: Double(color.blueComponent)
        ).hex
    }

    /// Every event in the month containing `month`; empty without access.
    func events(inMonth month: Date, completion: @escaping @MainActor (Date, [CalendarEventPreview]) -> Void) {
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess || status == .authorized,
              let interval = Calendar.current.dateInterval(of: .month, for: month)
        else {
            Task { @MainActor in completion(month, []) }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [store] in
            let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: nil)
            let events = store.events(matching: predicate).map { event in
                CalendarEventPreview(
                    title: event.title,
                    calendarName: event.calendar.title,
                    startsAt: event.startDate,
                    endsAt: event.endDate,
                    isAllDay: event.isAllDay,
                    calendarColorHex: Self.hexColor(of: event.calendar)
                )
            }
            Task { @MainActor in completion(interval.start, events) }
        }
    }

    private func completeWithCurrentEvents(completion: @escaping @MainActor (CalendarPreview, DiagnosticItem) -> Void) {
        let now = Date()
        let end = Calendar.current.date(byAdding: .hour, value: 12, to: now) ?? now.addingTimeInterval(43_200)
        let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-300), end: end, calendars: nil)
        let events = store.events(matching: predicate).map { event in
            CalendarEventPreview(
                title: event.title,
                calendarName: event.calendar.title,
                startsAt: event.startDate,
                endsAt: event.endDate,
                isAllDay: event.isAllDay,
                calendarColorHex: Self.hexColor(of: event.calendar)
            )
        }
        let preview = CalendarPreview(events: events, now: now, limit: 4)
        Task { @MainActor in
            completion(
                preview,
                DiagnosticItem(
                    name: ProductText.text(.permissionCalendar),
                    status: .ok,
                    detail: ProductText.text(.diagnosticUpcomingEvents, preview.events.count)
                )
            )
        }
    }
}
