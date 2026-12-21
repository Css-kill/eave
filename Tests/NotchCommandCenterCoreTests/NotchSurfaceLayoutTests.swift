import Foundation
import Testing
@testable import NotchCommandCenterCore

@Suite("Notch surface layout")
struct NotchSurfaceLayoutTests {
    private let geometry = NotchGeometry(hasNotch: true, notchWidth: 214, notchHeight: 32)
    private let dimensions = NotchDimensions(
        closedWidth: 210,
        closedHeight: 34,
        expandedWidth: 560,
        expandedHeight: 230,
        topOffset: 0,
        wingWidth: 64
    )

    @Test("closed wings follow the wing width setting while showing an activity")
    func closedWingsFollowTheWingWidthSetting() {
        var wide = dimensions
        wide.wingWidth = 100
        var narrow = dimensions
        narrow.wingWidth = 48

        #expect(NotchSurfaceLayout.closedWingWidth(dimensions: wide, activity: .timer(remaining: 90)) == 100)
        #expect(NotchSurfaceLayout.closedWingWidth(dimensions: narrow, activity: .timer(remaining: 90)) == 48)
        #expect(NotchSurfaceLayout.closedWingWidth(dimensions: wide, activity: .idle) == NotchSurfaceLayout.idleWingWidth)
        #expect(
            NotchSurfaceLayout.size(for: .closed, dimensions: wide, geometry: geometry, closedActivity: .timer(remaining: 90))
                == NotchSurfaceSize(width: 414, height: 32)
        )
    }

    @Test("notification wings keep their width whatever the wing setting")
    func notificationWingsKeepTheirWidth() {
        var wide = dimensions
        wide.wingWidth = 120

        #expect(NotchSurfaceLayout.transientEventWingWidth(dimensions: dimensions, kind: nil) == 130)
        #expect(NotchSurfaceLayout.transientEventWingWidth(dimensions: wide, kind: nil) == 130)
    }

    @Test("idle closed state keeps only narrow hover wings around the physical notch")
    func idleClosedStateKeepsOnlyNarrowHoverWingsAroundPhysicalNotch() {
        let size = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle
        )

        #expect(size == NotchSurfaceSize(width: 238, height: 32))
    }

    @Test("active closed state keeps content close to the physical notch")
    func activeClosedStateKeepsContentCloseToThePhysicalNotch() {
        let size = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .timer(remaining: 90)
        )

        #expect(NotchSurfaceLayout.closedWingWidth(dimensions: dimensions, activity: .idle) == 12)
        #expect(NotchSurfaceLayout.closedWingWidth(dimensions: dimensions, activity: .timer(remaining: 90)) == 64)
        #expect(size == NotchSurfaceSize(width: 342, height: 32))
    }

    @Test("media closed state stays flush with the notch")
    func mediaClosedStateStaysFlushWithTheNotch() {
        let track = MediaTrack(
            title: "Track",
            artist: "Artist",
            album: "",
            duration: 120,
            position: 30,
            playbackState: .playing,
            sourceName: "Music"
        )
        let notched = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .media(track)
        )
        let fallback = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: .fallback,
            closedActivity: .media(track)
        )

        #expect(notched == NotchSurfaceSize(width: 342, height: 32))
        #expect(notched.height == geometry.notchHeight)
        #expect(fallback == NotchSurfaceSize(width: 328, height: 34))
    }

    @Test("media without progress keeps the closed state flush with the notch")
    func mediaWithoutProgressKeepsClosedStateFlushWithNotch() {
        let track = MediaTrack(
            title: "Live",
            artist: "Artist",
            album: "",
            duration: 0,
            position: 0,
            playbackState: .playing,
            sourceName: "Music"
        )
        let size = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .media(track)
        )

        #expect(size == NotchSurfaceSize(width: 342, height: 32))
    }

    @Test("fallback display uses virtual notch width and configured closed height")
    func fallbackDisplayUsesVirtualNotchWidthAndConfiguredClosedHeight() {
        let size = NotchSurfaceLayout.size(
            for: .closed,
            dimensions: dimensions,
            geometry: .fallback,
            closedActivity: .idle
        )

        #expect(size == NotchSurfaceSize(width: 224, height: 34))
    }

    @Test("transient event state uses wider HUD wings")
    func transientEventStateUsesWiderHUDWings() {
        let size = NotchSurfaceLayout.size(
            for: .transientEvent,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle
        )

        #expect(size == NotchSurfaceSize(width: 474, height: 32))
    }

    @Test("bluetooth transient event stays in the closed notch band")
    func bluetoothTransientEventStaysInClosedNotchBand() {
        let event = TransientEvent.bluetoothDevice(
            name: "Bose Revolve+ II SoundLink",
            connected: true,
            batteryLevel: nil
        )
        let size = NotchSurfaceLayout.size(
            for: .transientEvent,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            transientEventKind: event.kind
        )

        #expect(NotchSurfaceLayout.transientEventWingWidth(dimensions: dimensions, kind: event.kind) == 96)
        #expect(size == NotchSurfaceSize(width: 406, height: 32))
    }

    @Test("volume transient event stays in the closed notch band")
    func volumeTransientEventStaysInClosedNotchBand() {
        let event = TransientEvent.volume(level: 0.5, muted: false)
        let size = NotchSurfaceLayout.size(
            for: .transientEvent,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            transientEventKind: event.kind
        )

        #expect(NotchSurfaceLayout.transientEventWingWidth(dimensions: dimensions, kind: event.kind) == 96)
        #expect(size == NotchSurfaceSize(width: 406, height: 32))
    }

    @Test("hover preview grows active wings and adds one row under the band")
    func hoverPreviewGrowsActiveWingsAndAddsOneRowUnderTheBand() {
        let size = NotchSurfaceLayout.size(
            for: .hoverPreview,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .timer(remaining: 90)
        )

        #expect(size == NotchSurfaceSize(width: 414, height: 82))
        #expect(size.height == geometry.notchHeight + NotchSurfaceLayout.hoverPreviewRowHeight)
    }

    @Test("expanded states use configured dimensions")
    func expandedStatesUseConfiguredDimensions() {
        let open = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle
        )
        let pinned = NotchSurfaceLayout.size(
            for: .pinned,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle
        )

        #expect(open == NotchSurfaceSize(width: 560, height: 230))
        #expect(pinned == open)
    }

    @Test("expanded modules share one stable surface height")
    func expandedModulesShareOneStableSurfaceHeight() {
        let stats = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .stats
        )
        let media = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .media
        )
        let timer = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .timer
        )
        let today = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .today
        )
        let fileShelf = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .fileShelf
        )
        let colorPicker = NotchSurfaceLayout.size(
            for: .open,
            dimensions: dimensions,
            geometry: geometry,
            closedActivity: .idle,
            selectedModule: .colorPicker
        )

        #expect(stats == NotchSurfaceSize(width: 560, height: 230))
        #expect(timer == stats)
        #expect(today == stats)
        #expect(fileShelf == stats)
        #expect(media == stats)
        #expect(colorPicker == stats)
    }

    @Test("expanded modules share one content stage")
    func expandedModulesShareOneContentStage() {
        let heights = FeatureID.allCases.map(NotchSurfaceLayout.expandedContentHeight(for:))

        #expect(Set(heights) == [156])
        #expect(
            NotchSurfaceLayout.expandedContentStageHeight(
                dimensions: dimensions,
                geometry: geometry
            ) == 156
        )
    }

    @Test("module content fits the shared stage on a notched display")
    func moduleContentFitsTheSharedStageOnANotchedDisplay() {
        let contentHeight = NotchContentLayout.contentHeight(
            stageHeight: NotchSurfaceLayout.expandedContentStageHeight(dimensions: dimensions, geometry: geometry)
        )

        #expect(contentHeight == 142)
        #expect(MediaControlLayout.artworkMaxSize >= contentHeight)
        #expect(TodayModuleLayout.timelineHeight <= contentHeight)
        #expect(TimerModuleLayout.requiredContentHeight <= contentHeight)
        #expect(FileShelfModuleLayout.requiredContentHeight <= contentHeight)
        #expect(StatsModuleLayout.historyHeight + StatsModuleLayout.footerHeight < contentHeight)
    }

    @Test("media controls leave readable room for track metadata")
    func mediaControlsLeaveReadableRoomForTrackMetadata() {
        #expect(MediaControlLayout.primaryButtonSize > MediaControlLayout.transportButtonSize)
        #expect(MediaControlLayout.transportButtonSize >= 28)
        #expect(MediaControlLayout.metadataWidth(expandedWidth: dimensions.expandedWidth) >= 230)
    }

    @Test("stats history bars fit a column when four metrics are shown")
    func statsHistoryBarsFitAColumnWhenFourMetricsAreShown() {
        let column = StatsModuleLayout.columnWidth(expandedWidth: dimensions.expandedWidth, count: 4)

        #expect(StatsModuleLayout.historyWidth + StatsModuleLayout.columnPadding * 2 <= column)
    }

    @Test("stats history keeps the newest samples and clamps them")
    func statsHistoryKeepsTheNewestSamplesAndClampsThem() {
        var history = StatsHistory()
        for index in 0..<(StatsHistory.capacity + 6) {
            var snapshot = SystemStatsSnapshot.empty
            snapshot.cpuUsage = Double(index) / 100
            snapshot.memoryUsage = 2
            snapshot.cpuTemperature = index == 0 ? nil : 50
            history.record(snapshot)
        }

        #expect(history.cpu.count == StatsHistory.capacity)
        #expect(history.cpu.first == 0.06)
        #expect(history.cpu.last == Double(StatsHistory.capacity + 5) / 100)
        #expect(history.memory.allSatisfy { $0 == 1 })
        #expect(history.temperature.last == 0.5)
        #expect(history.gpu.isEmpty)
    }

    @Test("timer slider picks a scale and maps positions to minutes")
    func timerSliderPicksAScaleAndMapsPositions() {
        #expect(TimerModuleLayout.rulerScale(for: 25) == 60)
        #expect(TimerModuleLayout.rulerScale(for: 55) == 60)
        #expect(TimerModuleLayout.rulerScale(for: 60) == 120)
        #expect(TimerModuleLayout.rulerScale(for: 170) == 180)

        let width = 500.0
        let inset = TimerModuleLayout.rulerInset
        #expect(TimerModuleLayout.rulerMinutes(atX: inset, width: width, scale: 60) == 1)
        #expect(TimerModuleLayout.rulerMinutes(atX: width - inset, width: width, scale: 60) == 60)
        #expect(TimerModuleLayout.rulerMinutes(atX: width / 2, width: width, scale: 120) == 60)
        #expect(TimerModuleLayout.rulerX(for: 30, width: width, scale: 60) == width / 2)

        // Ticks stay at least 5pt apart on the narrowest surface.
        let available = dimensions.expandedWidth - NotchContentLayout.horizontalInset * 2 - inset * 2
        for scale in TimerModuleLayout.rulerScales {
            let minor = TimerModuleLayout.rulerSteps(scale: scale).minor
            #expect(available / Double(scale) * Double(minor) >= 5)
        }
    }

    @Test("file shelf shows several cards before scrolling")
    func fileShelfShowsSeveralCardsBeforeScrolling() {
        let available = dimensions.expandedWidth - NotchContentLayout.horizontalInset * 2
        let fourCards = FileShelfModuleLayout.cardWidth * 4 + FileShelfModuleLayout.cardSpacing * 3

        #expect(fourCards <= available)
        #expect(FileShelfModuleLayout.iconSize < FileShelfModuleLayout.cardWidth)
    }

    @Test("clipboard shows a page of rows without scrolling")
    func clipboardShowsAPageOfRowsWithoutScrolling() {
        #expect(ClipboardRowLayout.leadingTileSize < ClipboardRowLayout.rowHeight)
    }

    @Test("clipboard search ignores case and keeps pinned entries on clear")
    func clipboardSearchIgnoresCaseAndKeepsPinnedEntriesOnClear() {
        var history = ClipboardHistory(limit: 10)
        history.record("Hello World")
        history.record("https://example.com")
        history.record("git status")
        #expect(history.entries(matching: "hello").map(\.text) == ["Hello World"])
        #expect(history.entries(matching: "  ").count == 3)

        let pinned = history.entries.first { $0.text == "git status" }!.id
        history.togglePin(pinned)
        history.clearUnpinned()
        #expect(history.entries.map(\.id) == [pinned])
    }

    @Test("recorded shortcuts need a real modifier and round-trip through settings")
    func recordedShortcutsNeedARealModifierAndRoundTripThroughSettings() throws {
        #expect(ShortcutMapping.recorded(keyName: "V", modifiers: [.shift]) == nil)
        #expect(ShortcutMapping.recorded(keyName: "Escape", modifiers: [.command]) == nil)
        let mapping = try #require(ShortcutMapping.recorded(keyName: "V", modifiers: [.command, .option]))
        #expect(mapping.displayName == "⌥⌘V")
        #expect(ShortcutKeyCatalog.keyName(for: 9) == "V")
        #expect(ShortcutKeyCatalog.keyName(for: 49) == "Space")

        var settings = AppSettings.default
        settings.clipboardSidebarShortcut = nil
        let decoded = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.clipboardSidebarShortcut == nil)
        #expect(decoded.clipboardGroupShortcut == .optionCommand0)
        settings.clipboardGroupShortcut = nil
        #expect(try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings)).clipboardGroupShortcut == nil)

        let legacy = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(legacy.clipboardSidebarShortcut == .optionCommandV)
        #expect(legacy.clipboardSidebarAutoHide)
    }

    @Test("month grid starts on the right weekday and pads whole weeks")
    func monthGridStartsOnTheRightWeekdayAndPadsWholeWeeks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10))!
        let grid = MonthGrid(month: date, today: date, calendar: calendar, language: .english)

        // 1 December 2026 is a Tuesday; with Monday first it sits in column 1.
        #expect(grid.weeks.first == [nil, 1, 2, 3, 4, 5, 6])
        #expect(grid.weeks.allSatisfy { $0.count == 7 })
        #expect(grid.weeks.flatMap { $0 }.compactMap { $0 }.count == 31)
        #expect(grid.weekendColumns == [5, 6])
        #expect(grid.today == 10)

        let november = calendar.date(from: DateComponents(year: 2026, month: 11, day: 3))!
        #expect(MonthGrid(month: november, today: date, calendar: calendar, language: .english).today == nil)
    }

    @Test("a picked day lists only its own events, all-day first")
    func aPickedDayListsOnlyItsOwnEventsAllDayFirst() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func at(_ day: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
        }
        let events = [
            CalendarEventPreview(title: "Review", calendarName: "Work", startsAt: at(12, 10), endsAt: at(12, 11), isAllDay: false),
            CalendarEventPreview(title: "Trip", calendarName: "Home", startsAt: at(12, 0), endsAt: at(14, 0), isAllDay: true),
            CalendarEventPreview(title: "Other", calendarName: "Work", startsAt: at(15, 9), endsAt: at(15, 10), isAllDay: false)
        ]
        let picked = CalendarDaySelection.events(on: at(12, 8), from: events, calendar: calendar)
        #expect(picked.map(\.title) == ["Trip", "Review"])
        #expect(CalendarDaySelection.daysWithEvents(in: at(1, 0), from: events, calendar: calendar) == [12, 13, 15])
    }

    @Test("today timeline leaves the date column narrower than the events")
    func todayTimelineLeavesTheDateColumnNarrowerThanTheEvents() {
        #expect(TodayModuleLayout.calendarWidth < TodayModuleLayout.timelineWidth(expandedWidth: dimensions.expandedWidth))
        #expect(TodayModuleLayout.calendarHeight <= 142)
        #expect(TodayModuleLayout.maxVisibleEvents == 3)
    }

    @Test("fallback displays use a larger shared content stage")
    func fallbackDisplaysUseLargerSharedContentStage() {
        let height = NotchSurfaceLayout.expandedHeight(
            dimensions: dimensions,
            geometry: .fallback,
            module: .stats
        )

        #expect(height == dimensions.expandedHeight)
        #expect(
            NotchSurfaceLayout.expandedContentStageHeight(
                dimensions: dimensions,
                geometry: .fallback
            ) == 182
        )
    }

    @Test("notched displays anchor expanded surfaces to the screen top")
    func notchedDisplaysAnchorExpandedSurfacesToTheScreenTop() {
        let placement = NotchSurfaceLayout.placement(
            geometry: geometry,
            screenMaxY: 982,
            visibleFrameMaxY: 944
        )

        #expect(placement.topBoundary == 982)
        #expect(placement.isAnchoredToScreenTop)
    }

    @Test("fallback displays overlay the menu bar")
    func fallbackDisplaysOverlayTheMenuBar() {
        let placement = NotchSurfaceLayout.placement(
            geometry: .fallback,
            screenMaxY: 900,
            visibleFrameMaxY: 876
        )

        #expect(placement.topBoundary == 900)
        #expect(placement.isAnchoredToScreenTop)
    }

    @Test("fallback displays with hidden menu bar stay anchored to the screen top")
    func fallbackDisplaysWithHiddenMenuBarStayAnchoredToTheScreenTop() {
        let placement = NotchSurfaceLayout.placement(
            geometry: .fallback,
            screenMaxY: 900,
            visibleFrameMaxY: 900
        )

        #expect(placement.topBoundary == 900)
        #expect(placement.isAnchoredToScreenTop)
    }
}

@Suite("Stats disk readout")
struct StatsDiskReadoutTests {
    @Test("free space reads as whole gigabytes, or terabytes from 1 TB")
    func freeSpaceReadout() {
        #expect(StatsModuleLayout.freeSpaceReadout(bytes: 231_910_000_000) == ("232", "GB"))
        #expect(StatsModuleLayout.freeSpaceReadout(bytes: 8_400_000_000) == ("8", "GB"))
        #expect(StatsModuleLayout.freeSpaceReadout(bytes: 1_240_000_000_000) == ("1.2", "TB"))
        #expect(StatsModuleLayout.freeSpaceReadout(bytes: -5) == ("0", "GB"))
    }
}
