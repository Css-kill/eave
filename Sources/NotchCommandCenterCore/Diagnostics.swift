public enum DiagnosticStatus: String, Codable, Equatable, Sendable {
    case ok
    case warning
    case failed

    public var displayName: String {
        displayName(language: .current)
    }

    public func displayName(language: ProductLanguage) -> String {
        switch self {
        case .ok:
            return ProductText.text(.diagnosticOK, language: language)
        case .warning:
            return ProductText.text(.diagnosticWarning, language: language)
        case .failed:
            return ProductText.text(.diagnosticFailed, language: language)
        }
    }
}

public struct DiagnosticItem: Codable, Equatable, Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var status: DiagnosticStatus
    public var detail: String

    public init(name: String, status: DiagnosticStatus, detail: String) {
        self.name = name
        self.status = status
        self.detail = detail
    }
}

public struct DiagnosticsReport: Codable, Equatable, Sendable {
    public var items: [DiagnosticItem]

    public init(items: [DiagnosticItem] = []) {
        self.items = items
    }

    public var overallStatus: DiagnosticStatus {
        if items.contains(where: { $0.status == .failed }) {
            return .failed
        }
        if items.contains(where: { $0.status == .warning }) {
            return .warning
        }
        return .ok
    }

    public func item(named name: String) -> DiagnosticItem? {
        items.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }
}
