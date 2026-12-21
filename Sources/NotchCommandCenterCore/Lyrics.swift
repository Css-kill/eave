import Foundation

public struct LyricLine: Equatable, Sendable, Codable {
    public var time: TimeInterval
    public var text: String

    public init(time: TimeInterval, text: String) {
        self.time = time
        self.text = text
    }
}

/// Timed lyrics, earliest line first.
public struct Lyrics: Equatable, Sendable, Codable {
    public var lines: [LyricLine]

    public init(lines: [LyricLine]) {
        self.lines = lines
    }
}

public enum LyricsParser {
    /// Fewer lines than this is a placeholder ("纯音乐，请欣赏") or credits,
    /// not something worth showing.
    static let minimumLineCount = 3

    /// Reads LRC text. Returns nil when there is nothing timed to show.
    public static func parse(_ lrc: String) -> Lyrics? {
        var offset: TimeInterval = 0
        var lines: [LyricLine] = []

        for rawLine in lrc.split(whereSeparator: \.isNewline) {
            var rest = Substring(rawLine)
            var times: [TimeInterval] = []

            while rest.first == "[", let close = rest.firstIndex(of: "]") {
                let tag = rest[rest.index(after: rest.startIndex)..<close]
                if let time = timeValue(tag) {
                    times.append(time)
                } else if let value = offsetValue(tag) {
                    offset = value
                }
                rest = rest[rest.index(after: close)...]
            }

            let text = rest.trimmingCharacters(in: .whitespaces)
            guard !times.isEmpty, !text.isEmpty, !isPlaceholder(text) else { continue }
            lines.append(contentsOf: times.map { LyricLine(time: $0, text: text) })
        }

        let shifted = lines.map { LyricLine(time: max(0, $0.time - offset), text: $0.text) }
        // Stable sort keeps lines that share a time in their written order.
        var sorted = shifted.enumerated()
            .sorted { $0.element.time == $1.element.time ? $0.offset < $1.offset : $0.element.time < $1.element.time }
            .map(\.element)

        // Before the singing starts, services list the title and every
        // credit as timed lines; after it, only the known credit labels go.
        let firstSung = sorted.firstIndex { !isLeadingCredit($0) } ?? sorted.endIndex
        sorted.removeSubrange(..<firstSung)
        sorted.removeAll { isCredit($0.text) }

        guard sorted.count >= minimumLineCount else { return nil }
        return Lyrics(lines: sorted)
    }

    /// `mm:ss`, `mm:ss.x`, `mm:ss.xx` or `mm:ss.xxx`.
    private static func timeValue(_ tag: Substring) -> TimeInterval? {
        let parts = tag.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard
            parts.count == 2,
            let minutes = Int(parts[0]),
            !parts[1].isEmpty,
            parts[1].allSatisfy({ $0.isNumber || $0 == "." }),
            let seconds = Double(parts[1])
        else {
            return nil
        }
        return TimeInterval(minutes * 60) + seconds
    }

    /// `[offset:+500]`, in milliseconds; positive means the lyrics come earlier.
    private static func offsetValue(_ tag: Substring) -> TimeInterval? {
        let parts = tag.split(separator: ":", maxSplits: 1)
        guard
            parts.count == 2,
            parts[0].trimmingCharacters(in: .whitespaces).lowercased() == "offset",
            let milliseconds = Double(parts[1].trimmingCharacters(in: .whitespaces))
        else {
            return nil
        }
        return milliseconds / 1000
    }

    private static let creditPattern = try! NSRegularExpression(
        pattern: #"^(作词|作曲|编曲|词|曲|制作人?|监制|混音师?|母带(工程师)?|和声|录音师?|出品|发行|吉他|贝斯|鼓|弦乐|OP|SP|Lyrics( by)?|Lyricist|Composer|Composed by|Written by|Arranger|Arranged by|Producer|Produced by)\s*[:：]"#,
        options: [.caseInsensitive]
    )

    /// "label: value" with a short label, the shape every credit line has.
    private static let labelPattern = try! NSRegularExpression(pattern: #"^[^:：]{1,16}[:：]"#)

    private static let placeholders = ["纯音乐", "请欣赏", "此歌曲为没有填词", "暂无歌词"]

    private static func matches(_ pattern: NSRegularExpression, _ text: String) -> Bool {
        pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func isCredit(_ text: String) -> Bool {
        matches(creditPattern, text)
    }

    /// Before the first sung line: any credit-shaped line, and the
    /// "Title - Artist" line some services put at the very start.
    static func isLeadingCredit(_ line: LyricLine) -> Bool {
        matches(labelPattern, line.text) || isCredit(line.text) || (line.time < 1 && line.text.contains(" - "))
    }

    /// "纯音乐，请欣赏" and the like, shown in place of lyrics.
    static func isPlaceholder(_ text: String) -> Bool {
        placeholders.contains { text.contains($0) } || text.lowercased() == "instrumental"
    }
}

public enum LyricsTimeline {
    public struct Position: Equatable, Sendable {
        public var current: Int?
        public var next: Int?

        public init(current: Int?, next: Int?) {
            self.current = current
            self.next = next
        }
    }

    /// The longest the clock runs on its own: positions arrive about once a
    /// second, so a longer gap means updates stopped, not that time passed.
    public static let maximumDrift: TimeInterval = 1.5

    /// The time to show lyrics for. `position` was read at `anchor`; while
    /// playing the clock carries on from there between updates, so a line
    /// changes when it is sung rather than at the next whole-second update.
    /// A positive `offset` shows lines earlier.
    public static func clock(position: TimeInterval, at anchor: Date, now: Date, isPlaying: Bool, offset: TimeInterval) -> TimeInterval {
        let drift = isPlaying ? min(maximumDrift, max(0, now.timeIntervalSince(anchor))) : 0
        return position + drift + offset
    }

    /// The line a glance-only display shows: nothing while paused, before
    /// the first line or without lyrics.
    public static func shownLine(at time: TimeInterval, in lyrics: Lyrics?, isPlaying: Bool) -> Int? {
        guard isPlaying, let lyrics else { return nil }
        return position(at: time, in: lyrics).current
    }

    /// Worked out from the time alone, so seeking either way is right at once.
    public static func position(at time: TimeInterval, in lyrics: Lyrics) -> Position {
        let lines = lyrics.lines
        var low = 0
        var high = lines.count
        // First line that starts after `time`.
        while low < high {
            let mid = (low + high) / 2
            if lines[mid].time <= time {
                low = mid + 1
            } else {
                high = mid
            }
        }
        guard low > 0 else { return Position(current: nil, next: nil) }
        let current = low - 1
        return Position(current: current, next: current + 1 < lines.count ? current + 1 : nil)
    }
}
