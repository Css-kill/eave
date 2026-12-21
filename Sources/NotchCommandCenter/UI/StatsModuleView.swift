import NotchCommandCenterCore
import SwiftUI

struct StatsModuleView: View {
    let model: AppModel

    private var snapshot: SystemStatsSnapshot {
        model.stats.snapshot
    }

    private struct Metric: Identifiable {
        let id: ProductTextKey
        let tooltip: ProductTextKey
        let value: String
        let unit: String
        let samples: [Double]
        let tint: Color
        /// True once the value has crossed a level worth noticing.
        let isAlerting: Bool
        /// Shown as a filled bar instead of the history curve.
        var capacity: Double? = nil
        /// A small readout in the card's top-right corner.
        var badge: (text: String, tint: Color, tooltip: ProductTextKey)? = nil
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(metrics) { metric in
                    MetricCard(
                        title: L10n.text(metric.id),
                        value: metric.value,
                        unit: metric.unit,
                        samples: metric.samples,
                        tint: metric.isAlerting ? NotchTheme.danger : metric.tint,
                        capacity: metric.capacity,
                        badge: metric.badge.map { ($0.text, $0.tint, L10n.text($0.tooltip)) }
                    )
                    .frame(maxWidth: .infinity)
                    .help(L10n.text(metric.tooltip))
                }
            }
            .frame(maxHeight: .infinity)

