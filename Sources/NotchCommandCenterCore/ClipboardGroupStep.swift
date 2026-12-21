/// One item of a clipboard group being copied: which it is, and of how many.
public struct ClipboardGroupStep: Equatable, Sendable {
    public var text: String
    /// Counted from 1.
    public var position: Int
    public var count: Int
    public var groupName: String?

    public init(text: String, position: Int, count: Int, groupName: String? = nil) {
        self.text = text
        self.position = position
        self.count = count
        self.groupName = groupName
    }
}
