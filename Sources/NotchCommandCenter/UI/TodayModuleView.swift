import NotchCommandCenterCore
import SwiftUI

struct TodayModuleView: View {
    let model: AppModel
    private let now = Date()
    @Environment(\.notchStage) private var stage

    /// Sized for six weeks so the grid keeps its size from month to month.
    private var calendarGrid: TodayModuleLayout.CalendarGrid {
        TodayModuleLayout.calendarGrid(
            contentHeight: Double(stage.contentHeight + Self.bottomInsetSaving),
            contentWidth: Double(stage.contentWidth)
        )
    }

    /// This page sits closer to the bottom edge than the shared inset.
    private static let bottomInsetSaving: CGFloat = 6

    private var today: TodayFeature { model.today }

    /// The day the right column shows: the picked one, or today.
    private var shownDay: Date { today.selectedDay ?? now }

    var body: some View {
        HStack(alignment: .top, spacing: CGFloat(TodayModuleLayout.columnSpacing)) {
            MonthCalendarView(
                grid: calendarGrid,
                month: today.displayedMonth,
                selectedDay: today.selectedDay,
                eventDays: CalendarDaySelection.daysWithEvents(in: today.displayedMonth, from: today.monthEvents),
                onShiftMonth: { offset in
                    withAnimation(NotchMotion.animation(.moduleSwitch)) {
                        model.showCalendarMonth(offset: offset)
                    }
                },
                onSelect: { day in
                    withAnimation(NotchMotion.animation(.hoverReveal)) {
                        model.selectCalendarDay(day)
                    }
                }
            )
            .frame(width: CGFloat(calendarGrid.width), alignment: .topLeading)

            Rectangle()
                .fill(NotchTheme.hairline)
                .frame(width: 1)
                .padding(.bottom, 4)

            VStack(alignment: .leading, spacing: 8) {
                header
                    .frame(height: CGFloat(TodayModuleLayout.headerHeight))
                schedule
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, NotchTheme.contentInset)
        .padding(.bottom, NotchTheme.contentBottomInset - Self.bottomInsetSaving)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            model.requestRefresh(.today)
            model.loadDisplayedCalendarMonth()
        }
        .onDisappear {
            model.returnCalendarToToday()
        }
    }

    // MARK: Header

    /// On a narrow panel the weather drops its description before the
    /// date gets cut.
    private var header: some View {
        ViewThatFits(in: .horizontal) {
            headerRow(showsWeatherText: true)
            headerRow(showsWeatherText: false)
        }
    }

