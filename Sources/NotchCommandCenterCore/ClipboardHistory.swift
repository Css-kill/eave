import Foundation

public struct ClipboardEntry: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var content: ClipboardContent
    public var createdAt: Date
    public var isPinned: Bool
    /// The number a pinned entry is pasted by, kept until it is unpinned.
    public internal(set) var pinSlot: Int?
    /// What the user calls a group.
    public internal(set) var groupName: String?
    /// Counts up with each group made; groups are listed by it.
    public internal(set) var groupOrder: Int?

    public init(id: UUID = UUID(), text: String, createdAt: Date = Date(), isPinned: Bool = false) {
        self.id = id
        self.content = .text(text)
        self.createdAt = createdAt
        self.isPinned = isPinned
    }

    public init(id: UUID = UUID(), content: ClipboardContent, createdAt: Date = Date(), isPinned: Bool = false) {
        self.id = id
        self.content = content
        self.createdAt = createdAt
        self.isPinned = isPinned
    }

    public var text: String {
        content.displayText
    }

    public var plainText: String? {
        content.plainText
    }

    public var imageContent: ClipboardImageContent? {
        content.imageContent
    }

    /// The copied files, or none for any other kind of entry.
    public var fileURLs: [URL] {
        guard case .files(let urls) = content else { return [] }
        return urls
    }

    public var isGroup: Bool {
        if case .group = content { return true }
        return false
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case text
        case content
        case createdAt
        case isPinned
        case pinSlot
        case groupName
        case groupOrder
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        self.pinSlot = try container.decodeIfPresent(Int.self, forKey: .pinSlot)
        self.groupName = try container.decodeIfPresent(String.self, forKey: .groupName)
        self.groupOrder = try container.decodeIfPresent(Int.self, forKey: .groupOrder)
        if let content = try container.decodeIfPresent(ClipboardContent.self, forKey: .content) {
            self.content = content
        } else {
            self.content = .text(try container.decode(String.self, forKey: .text))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(content, forKey: .content)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(isPinned, forKey: .isPinned)
        try container.encodeIfPresent(pinSlot, forKey: .pinSlot)
        try container.encodeIfPresent(groupName, forKey: .groupName)
        try container.encodeIfPresent(groupOrder, forKey: .groupOrder)
        if let plainText {
            try container.encode(plainText, forKey: .text)
        }
    }
}

public enum ClipboardContent: Codable, Equatable, Sendable {
    case text(String)
    case image(ClipboardImageContent)
    /// Files copied in Finder: where they are, not what is in them.
    case files([URL])
    /// Entries put together to be pasted one after another. Never nested.
    case group([ClipboardContent])

    public var displayText: String {
        switch self {
        case .text(let text):
            return text
        case .image(let image):
            return image.displayText
        case .files(let urls):
            return urls.map(\.lastPathComponent).joined(separator: ", ")
        case .group(let items):
            return items.map(\.displayText).joined(separator: " · ")
        }
    }

    /// A group's items; any other content is its own only item.
    public var groupItems: [ClipboardContent] {
        guard case .group(let items) = self else { return [self] }
        return items
    }

