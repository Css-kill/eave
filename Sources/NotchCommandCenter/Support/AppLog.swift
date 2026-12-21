import OSLog

enum AppLog {
    static let hud = Logger(subsystem: "com.scorpio.Eave", category: "HUD")
    static let layout = Logger(subsystem: "com.scorpio.Eave", category: "Layout")
    static let clipboard = Logger(subsystem: "com.scorpio.Eave", category: "Clipboard")
    static let media = Logger(subsystem: "com.scorpio.Eave", category: "Media")
}