    private func headerRow(showsWeatherText: Bool) -> some View {
        HStack(spacing: 10) {
            Text(TodayDatePresentation.dayHeading(for: shownDay))
                .font(.notchTitle)
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: showsWeatherText, vertical: false)
                .contentTransition(.opacity)

            Spacer(minLength: 8)

            if today.isShowingToday && today.isOnCurrentMonth {
                weatherLine(showsText: showsWeatherText)
            } else {
                Button {
                    withAnimation(NotchMotion.animation(.moduleSwitch)) {
                        model.returnCalendarToToday()
                    }
                } label: {
                    Label(L10n.text(.calendarBackToToday), systemImage: "arrow.uturn.backward")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FeatureID.today.tint)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(FeatureID.today.tint.opacity(0.16), in: Capsule(style: .continuous))
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(NotchPressStyle())
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func weatherLine(showsText: Bool) -> some View {
        if let snapshot = model.today.weather {
            HStack(spacing: 5) {
                Image(systemName: snapshot.description.systemImage)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 14, weight: .regular))

                Text("\(Int(snapshot.temperature.rounded()))°")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(NotchTheme.textPrimary)

                if showsText {
                    Text(snapshot.description.text)
                        .font(.notchControl)
                        .foregroundStyle(NotchTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            .help(snapshot.description.text)
            .fixedSize()
            .transition(.opacity)
            .animation(NotchMotion.animation(.dataUpdate), value: weatherSnapshotIdentity)
        } else {
            HStack(spacing: 5) {
                Image(systemName: weatherPresentation.systemImage)
                    .font(.system(size: 12, weight: .regular))
                Text(weatherPresentation.title)
                    .font(.notchCaption)
                    .lineLimit(1)
            }
            .foregroundStyle(NotchTheme.textTertiary)
            .help(model.today.weatherDiagnostic?.detail ?? weatherPresentation.title)
            .transition(.opacity)
        }
    }

    // MARK: Schedule

    @ViewBuilder
    private var schedule: some View {
        if PermissionCenter.calendarStatus != .granted {
            scheduleMessage(symbol: "calendar.badge.exclamationmark", text: L10n.text(.calendarAccessOff)) {
                Button(L10n.text(.grantAccess)) {
                    SystemSettingsLink.calendarPrivacy.open()
                }
                .buttonStyle(NotchPillButtonStyle(role: .primary, height: 24))
            }
        } else if let picked = today.selectedDay {
            let events = CalendarDaySelection.events(on: picked, from: today.monthEvents)
            if events.isEmpty {
                scheduleMessage(symbol: "calendar", text: L10n.text(.calendarNoEventsOnDay)) {
                    EmptyView()
                }
            } else {
                eventList(events, highlightsNext: false)
            }
        } else if today.calendar.events.isEmpty {
            scheduleMessage(symbol: "checkmark.circle", text: L10n.text(.noMoreEventsToday)) {
                EmptyView()
            }
        } else {
            eventList(today.calendar.events, highlightsNext: true)
        }
    }

    /// Up to three rows fit; the rest scroll.
    private func eventList(_ events: [CalendarEventPreview], highlightsNext: Bool) -> some View {
        ScrollView(.vertical) {
            VStack(spacing: CGFloat(TodayModuleLayout.eventRowSpacing)) {
                ForEach(Array(events.enumerated()), id: \.offset) { index, event in
                    eventRow(event, isNext: highlightsNext && index == 0)
                }
            }
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func scheduleMessage<Accessory: View>(
        symbol: String,
        text: String,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(FeatureID.today.tint)

            Text(text)
                .font(.notchBody)
                .foregroundStyle(NotchTheme.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.9)

            Spacer(minLength: 0)

            accessory()
                .fixedSize()
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(NotchTheme.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func eventRow(_ event: CalendarEventPreview, isNext: Bool) -> some View {
        HStack(spacing: 10) {
            Text(eventStartLabel(event))
                .font(.notchControl.monospacedDigit())
                .foregroundStyle(isNext ? NotchTheme.textPrimary : NotchTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(width: CGFloat(TodayModuleLayout.eventTimeWidth), alignment: .leading)

            Capsule(style: .continuous)
                .fill(calendarColor(for: event))
                .frame(width: CGFloat(TodayModuleLayout.eventAccentWidth), height: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.notchBody)
                    .foregroundStyle(NotchTheme.textPrimary)
                    .lineLimit(1)

                Text(eventSubtitle(event))
                    .font(.notchCaptionDigits)
                    .foregroundStyle(NotchTheme.textTertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isNext, let minutes = minutesUntilStart(of: event) {
                Text(L10n.text(.eventInMinutes, minutes))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(NotchTheme.textPrimary)
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(FeatureID.today.tint.opacity(0.28), in: Capsule(style: .continuous))
                    .fixedSize()
            }
        }
        .padding(.horizontal, 8)
        .frame(height: CGFloat(TodayModuleLayout.eventRowHeight))
        .background(
            isNext ? NotchTheme.fillHover : .clear,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    /// The event keeps the colour its calendar has in the Calendar app.
    private func calendarColor(for event: CalendarEventPreview) -> Color {
        guard let color = event.calendarColorHex.flatMap(PickedColor.init(hex:)) else {
            return NotchTheme.textTertiary
        }
        return Color(red: color.red, green: color.green, blue: color.blue)
    }

    private func eventStartLabel(_ event: CalendarEventPreview) -> String {
        event.isAllDay ? L10n.text(.allDay) : Formatters.eventTime(event.startsAt)
    }

    private func eventSubtitle(_ event: CalendarEventPreview) -> String {
        let calendarName = event.calendarName.isEmpty ? L10n.text(.calendarFallback) : event.calendarName
        guard !event.isAllDay else { return calendarName }
        let range = event.timeRangeLabel().replacingOccurrences(of: "-", with: "–")
        return "\(range)  \(calendarName)"
    }

    private func minutesUntilStart(of event: CalendarEventPreview) -> Int? {
        guard !event.isAllDay, event.startsAt > now else { return nil }
        let minutes = Int(event.startsAt.timeIntervalSince(now) / 60)
        return minutes > 0 && minutes < 60 ? minutes : nil
    }

    // MARK: Weather state

    private var weatherSnapshotIdentity: String {
        guard let snapshot = model.today.weather else { return "empty" }
        return "\(snapshot.description.text)-\(Int(snapshot.temperature.rounded()))"
    }

    private var weatherAuthorization: WeatherLocationAuthorization {
        switch PermissionCenter.locationStatus {
        case .granted:
            return .authorizedWhenInUse
        case .notGranted:
            return .denied
        }
    }

    private var weatherPresentation: WeatherEmptyStatePresentation {
        WeatherEmptyStateMessage.presentation(
            authorization: weatherAuthorization,
            diagnosticStatus: model.today.weatherDiagnostic?.status,
            diagnosticDetail: model.today.weatherDiagnostic?.detail
        )
    }
}

/// A month as a compact grid: today filled in the module colour, the picked
/// day outlined, days with events marked with a dot.
private struct MonthCalendarView: View {
    let grid: TodayModuleLayout.CalendarGrid
    let month: Date
    let selectedDay: Date?
    let eventDays: Set<Int>
    let onShiftMonth: (Int) -> Void
    let onSelect: (Date) -> Void

    var body: some View {
        let monthGrid = MonthGrid(month: month)
        let cellWidth = CGFloat(grid.cellWidth)
        let rowHeight = CGFloat(grid.rowHeight)

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Text(TodayDatePresentation.monthYearLabel(for: month))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FeatureID.today.tint)
                    .lineLimit(1)
                    .contentTransition(.opacity)

                Spacer(minLength: 4)

                monthButton("chevron.left", label: .back) { onShiftMonth(-1) }
                monthButton("chevron.right", label: .next) { onShiftMonth(1) }
            }
            .padding(.leading, 4)
            .frame(height: CGFloat(TodayModuleLayout.calendarHeaderHeight))
            .padding(.bottom, 4)

            HStack(spacing: 0) {
                ForEach(Array(monthGrid.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.system(size: CGFloat(grid.dayFontSize) - 1, weight: .medium))
                        .foregroundStyle(NotchTheme.textTertiary)
                        .frame(width: cellWidth, height: rowHeight)
                }
            }

            ForEach(Array(monthGrid.weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(Array(week.enumerated()), id: \.offset) { column, day in
                        dayCell(
                            day,
                            isToday: day != nil && day == monthGrid.today,
                            isWeekend: monthGrid.weekendColumns.contains(column)
                        )
                        .frame(width: cellWidth, height: rowHeight)
                    }
                }
            }
        }
    }

    private func monthButton(_ symbol: String, label: ProductTextKey, action: @escaping () -> Void) -> some View {
        NotchIconButton(
            symbol: symbol,
            accessibilityLabel: L10n.text(label),
            size: 18,
            symbolSize: 9,
            action: action
        )
    }

    private func date(for day: Int) -> Date? {
        var components = Calendar.current.dateComponents([.year, .month], from: month)
        components.day = day
        return Calendar.current.date(from: components)
    }

    private func isSelected(_ day: Int) -> Bool {
        guard let selectedDay, let date = date(for: day) else { return false }
        return Calendar.current.isDate(selectedDay, inSameDayAs: date)
    }

    @ViewBuilder
    private func dayCell(_ day: Int?, isToday: Bool, isWeekend: Bool) -> some View {
        if let day {
            let selected = isSelected(day)
            Button {
                if let date = date(for: day) {
                    onSelect(date)
                }
            } label: {
                Text("\(day)")
                    .font(.system(size: CGFloat(grid.dayFontSize), weight: isToday || selected ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(isToday ? Color.white : (isWeekend && !selected ? NotchTheme.textTertiary : NotchTheme.textPrimary))
                    .frame(width: CGFloat(grid.cellWidth) - 4, height: min(CGFloat(grid.rowHeight), 20))
                    .background {
                        if isToday {
                            Capsule(style: .continuous).fill(FeatureID.today.tint)
                        } else if selected {
                            Capsule(style: .continuous)
                                .fill(FeatureID.today.tint.opacity(0.22))
                                .overlay(Capsule(style: .continuous).strokeBorder(FeatureID.today.tint, lineWidth: 1))
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if eventDays.contains(day), !isToday {
                            Circle()
                                .fill(FeatureID.today.tint)
                                .frame(width: 3.5, height: 3.5)
                                .offset(x: 1, y: -1)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(NotchPressStyle())
            .accessibilityLabel(Text(date(for: day).map { TodayDatePresentation.dayHeading(for: $0) } ?? "\(day)"))
        } else {
            Color.clear
        }
    }
}