    /// A group as spreadsheet cells, separated by tabs for a row or line
    /// breaks for a column. Nil unless every item is text.
    public func tableText(separator: String) -> String? {
        guard case .group(let items) = self else { return nil }
        let texts = items.compactMap(\.plainText)
        guard texts.count == items.count else { return nil }
        return texts.map { text in
            let breaksCell = text.contains { $0 == "\t" || $0.isNewline } || text.hasPrefix("\"")
            return breaksCell ? "\"\(text.replacingOccurrences(of: "\"", with: "\"\""))\"" : text
        }.joined(separator: separator)
    }

    public var plainText: String? {
        guard case .text(let text) = self else { return nil }
        return text
    }

    public var imageContent: ClipboardImageContent? {
        guard case .image(let image) = self else { return nil }
        return image
    }

    public var presentationKind: ClipboardPresentationKind {
        switch self {
        case .image:
            return .image
        case .files:
            return .file
        case .group:
            return .group
        case .text(let rawText):
            return ClipboardPresentationKind.classify(text: rawText)
        }
    }

    fileprivate func duplicates(_ other: ClipboardContent) -> Bool {
        switch (self, other) {
        case (.text(let lhs), .text(let rhs)):
            return lhs == rhs
        case (.image(let lhs), .image(let rhs)):
            return lhs.pngData == rhs.pngData
        case (.files(let lhs), .files(let rhs)):
            return lhs == rhs
        default:
            return false
        }
    }

    private enum CodingKeys: String, CodingKey {
        case kind
        case text
        case image
        case files
        case items
    }

    private enum Kind: String, Codable {
        case text
        case image
        case files
        case group
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .kind) {
        case .text:
            self = .text(try container.decode(String.self, forKey: .text))
        case .image:
            self = .image(try container.decode(ClipboardImageContent.self, forKey: .image))
        case .files:
            self = .files(try container.decode([URL].self, forKey: .files))
        case .group:
            self = .group(try container.decode([ClipboardContent].self, forKey: .items))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode(Kind.text, forKey: .kind)
            try container.encode(text, forKey: .text)
        case .image(let image):
            try container.encode(Kind.image, forKey: .kind)
            try container.encode(image, forKey: .image)
        case .files(let urls):
            try container.encode(Kind.files, forKey: .kind)
            try container.encode(urls, forKey: .files)
        case .group(let items):
            try container.encode(Kind.group, forKey: .kind)
            try container.encode(items, forKey: .items)
        }
    }
}

public enum ClipboardPresentationKind: Equatable, Sendable {
    case link
    case command
    case color(hex: String)
    case plainText
    case image
    case file
    case group

    fileprivate static func classify(text rawText: String) -> ClipboardPresentationKind {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let color = normalizedHexColor(text) {
            return .color(hex: color)
        }
        if isHTTPLink(text) {
            return .link
        }
        if isCommandLike(text) {
            return .command
        }
        return .plainText
    }

    private static func normalizedHexColor(_ text: String) -> String? {
        guard text.hasPrefix("#") else { return nil }
        let hex = String(text.dropFirst())
        guard [6, 8].contains(hex.count), hex.allSatisfy(\.isHexDigit) else { return nil }
        return "#\(hex.uppercased())"
    }

    private static func isHTTPLink(_ text: String) -> Bool {
        guard
            let components = URLComponents(string: text),
            let scheme = components.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            components.host?.isEmpty == false
        else {
            return false
        }
        return true
    }

    private static func isCommandLike(_ text: String) -> Bool {
        let lowercased = text.lowercased()
        let prefixes = [
            "$ ",
            "> ",
            "./",
            "brew ",
            "cargo ",
            "cd ",
            "curl ",
            "git ",
            "make ",
            "mkdir ",
            "npm ",
            "pnpm ",
            "python ",
            "swift ",
            "yarn ",
            "xcodebuild "
        ]
        return prefixes.contains { lowercased.hasPrefix($0) } || lowercased.contains(" --")
    }
}

public struct ClipboardImageContent: Codable, Equatable, Sendable {
    public var pngData: Data
    public var pixelWidth: Int
    public var pixelHeight: Int

    public init(pngData: Data, pixelWidth: Int, pixelHeight: Int) {
        self.pngData = pngData
        self.pixelWidth = max(1, pixelWidth)
        self.pixelHeight = max(1, pixelHeight)
    }

    public var displayText: String {
        "Image \(pixelWidth) x \(pixelHeight)"
    }
}

public struct ClipboardHistory: Codable, Equatable, Sendable {
    public private(set) var entries: [ClipboardEntry]
    public var limit: Int
    /// Unpinned images kept, within `limit`. They are stored whole, so far
    /// fewer fit than text. Set by the app; not saved.
    public var imageLimit = Int.max
    private var currentGroupID: ClipboardEntry.ID?

    private enum CodingKeys: String, CodingKey {
        case entries
        case limit
        case currentGroupID
    }

    public init(entries: [ClipboardEntry] = [], limit: Int = 20) {
        self.entries = entries
        self.limit = max(1, limit)
        capUnpinnedEntries()
        fillPinSlots()
    }

