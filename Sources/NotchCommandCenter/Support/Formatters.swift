import Foundation

enum Formatters {
    private static let shared = LockedFormatters()

    static func duration(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    static func bytes(_ bytesPerSecond: Double) -> String {
        let units = ["B/s", "KB/s", "MB/s", "GB/s"]
        var value = max(0, bytesPerSecond)
        var unitIndex = 0
        while value >= 1024, unitIndex < units.count - 1 {
            value /= 1024
            unitIndex += 1
        }
        if unitIndex == 0 {
            return "\(Int(value)) \(units[unitIndex])"
        }
        return String(format: "%.1f %@", value, units[unitIndex])
    }

    static func fileBytes(_ byteCount: Int) -> String {
        shared.fileBytes(byteCount)
    }

    /// A disk size such as "182 GB", rounded the way Finder shows it.
    static func storage(_ byteCount: Double) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useGB, .useTB]
        formatter.zeroPadsFractionDigits = false
        return formatter.string(fromByteCount: Int64(byteCount))
    }

    static func eventTime(_ date: Date, timeZone: TimeZone = .current) -> String {
        shared.eventTime(date, timeZone: timeZone)
    }
}

private final class LockedFormatters: @unchecked Sendable {
    private let lock = NSLock()
    private let fileByteFormatter: ByteCountFormatter
    private let eventTimeFormatter: DateFormatter

    init() {
        let fileByteFormatter = ByteCountFormatter()
        fileByteFormatter.countStyle = .file
        self.fileByteFormatter = fileByteFormatter

        let eventTimeFormatter = DateFormatter()
        eventTimeFormatter.locale = Locale(identifier: "en_US_POSIX")
        eventTimeFormatter.dateFormat = "HH:mm"
        self.eventTimeFormatter = eventTimeFormatter
    }

    func fileBytes(_ byteCount: Int) -> String {
        lock.lock()
        defer { lock.unlock() }
        return fileByteFormatter.string(fromByteCount: Int64(byteCount))
    }

    func eventTime(_ date: Date, timeZone: TimeZone) -> String {
        lock.lock()
        defer { lock.unlock() }
        eventTimeFormatter.timeZone = timeZone
        return eventTimeFormatter.string(from: date)
    }
}
