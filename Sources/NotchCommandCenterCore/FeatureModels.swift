import Foundation

public enum PlaybackState: String, Codable, Equatable, Sendable {
    case unavailable
    case stopped
    case playing
    case paused
}

public struct MediaTrack: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var position: TimeInterval
    public var playbackState: PlaybackState
    public var sourceName: String
    public var sourceBundleIdentifier: String?
    public var artworkData: Data?
    /// True when nothing was published to Now Playing and the track only
    /// says which app is making sound. Such apps cannot be controlled.
    public var isAudioOnly: Bool
    /// False while another app holds Now Playing: macOS hands every command
    /// to that app, whichever one it was meant for.
    public var isControllable: Bool

    public static var unavailable: MediaTrack {
        MediaTrack(
            title: ProductText.text(.emptyNothingPlayingTitle),
            artist: ProductText.text(.emptyNothingPlayingMessage),
            album: "",
            duration: 0,
            position: 0,
            playbackState: .unavailable,
            sourceName: ProductText.text(.featureMedia)
        )
    }

    public init(
        title: String,
        artist: String,
        album: String,
        duration: TimeInterval,
        position: TimeInterval,
        playbackState: PlaybackState,
        sourceName: String,
        sourceBundleIdentifier: String? = nil,
        artworkData: Data? = nil,
        isAudioOnly: Bool = false,
        isControllable: Bool = true
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = max(0, duration)
        self.position = max(0, position)
        self.playbackState = playbackState
        self.sourceName = sourceName
        self.sourceBundleIdentifier = sourceBundleIdentifier
        self.artworkData = artworkData
        self.isAudioOnly = isAudioOnly
        self.isControllable = isControllable
    }

    /// An app that is outputting sound without publishing Now Playing info.
    public static func audioOutput(appName: String, bundleIdentifier: String?) -> MediaTrack {
        MediaTrack(
            title: appName,
            artist: ProductText.text(.mediaAudioOnlySubtitle),
            album: "",
            duration: 0,
            position: 0,
            playbackState: .playing,
            sourceName: appName,
            sourceBundleIdentifier: bundleIdentifier,
            isAudioOnly: true,
            isControllable: false
        )
    }

    public var progress: Double {
        guard duration > 0 else { return 0 }
        return min(1, max(0, position / duration))
    }
}

extension MediaTrack: Codable {
    private enum CodingKeys: String, CodingKey {
        case title, artist, album, duration, position, playbackState
        case sourceName, sourceBundleIdentifier, artworkData, isAudioOnly, isControllable
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            title: try container.decode(String.self, forKey: .title),
            artist: try container.decode(String.self, forKey: .artist),
            album: try container.decode(String.self, forKey: .album),
            duration: try container.decode(TimeInterval.self, forKey: .duration),
            position: try container.decode(TimeInterval.self, forKey: .position),
            playbackState: try container.decode(PlaybackState.self, forKey: .playbackState),
            sourceName: try container.decode(String.self, forKey: .sourceName),
            sourceBundleIdentifier: try container.decodeIfPresent(String.self, forKey: .sourceBundleIdentifier),
            artworkData: try container.decodeIfPresent(Data.self, forKey: .artworkData),
            isAudioOnly: try container.decodeIfPresent(Bool.self, forKey: .isAudioOnly) ?? false,
            isControllable: try container.decodeIfPresent(Bool.self, forKey: .isControllable) ?? true
        )
    }
}

public struct SystemStatsSnapshot: Codable, Equatable, Sendable {
    public var cpuUsage: Double
    public var memoryUsage: Double
    public var networkDownBytesPerSecond: Double
    public var networkUpBytesPerSecond: Double
    public var batteryPercentage: Double?
    public var isCharging: Bool
    public var diskReadBytesPerSecond: Double
    public var diskWriteBytesPerSecond: Double
    public var gpuUsage: Double?
    public var cpuTemperature: Double?
    /// Startup volume capacity and the space still free on it, in bytes.
    public var diskTotalBytes: Double?
    public var diskFreeBytes: Double?

    /// Share of the startup volume in use, when its size is known.
    public var diskUsage: Double? {
        guard let total = diskTotalBytes, total > 0, let free = diskFreeBytes else { return nil }
        return min(1, max(0, (total - free) / total))
    }

    enum CodingKeys: String, CodingKey {
        case diskTotalBytes
        case diskFreeBytes
        case cpuUsage
        case memoryUsage
        case networkDownBytesPerSecond
        case networkUpBytesPerSecond
        case batteryPercentage
        case isCharging
        case diskReadBytesPerSecond
        case diskWriteBytesPerSecond
        case gpuUsage
        case cpuTemperature
    }

