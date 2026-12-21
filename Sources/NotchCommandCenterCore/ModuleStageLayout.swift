/// Sizes that follow the stage a module is given, so each page fills the
/// panel at any width and height the settings allow instead of spilling out
/// of a short panel or leaving a tall one half empty.

extension TimerModuleLayout {
    public struct Readout: Equatable, Sendable {
        public var numeralSize: Double
        /// The unit sits beside the numeral instead of under it.
        public var unitInline: Bool

        /// The readout row, the gap and the ruler.
        public var requiredHeight: Double {
            let numeralLine = numeralSize * 1.2 + (unitInline ? 0 : unitCaptionHeight)
            return max(numeralLine, primaryButtonSize) + rowSpacing + rulerHeight
        }
    }

    public static let numeralSizeRange: ClosedRange<Double> = 34...76
    public static let unitCaptionHeight: Double = 14
    /// Below this the unit moves beside the numeral to give it room.
    static let smallestStackedNumeral: Double = 46

    public static func readout(contentHeight: Double) -> Readout {
        let stacked = (contentHeight - unitCaptionHeight - rowSpacing - rulerHeight) / 1.2
        if stacked >= smallestStackedNumeral {
            return Readout(numeralSize: min(stacked, numeralSizeRange.upperBound), unitInline: false)
        }
        let inline = (contentHeight - rowSpacing - rulerHeight) / 1.2
        return Readout(numeralSize: inline.clamped(to: numeralSizeRange.lowerBound...56), unitInline: true)
    }
}

extension FileShelfModuleLayout {
    public struct Card: Equatable, Sendable {
        public var width: Double
        public var height: Double
        public var iconSize: Double
    }

    public static let cardHeightRange: ClosedRange<Double> = 76...150

    /// Cards take the height under the header; icon and width follow it.
    public static func card(contentHeight: Double) -> Card {
        let height = (contentHeight - headerHeight - headerSpacing).clamped(to: cardHeightRange)
        let ratio = height / FileShelfModuleLayout.cardHeight
        return Card(
            width: (cardWidth * ratio).clamped(to: cardWidth...124).rounded(),
            height: height.rounded(.down),
            iconSize: (iconSize * ratio).clamped(to: 32...60).rounded()
        )
    }
}

extension TodayModuleLayout {
    public struct CalendarGrid: Equatable, Sendable {
        public var cellWidth: Double
        public var rowHeight: Double
        public var weeks: Int

        public var width: Double { cellWidth * 7 }
        /// Month header, weekday row and the weeks.
        public var height: Double { calendarHeaderHeight + 4 + rowHeight * Double(weeks + 1) }
        public var dayFontSize: Double { (rowHeight * 0.7).clamped(to: 10...13) }
    }

    public static let calendarRowHeightRange: ClosedRange<Double> = 12...22
    public static let calendarCellWidthRange: ClosedRange<Double> = 22...30

    /// Rows share the height; the grid takes about a third of the width.
    public static func calendarGrid(contentHeight: Double, contentWidth: Double, weeks: Int = 6) -> CalendarGrid {
        let rows = Double(weeks + 1)
        let rowHeight = ((contentHeight - calendarHeaderHeight - 4) / rows).clamped(to: calendarRowHeightRange)
        let cellWidth = max((contentWidth * 0.36 / 7).clamped(to: calendarCellWidthRange), rowHeight + 4)
        return CalendarGrid(cellWidth: cellWidth.rounded(.down), rowHeight: rowHeight.rounded(.down), weeks: weeks)
    }
}

public enum ColorPickerModuleLayout {
    public static let sectionLabelHeight: Double = 16
    public static let gridSpacing: Double = 8
    public static let swatchLabelHeight: Double = 17
    public static let historyRows = 2
    public static let historySwatchHeightRange: ClosedRange<Double> = 20...48

    public static func historyHeight(swatchHeight: Double) -> Double {
        sectionLabelHeight + gridSpacing
            + (swatchHeight + swatchLabelHeight) * Double(historyRows)
            + gridSpacing * Double(historyRows - 1)
    }

    /// Two rows of swatches share what is left under the label.
    public static func historySwatchHeight(contentHeight: Double) -> Double {
        let fixed = historyHeight(swatchHeight: 0)
        return ((contentHeight - fixed) / Double(historyRows)).clamped(to: historySwatchHeightRange).rounded(.down)
    }

    /// The large swatch beside the hex value.
    public static func currentSwatchSize(contentHeight: Double) -> Double {
        (contentHeight - 44).clamped(to: 56...84).rounded(.down)
    }
}

extension MediaControlLayout {
    public static let pageDotsHeight: Double = 16
    public static let pageDotsSpacing: Double = 6
    public static let pageDotsBottomInset: Double = 4
    /// Title and artist.
    public static let headerHeight: Double = 40
    public static let headerGap: Double = 4
    public static let waveGap: Double = 6

    public static var compactColumnHeight: Double {
        headerHeight + headerGap + capsuleHeight
    }

    public static var fullColumnHeight: Double {
        headerHeight + headerGap + waveHeight + waveGap + capsuleHeight
    }

    /// Height of the player row: the dots, when there are several apps,
    /// take their row out of it and use the bottom margin.
    public static func columnHeight(contentHeight: Double, hasPageDots: Bool) -> Double {
        let height = hasPageDots
            ? contentHeight + NotchContentLayout.bottomInset - pageDotsBottomInset - pageDotsSpacing - pageDotsHeight
            : contentHeight
        return min(height, artworkMaxSize)
    }

    public static func showsWaveStrip(columnHeight: Double) -> Bool {
        columnHeight >= fullColumnHeight
    }

    public static let lyricLineHeight: Double = 16
    public static let lyricLineSpacing: Double = 2

    /// Lyric rows that fit where the level strip goes: none, the current
    /// line, or the current line and the next. The header's own bottom
    /// margin already separates them from the title.
    public static func lyricLineCount(columnHeight: Double) -> Int {
        let room = columnHeight - compactColumnHeight
        let rows = ((room + lyricLineSpacing) / (lyricLineHeight + lyricLineSpacing)).rounded(.down)
        return Int(min(2, max(0, rows)))
    }

    public static func lyricsHeight(lineCount: Int) -> Double {
        guard lineCount > 0 else { return 0 }
        return Double(lineCount) * lyricLineHeight + Double(lineCount - 1) * lyricLineSpacing
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
