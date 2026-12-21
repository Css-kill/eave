import NotchCommandCenterCore
import Testing

/// Every module must fit the stage at both ends of the size settings, and
/// use the extra room when there is some.
@Suite("Module stage layout")
struct ModuleStageLayoutTests {
    /// Content heights from the smallest panel on the tallest notch to the
    /// largest panel on a display without a notch.
    static let contentHeights: [Double] = {
        let geometries = [
            NotchGeometry(hasNotch: true, notchWidth: 220, notchHeight: 38),
            NotchGeometry(hasNotch: true, notchWidth: 214, notchHeight: 32),
            NotchGeometry(hasNotch: false, notchWidth: 0, notchHeight: 0),
        ]
        var heights: [Double] = []
        for height in [NotchDimensions.expandedHeightRange.lowerBound, NotchDimensions.expandedHeightRange.upperBound] {
            for geometry in geometries {
                var dimensions = NotchDimensions()
                dimensions.expandedHeight = height
                let stage = NotchSurfaceLayout.expandedContentStageHeight(dimensions: dimensions, geometry: geometry)
                heights.append(NotchContentLayout.contentHeight(stageHeight: stage))
            }
        }
        return heights
    }()

    static var smallest: Double { contentHeights.min()! }
    static var largest: Double { contentHeights.max()! }

    // MARK: Timer

    @Test("timer readout and ruler fit every height")
    func timerFits() {
        for height in Self.contentHeights {
            let readout = TimerModuleLayout.readout(contentHeight: height)
            #expect(readout.requiredHeight <= height, "content height \(height)")
            #expect(TimerModuleLayout.numeralSizeRange.contains(readout.numeralSize))
        }
    }

    @Test("timer numeral grows with room and moves its unit inline when short")
    func timerScales() {
        let small = TimerModuleLayout.readout(contentHeight: Self.smallest)
        let large = TimerModuleLayout.readout(contentHeight: Self.largest)
        #expect(small.unitInline)
        #expect(!large.unitInline)
        #expect(large.numeralSize > small.numeralSize)
    }

    // MARK: Files

    @Test("file cards fill the height they are given")
    func fileCardsFit() {
        for height in Self.contentHeights {
            let card = FileShelfModuleLayout.card(contentHeight: height)
            #expect(FileShelfModuleLayout.headerHeight + FileShelfModuleLayout.headerSpacing + card.height <= height)
            #expect(card.iconSize < card.width)
            #expect(card.iconSize + 44 <= card.height, "icon, name and size must fit a \(card.height)pt card")
        }
        #expect(FileShelfModuleLayout.card(contentHeight: Self.largest).height > FileShelfModuleLayout.card(contentHeight: Self.smallest).height)
    }

    // MARK: Today

    @Test("a six-week month fits every height")
    func calendarFits() {
        for height in Self.contentHeights {
            for weeks in [4, 5, 6] {
                let grid = TodayModuleLayout.calendarGrid(contentHeight: height, contentWidth: 468, weeks: weeks)
                #expect(grid.height <= height, "content height \(height), \(weeks) weeks")
            }
        }
    }

    @Test("calendar cells grow with the panel")
    func calendarScales() {
        let small = TodayModuleLayout.calendarGrid(contentHeight: Self.smallest, contentWidth: 468, weeks: 5)
        let large = TodayModuleLayout.calendarGrid(contentHeight: Self.largest, contentWidth: 608, weeks: 5)
        #expect(large.rowHeight > small.rowHeight)
        #expect(large.cellWidth > small.cellWidth)
    }

    // MARK: Colours

    @Test("two rows of colour swatches fit every height")
    func colorSwatchesFit() {
        for height in Self.contentHeights {
            let swatch = ColorPickerModuleLayout.historySwatchHeight(contentHeight: height)
            #expect(ColorPickerModuleLayout.historyHeight(swatchHeight: swatch) <= height, "content height \(height)")
        }
        #expect(ColorPickerModuleLayout.historySwatchHeight(contentHeight: Self.largest) > ColorPickerModuleLayout.historySwatchHeight(contentHeight: Self.smallest))
    }

    // MARK: Media

    @Test("media drops the level strip only when the column is too short")
    func mediaColumnFits() {
        for height in Self.contentHeights {
            for dots in [false, true] {
                let column = MediaControlLayout.columnHeight(contentHeight: height, hasPageDots: dots)
                #expect(MediaControlLayout.compactColumnHeight <= column, "content height \(height)")
                #expect(MediaControlLayout.showsWaveStrip(columnHeight: column) == (MediaControlLayout.fullColumnHeight <= column))
            }
        }
        #expect(!MediaControlLayout.showsWaveStrip(columnHeight: MediaControlLayout.columnHeight(contentHeight: Self.smallest, hasPageDots: true)))
        #expect(MediaControlLayout.showsWaveStrip(columnHeight: MediaControlLayout.columnHeight(contentHeight: Self.largest, hasPageDots: true)))
    }

    @Test("lyric rows follow the free space between header and controls")
    func lyricLineCountFollowsTheFreeSpace() {
        let base = MediaControlLayout.compactColumnHeight
        #expect(MediaControlLayout.lyricLineCount(columnHeight: base + 15) == 0)
        #expect(MediaControlLayout.lyricLineCount(columnHeight: base + 16) == 1)
        #expect(MediaControlLayout.lyricLineCount(columnHeight: base + 34) == 2)
        #expect(MediaControlLayout.lyricLineCount(columnHeight: 500) == 2)
        #expect(MediaControlLayout.lyricsHeight(lineCount: 2) == 34)
    }

    @Test("the default panel has room for one lyric line")
    func defaultPanelShowsOneLyricLine() {
        // 200pt panel on a notched display: 106pt for the player row.
        #expect(MediaControlLayout.lyricLineCount(columnHeight: 106) == 1)
    }
}
