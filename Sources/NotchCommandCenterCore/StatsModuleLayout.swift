public enum StatsModuleLayout {
    /// Samples kept per metric for the history bars.
    public static let historyCapacity = 24
    public static let historyBarWidth: Double = 3
    public static let historyBarSpacing: Double = 1.5
    public static let historyHeight: Double = 34
    public static let columnPadding: Double = 12
    public static let footerHeight: Double = 30

    public static var historyWidth: Double {
        Double(historyCapacity) * historyBarWidth + Double(historyCapacity - 1) * historyBarSpacing
    }

    /// CPU temperature from which the CPU card's temperature turns red.
    public static let temperatureAlert: Double = 85

    /// Free disk space as the disk card's number: whole gigabytes, or
    /// terabytes with one decimal from 1 TB (decimal units, as Finder shows).
    public static func freeSpaceReadout(bytes: Double) -> (value: String, unit: String) {
        let gigabytes = max(0, bytes) / 1_000_000_000
        if gigabytes >= 1000 {
            return (String(format: "%.1f", gigabytes / 1000), "TB")
        }
        return ("\(Int(gigabytes.rounded()))", "GB")
    }

    /// Width of one metric column when `count` columns share the content width.
    public static func columnWidth(expandedWidth: Double, count: Int) -> Double {
        (expandedWidth - NotchContentLayout.horizontalInset * 2) / Double(max(1, count))
    }
}

/// Fixed-length history of 0...1 samples, oldest first.
public struct StatsHistory: Equatable, Sendable {
    public static let capacity = StatsModuleLayout.historyCapacity

    public private(set) var cpu: [Double] = []
    public private(set) var memory: [Double] = []
    public private(set) var gpu: [Double] = []
    public private(set) var temperature: [Double] = []

    public init() {}

    public mutating func record(_ snapshot: SystemStatsSnapshot) {
        Self.append(snapshot.cpuUsage, to: &cpu)
        Self.append(snapshot.memoryUsage, to: &memory)
        if let gpuUsage = snapshot.gpuUsage {
            Self.append(gpuUsage, to: &gpu)
        }
        if let cpuTemperature = snapshot.cpuTemperature {
            // Plotted against 100 °C, which is where the scale tops out.
            Self.append(cpuTemperature / 100, to: &temperature)
        }
    }

    private static func append(_ value: Double, to samples: inout [Double]) {
        let clamped = value.isFinite ? min(1, max(0, value)) : 0
        samples.append(clamped)
        if samples.count > capacity {
            samples.removeFirst(samples.count - capacity)
        }
    }
}