            footer
                .frame(height: 22)
        }
        .padding(.horizontal, NotchTheme.contentInset)
        .padding(.bottom, NotchTheme.contentBottomInset - 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var metrics: [Metric] {
        let history = model.stats.history
        // The temperature is the CPU's, so it rides on the CPU card rather
        // than taking a card of its own.
        let temperatureBadge = snapshot.cpuTemperature.map { temperature in
            (
                text: "\(Int(temperature.rounded()))°C",
                tint: temperature >= StatsModuleLayout.temperatureAlert ? NotchTheme.danger : StatsPalette.temperature,
                tooltip: ProductTextKey.statsTemperatureTooltip
            )
        }
        var result = [
            Metric(
                id: .statsCPU,
                tooltip: .statsCPUTooltip,
                value: percent(snapshot.cpuUsage),
                unit: "%",
                samples: history.cpu,
                tint: StatsPalette.cpu,
                isAlerting: snapshot.cpuUsage >= 0.9,
                badge: temperatureBadge
            ),
            Metric(
                id: .statsMemory,
                tooltip: .statsMemoryTooltip,
                value: percent(snapshot.memoryUsage),
                unit: "%",
                samples: history.memory,
                tint: StatsPalette.memory,
                isAlerting: snapshot.memoryUsage >= 0.9
            )
        ]

        if let gpu = snapshot.gpuUsage {
            result.append(Metric(
                id: .statsGPU,
                tooltip: .statsGPUTooltip,
                value: percent(gpu),
                unit: "%",
                samples: history.gpu,
                tint: StatsPalette.gpu,
                isAlerting: gpu >= 0.9
            ))
        }

        if let usage = snapshot.diskUsage, let free = snapshot.diskFreeBytes {
            let readout = StatsModuleLayout.freeSpaceReadout(bytes: free)
            result.append(Metric(
                id: .statsDiskSpace,
                tooltip: .statsDiskSpaceTooltip,
                value: readout.value,
                unit: readout.unit,
                samples: [],
                tint: StatsPalette.disk,
                isAlerting: usage >= 0.9,
                capacity: usage
            ))
        }

        return result
    }

    // MARK: Footer

    /// Network, disk throughput and battery when they fit; on a narrow
    /// panel the disk throughput goes first.
    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            footerRow(showsDisk: true)
            footerRow(showsDisk: false)
        }
        .padding(.horizontal, 4)
        .lineLimit(1)
    }

    private func footerRow(showsDisk: Bool) -> some View {
        HStack(spacing: 0) {
            throughputGroup(
                symbol: "network",
                title: .statsNetwork,
                first: ("arrow.down", snapshot.networkDownBytesPerSecond, .statsNetworkDownTooltip),
                second: ("arrow.up", snapshot.networkUpBytesPerSecond, .statsNetworkUpTooltip)
            )

            if showsDisk {
                Spacer(minLength: 16)

                throughputGroup(
                    symbol: "internaldrive",
                    title: .statsDisk,
                    first: ("arrow.down", snapshot.diskReadBytesPerSecond, .statsDiskReadTooltip),
                    second: ("arrow.up", snapshot.diskWriteBytesPerSecond, .statsDiskWriteTooltip)
                )
            }

            if let battery = snapshot.batteryPercentage {
                Spacer(minLength: 16)
                batteryReadout(battery)
            }
        }
    }

    /// Fits the widest rate, "1023.9 KB/s".
    private static let rateWidth: CGFloat = 78

    private func throughputGroup(
        symbol: String,
        title: ProductTextKey,
        first: (symbol: String, value: Double, tooltip: ProductTextKey),
        second: (symbol: String, value: Double, tooltip: ProductTextKey)
    ) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(NotchTheme.textTertiary)
                .help(L10n.text(title))
            throughput(first.symbol, value: first.value, tooltip: first.tooltip)
            throughput(second.symbol, value: second.value, tooltip: second.tooltip)
        }
        .fixedSize()
    }

    private func throughput(_ symbol: String, value: Double, tooltip: ProductTextKey) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(NotchTheme.textTertiary)

            // A fixed slot so the groups after it stay put as digits change.
            Text(value <= 0 ? "—" : Formatters.bytes(value))
                .font(.notchControl.monospacedDigit())
                .foregroundStyle(NotchTheme.textPrimary)
                .frame(width: Self.rateWidth, alignment: .leading)
        }
        .help(L10n.text(tooltip))
    }

    private func batteryReadout(_ value: Double) -> some View {
        let isLow = value <= 0.2 && !snapshot.isCharging
        return HStack(spacing: 5) {
            Image(systemName: snapshot.isCharging ? "battery.100.bolt" : batterySymbol(value))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(isLow ? NotchTheme.danger : (snapshot.isCharging ? StatsPalette.memory : NotchTheme.textSecondary))

            Text(percent(value) + "%")
                .font(.notchControl.monospacedDigit())
                .foregroundStyle(NotchTheme.textPrimary)
        }
        .fixedSize()
        // Fixed width so "100%" and "7%" leave the groups before it in place.
        .frame(width: 64, alignment: .trailing)
        .help(L10n.text(.statsBatteryTooltip))
    }

    private func batterySymbol(_ value: Double) -> String {
        switch value {
        case ..<0.13: return "battery.0"
        case ..<0.38: return "battery.25"
        case ..<0.63: return "battery.50"
        case ..<0.88: return "battery.75"
        default: return "battery.100"
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((min(1, max(0, value)) * 100).rounded()))"
    }
}

enum StatsPalette {
    static let cpu = Color(red: 0.39, green: 0.82, blue: 1.00)
    static let memory = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let gpu = Color(red: 0.75, green: 0.35, blue: 0.95)
    static let temperature = Color(red: 1.00, green: 0.62, blue: 0.04)
    static let disk = Color(red: 0.04, green: 0.52, blue: 1.00)
}