    public static var empty: SystemStatsSnapshot {
        SystemStatsSnapshot(
            cpuUsage: 0,
            memoryUsage: 0,
            networkDownBytesPerSecond: 0,
            networkUpBytesPerSecond: 0,
            batteryPercentage: nil,
            isCharging: false,
            diskReadBytesPerSecond: 0,
            diskWriteBytesPerSecond: 0,
            gpuUsage: nil,
            cpuTemperature: nil
        )
    }

    public init(
        cpuUsage: Double,
        memoryUsage: Double,
        networkDownBytesPerSecond: Double,
        networkUpBytesPerSecond: Double,
        batteryPercentage: Double?,
        isCharging: Bool,
        diskReadBytesPerSecond: Double = 0,
        diskWriteBytesPerSecond: Double = 0,
        gpuUsage: Double? = nil,
        cpuTemperature: Double? = nil,
        diskTotalBytes: Double? = nil,
        diskFreeBytes: Double? = nil
    ) {
        self.cpuUsage = min(1, max(0, cpuUsage))
        self.memoryUsage = min(1, max(0, memoryUsage))
        self.networkDownBytesPerSecond = max(0, networkDownBytesPerSecond)
        self.networkUpBytesPerSecond = max(0, networkUpBytesPerSecond)
        self.batteryPercentage = batteryPercentage.map { min(1, max(0, $0)) }
        self.isCharging = isCharging
        self.diskReadBytesPerSecond = max(0, diskReadBytesPerSecond)
        self.diskWriteBytesPerSecond = max(0, diskWriteBytesPerSecond)
        self.gpuUsage = gpuUsage.flatMap { value in
            guard value.isFinite else { return nil }
            return min(1, max(0, value))
        }
        self.cpuTemperature = cpuTemperature.flatMap { value in
            guard value.isFinite, value >= 0 else { return nil }
            return value
        }
        self.diskTotalBytes = diskTotalBytes.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        self.diskFreeBytes = diskFreeBytes.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            cpuUsage: try container.decodeIfPresent(Double.self, forKey: .cpuUsage) ?? 0,
            memoryUsage: try container.decodeIfPresent(Double.self, forKey: .memoryUsage) ?? 0,
            networkDownBytesPerSecond: try container.decodeIfPresent(Double.self, forKey: .networkDownBytesPerSecond) ?? 0,
            networkUpBytesPerSecond: try container.decodeIfPresent(Double.self, forKey: .networkUpBytesPerSecond) ?? 0,
            batteryPercentage: try container.decodeIfPresent(Double.self, forKey: .batteryPercentage),
            isCharging: try container.decodeIfPresent(Bool.self, forKey: .isCharging) ?? false,
            diskReadBytesPerSecond: try container.decodeIfPresent(Double.self, forKey: .diskReadBytesPerSecond) ?? 0,
            diskWriteBytesPerSecond: try container.decodeIfPresent(Double.self, forKey: .diskWriteBytesPerSecond) ?? 0,
            gpuUsage: try container.decodeIfPresent(Double.self, forKey: .gpuUsage),
            cpuTemperature: try container.decodeIfPresent(Double.self, forKey: .cpuTemperature),
            diskTotalBytes: try container.decodeIfPresent(Double.self, forKey: .diskTotalBytes),
            diskFreeBytes: try container.decodeIfPresent(Double.self, forKey: .diskFreeBytes)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cpuUsage, forKey: .cpuUsage)
        try container.encode(memoryUsage, forKey: .memoryUsage)
        try container.encode(networkDownBytesPerSecond, forKey: .networkDownBytesPerSecond)
        try container.encode(networkUpBytesPerSecond, forKey: .networkUpBytesPerSecond)
        try container.encodeIfPresent(batteryPercentage, forKey: .batteryPercentage)
        try container.encode(isCharging, forKey: .isCharging)
        try container.encode(diskReadBytesPerSecond, forKey: .diskReadBytesPerSecond)
        try container.encode(diskWriteBytesPerSecond, forKey: .diskWriteBytesPerSecond)
        try container.encodeIfPresent(gpuUsage, forKey: .gpuUsage)
        try container.encodeIfPresent(cpuTemperature, forKey: .cpuTemperature)
        try container.encodeIfPresent(diskTotalBytes, forKey: .diskTotalBytes)
        try container.encodeIfPresent(diskFreeBytes, forKey: .diskFreeBytes)
    }
}