    public mutating func record(_ rawText: String, now: Date = Date()) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        recordContent(.text(text), now: now)
    }

    public mutating func recordImage(_ image: ClipboardImageContent, now: Date = Date()) {
        guard !image.pngData.isEmpty else { return }
        recordContent(.image(image), now: now)
    }

    public mutating func recordFiles(_ urls: [URL], now: Date = Date()) {
        guard !urls.isEmpty else { return }
        recordContent(.files(urls), now: now)
    }

    private mutating func recordContent(_ content: ClipboardContent, now: Date) {
        let existing = entries.first { $0.content.duplicates(content) }
        entries.removeAll { $0.content.duplicates(content) }
        var entry = ClipboardEntry(content: content, createdAt: now, isPinned: existing?.isPinned ?? false)
        entry.pinSlot = existing?.pinSlot
        entries.insert(entry, at: 0)
        capUnpinnedEntries()
    }

    /// Puts a reused entry first. It stays the same entry, so a list showing
    /// it moves the row rather than replacing it.
    public mutating func moveToFront(_ id: ClipboardEntry.ID, now: Date = Date()) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        var entry = entries.remove(at: index)
        entry.createdAt = now
        entries.insert(entry, at: 0)
    }

    public mutating func togglePin(_ id: ClipboardEntry.ID) {
        guard let index = entries.firstIndex(where: { $0.id == id }), !entries[index].isGroup else { return }
        entries[index].isPinned.toggle()
        entries[index].pinSlot = nil
        capUnpinnedEntries()
        fillPinSlots()
    }

    /// Adds an entry to the end of `targetID`, making that a group if it is
    /// not one yet. Groups themselves are never merged.
    public mutating func combine(_ sourceID: ClipboardEntry.ID, onto targetID: ClipboardEntry.ID) {
        guard
            sourceID != targetID,
            let source = entries.first(where: { $0.id == sourceID }), !source.isGroup,
            entries.contains(where: { $0.id == targetID })
        else { return }
        entries.removeAll { $0.id == sourceID }
        append(source.content, to: targetID)
        fillPinSlots()
    }

    /// Moves one item of a group to the end of another, or onto an entry to
    /// make a group with it.
    public mutating func moveGroupItem(at position: Int, from sourceID: ClipboardEntry.ID, onto targetID: ClipboardEntry.ID) {
        guard
            sourceID != targetID,
            entries.contains(where: { $0.id == targetID }),
            let item = takeGroupItem(at: position, from: sourceID)
        else { return }
        append(item, to: targetID)
        fillPinSlots()
    }

    /// A group is pinned, so it is not cleared away. A new one becomes the
    /// current group.
    private mutating func append(_ content: ClipboardContent, to id: ClipboardEntry.ID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        if !entries[index].isGroup {
            currentGroupID = id
            entries[index].groupOrder = nextGroupOrder
        }
        entries[index].content = .group(entries[index].content.groupItems + [content])
        entries[index].isPinned = true
        entries[index].pinSlot = nil
    }

    /// Takes an item out of its group; the group goes with its last one.
    private mutating func takeGroupItem(at position: Int, from id: ClipboardEntry.ID) -> ClipboardContent? {
        guard
            let index = entries.firstIndex(where: { $0.id == id }),
            case .group(var items) = entries[index].content,
            items.indices.contains(position)
        else { return nil }
        let item = items.remove(at: position)
        if items.isEmpty {
            entries.remove(at: index)
        } else {
            entries[index].content = .group(items)
        }
        return item
    }

    /// All groups, the first one made first.
    public var groups: [ClipboardEntry] {
        Self.groups(in: entries)
    }

    fileprivate static func groups(in entries: [ClipboardEntry]) -> [ClipboardEntry] {
        entries.filter(\.isGroup).sorted { ($0.groupOrder ?? 0) < ($1.groupOrder ?? 0) }
    }

    private var nextGroupOrder: Int {
        (entries.compactMap(\.groupOrder).max() ?? 0) + 1
    }

    /// The group the shortcut gives items from: the one picked last, else the
    /// first in the list.
    public var currentGroup: ClipboardEntry? {
        let groups = groups
        return groups.first { $0.id == currentGroupID } ?? groups.first
    }

    public mutating func useGroup(_ id: ClipboardEntry.ID) {
        currentGroupID = id
    }

    /// Names a group; an empty name takes the name away.
    public mutating func renameGroup(_ id: ClipboardEntry.ID, to rawName: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }), entries[index].isGroup else { return }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        entries[index].groupName = name.isEmpty ? nil : name
    }

    public mutating func moveGroupItem(in id: ClipboardEntry.ID, from: Int, to: Int) {
        guard
            let index = entries.firstIndex(where: { $0.id == id }),
            case .group(var items) = entries[index].content,
            items.indices.contains(from), items.indices.contains(to)
        else { return }
        items.insert(items.remove(at: from), at: to)
        entries[index].content = .group(items)
    }

    /// Takes an item out of its group, back to an entry of its own.
    public mutating func removeGroupItem(at position: Int, from id: ClipboardEntry.ID, now: Date = Date()) {
        guard let item = takeGroupItem(at: position, from: id) else { return }
        recordContent(item, now: now)
    }

    /// Splits a group into entries of their own, newest first in its order.
    public mutating func ungroup(_ id: ClipboardEntry.ID, now: Date = Date()) {
        guard let group = entries.first(where: { $0.id == id }), group.isGroup else { return }
        entries.removeAll { $0.id == id }
        for item in group.content.groupItems.reversed() {
            recordContent(item, now: now)
        }
        fillPinSlots()
    }

    /// The numbers pinned entries can be pasted by.
    public static let pinSlots = 1...9

    public func entry(inPinSlot slot: Int) -> ClipboardEntry? {
        entries.first { $0.isPinned && $0.pinSlot == slot }
    }

    /// Gives each pinned entry without a number the lowest free one, while
    /// there are any. Numbers already given never change. Groups have none:
    /// the current one is pasted by a shortcut of its own.
    public mutating func fillPinSlots() {
        for index in entries.indices where entries[index].isGroup {
            entries[index].pinSlot = nil
            entries[index].isPinned = true
        }
        // Groups from before they were counted: the older entry first.
        for index in entries.indices.reversed() where entries[index].isGroup && entries[index].groupOrder == nil {
            entries[index].groupOrder = nextGroupOrder
        }
        var free = Set(Self.pinSlots).subtracting(entries.compactMap(\.pinSlot)).sorted()[...]
        for index in entries.indices where entries[index].isPinned && !entries[index].isGroup && entries[index].pinSlot == nil {
            guard let slot = free.popFirst() else { return }
            entries[index].pinSlot = slot
        }
    }

    public mutating func delete(_ id: ClipboardEntry.ID) {
        entries.removeAll { $0.id == id }
        fillPinSlots()
    }

    public mutating func clear() {
        entries.removeAll()
    }

    public mutating func clearUnpinned() {
        entries.removeAll { !$0.isPinned }
    }

    /// Entries whose text, file names or group name contain `query`, case and diacritics ignored.
    /// Images only match an empty query.
    public func entries(matching query: String) -> [ClipboardEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return entries }
        return entries.filter { entry in
            guard entry.imageContent == nil else { return false }
            return [entry.text, entry.groupName ?? ""].contains {
                $0.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    private mutating func capUnpinnedEntries() {
        var unpinnedSeen = 0
        var imagesSeen = 0
        entries = entries.filter { entry in
            if entry.isPinned {
                return true
            }
            if entry.imageContent != nil {
                imagesSeen += 1
                guard imagesSeen <= imageLimit else { return false }
            }
            unpinnedSeen += 1
            return unpinnedSeen <= limit
        }
    }

    public func displayPage(index: Int, perPage: Int = 5) -> ClipboardHistoryPage {
        ClipboardHistoryPage(entries: entries, index: index, perPage: perPage)
    }
}

public struct ClipboardHistoryPage: Equatable, Sendable {
    public var pinnedEntries: [ClipboardEntry]
    public var recentEntries: [ClipboardEntry]
    public var pageIndex: Int
    public var pageCount: Int
    public var totalCount: Int
    public var perPage: Int
    /// All groups there are, on this page or not, folded or not.
    public var groupCount: Int

    public init(
        pinnedEntries: [ClipboardEntry],
        recentEntries: [ClipboardEntry],
        pageIndex: Int,
        pageCount: Int,
        totalCount: Int,
        perPage: Int,
        groupCount: Int = 0
    ) {
        self.pinnedEntries = pinnedEntries
        self.recentEntries = recentEntries
        self.pageIndex = max(0, pageIndex)
        self.pageCount = max(1, pageCount)
        self.totalCount = max(0, totalCount)
        self.perPage = max(1, perPage)
        self.groupCount = max(0, groupCount)
    }

    /// One page of `entries`: pinned ones first, by number, then groups, then
    /// the rest. An index past the end gives the last page. Folded groups are
    /// on no page, and leave their room to the rest.
    public init(entries: [ClipboardEntry], index: Int, perPage requestedPerPage: Int, foldsGroups: Bool = false) {
        let perPage = max(1, requestedPerPage)
        let pinned = entries.filter(\.isPinned)
        let numbered = pinned.filter { $0.pinSlot != nil }.sorted { ($0.pinSlot ?? 0) < ($1.pinSlot ?? 0) }
        let unnumbered = pinned.filter { $0.pinSlot == nil }
        let groups = ClipboardHistory.groups(in: pinned)
        let ordered = numbered + unnumbered.filter { !$0.isGroup } + (foldsGroups ? [] : groups) + entries.filter { !$0.isPinned }
        let pageCount = max(1, (ordered.count + perPage - 1) / perPage)
        let pageIndex = min(max(0, index), pageCount - 1)
        let visible = ordered.dropFirst(pageIndex * perPage).prefix(perPage)
        self.init(
            pinnedEntries: visible.filter(\.isPinned),
            recentEntries: visible.filter { !$0.isPinned },
            pageIndex: pageIndex,
            pageCount: pageCount,
            totalCount: ordered.count,
            perPage: perPage,
            groupCount: groups.count
        )
    }

    /// Nothing to show, not even the heading of folded groups.
    public var isEmpty: Bool {
        totalCount == 0 && groupCount == 0
    }

    public var visibleEntriesCount: Int {
        pinnedEntries.count + recentEntries.count
    }

    public var hasPrevious: Bool {
        pageIndex > 0
    }

    public var hasNext: Bool {
        pageIndex < pageCount - 1
    }
}

public enum ClipboardPrivacyFilter {
    public static func shouldRecord(_ rawText: String, protectSensitiveContent: Bool = true) -> Bool {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        guard protectSensitiveContent else { return true }

        let lowercased = text.lowercased()
        if containsSecretMarker(lowercased) || containsPrivateKeyBlock(lowercased) {
            return false
        }
        if containsLikelyCreditCardNumber(in: text) {
            return false
        }
        return true
    }

    private static func containsSecretMarker(_ text: String) -> Bool {
        let markers = [
            "authorization: bearer",
            "password=",
            "passwd=",
            "api_key=",
            "apikey=",
            "access_token=",
            "refresh_token=",
            "client_secret=",
            "secret_key=",
            "sk-"
        ]
        return markers.contains { text.contains($0) }
    }

    private static func containsPrivateKeyBlock(_ text: String) -> Bool {
        text.contains("-----begin ") && text.contains("private key-----")
    }

    private static func containsLikelyCreditCardNumber(in text: String) -> Bool {
        let digits = text.compactMap(\.wholeNumberValue)
        guard (13...19).contains(digits.count) else { return false }
        return passesLuhnCheck(digits)
    }

    private static func passesLuhnCheck(_ digits: [Int]) -> Bool {
        var sum = 0
        var shouldDouble = false
        for digit in digits.reversed() {
            var value = digit
            if shouldDouble {
                value *= 2
                if value > 9 {
                    value -= 9
                }
            }
            sum += value
            shouldDouble.toggle()
        }
        return sum > 0 && sum % 10 == 0
    }
}