/// One metric: the value up top, its recent history as a filled curve that
/// runs to the card's edges underneath.
private struct MetricCard: View {
    let title: String
    let value: String
    let unit: String
    let samples: [Double]
    let tint: Color
    var capacity: Double?
    var badge: (text: String, tint: Color, tooltip: String)?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous)

        ZStack(alignment: .topLeading) {
            shape.fill(Color.white.opacity(0.05))

            if let capacity {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(tint.opacity(0.18))
                        Capsule(style: .continuous)
                            .fill(tint)
                            .frame(width: max(6, proxy.size.width * CGFloat(min(1, max(0, capacity)))))
                    }
                }
                .frame(height: 6)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            } else {
                SparklineChart(samples: samples, tint: tint)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.top, 44)
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(tint)
                        .frame(width: 6, height: 6)
                    Text(title)
                        .font(.notchCaption)
                        .foregroundStyle(NotchTheme.textSecondary)
                        .lineLimit(1)
                        .layoutPriority(-1)
                    if let badge {
                        Spacer(minLength: 4)
                        Text(badge.text)
                            .font(.notchCaptionDigits)
                            .foregroundStyle(badge.tint)
                            .lineLimit(1)
                            .fixedSize()
                            .help(badge.tooltip)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.notchNumeral(28))
                        .foregroundStyle(NotchTheme.textPrimary)
                        .contentTransition(.numericText())
                        .animation(NotchMotion.animation(.dataUpdate), value: value)

                    Text(unit)
                        .font(.notchControl)
                        .foregroundStyle(NotchTheme.textSecondary)
                }
                .lineLimit(1)
                // Shrinks on a narrow panel rather than spilling out.
                .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
        }
        .clipShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) \(value)\(unit)" + (badge.map { ", \($0.text)" } ?? "")))
    }
}

/// Recent samples as a smooth line over a fading fill. Missing history is
/// padded at the start so the newest sample always sits at the right edge.
private struct SparklineChart: View {
    let samples: [Double]
    let tint: Color

    var body: some View {
        let points = paddedSamples
        ZStack {
            SparklineShape(samples: points, closed: true)
                .fill(
                    LinearGradient(
                        colors: [tint.opacity(0.38), tint.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            SparklineShape(samples: points, closed: false)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .animation(NotchMotion.animation(.dataUpdate), value: points)
        .accessibilityHidden(true)
    }

    private var paddedSamples: [Double] {
        let capacity = StatsModuleLayout.historyCapacity
        let recent = Array(samples.suffix(capacity))
        let first = recent.first ?? 0
        return Array(repeating: first, count: max(0, capacity - recent.count)) + recent
    }
}

private struct SparklineShape: Shape {
    var samples: [Double]
    let closed: Bool

    var animatableData: AnimatableVector {
        get { AnimatableVector(values: samples) }
        set { samples = newValue.values }
    }

    func path(in rect: CGRect) -> Path {
        guard samples.count > 1 else { return Path() }
        // Leaves a little headroom so a value at 100% does not touch the top.
        let usable = rect.height * 0.92
        let step = rect.width / CGFloat(samples.count - 1)
        let points = samples.enumerated().map { index, value in
            CGPoint(
                x: rect.minX + CGFloat(index) * step,
                y: rect.maxY - usable * CGFloat(min(1, max(0, value))) - 1
            )
        }

        var path = Path()
        path.move(to: points[0])
        for index in 1..<points.count {
            let previous = points[index - 1]
            let current = points[index]
            let midX = (previous.x + current.x) / 2
            path.addCurve(
                to: current,
                control1: CGPoint(x: midX, y: previous.y),
                control2: CGPoint(x: midX, y: current.y)
            )
        }

        if closed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// A fixed-length list of doubles that SwiftUI can interpolate.
struct AnimatableVector: VectorArithmetic {
    var values: [Double]

    static var zero: AnimatableVector { AnimatableVector(values: []) }

    static func + (lhs: AnimatableVector, rhs: AnimatableVector) -> AnimatableVector {
        combine(lhs, rhs, +)
    }

    static func - (lhs: AnimatableVector, rhs: AnimatableVector) -> AnimatableVector {
        combine(lhs, rhs, -)
    }

    mutating func scale(by rhs: Double) {
        values = values.map { $0 * rhs }
    }

    var magnitudeSquared: Double {
        values.reduce(0) { $0 + $1 * $1 }
    }

    private static func combine(
        _ lhs: AnimatableVector,
        _ rhs: AnimatableVector,
        _ operation: (Double, Double) -> Double
    ) -> AnimatableVector {
        let count = max(lhs.values.count, rhs.values.count)
        return AnimatableVector(values: (0..<count).map { index in
            operation(
                index < lhs.values.count ? lhs.values[index] : 0,
                index < rhs.values.count ? rhs.values[index] : 0
            )
        })
    }
}
