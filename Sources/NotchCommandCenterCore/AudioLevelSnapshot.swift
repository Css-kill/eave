public enum AudioLevelSource: String, Codable, Equatable, Sendable {
    case silent
    case waiting
    case permissionRequired
    case systemAudio
}

public struct AudioLevelSnapshot: Codable, Equatable, Sendable {
    public var inputLevel: Double
    public var outputLevel: Double
    public var samples: [Double]
    public var source: AudioLevelSource

    public static var empty: AudioLevelSnapshot {
        AudioLevelSnapshot(inputLevel: 0, outputLevel: 0, samples: Array(repeating: 0, count: 24), source: .silent)
    }

    public init(
        inputLevel: Double,
        outputLevel: Double,
        samples: [Double],
        source: AudioLevelSource = .systemAudio
    ) {
        self.inputLevel = min(1, max(0, inputLevel))
        self.outputLevel = min(1, max(0, outputLevel))
        self.samples = samples.map { min(1, max(-1, $0)) }
        self.source = source
    }
}

public struct SystemVolumeSnapshot: Codable, Equatable, Sendable {
    public var level: Double
    public var muted: Bool
    public var isAvailable: Bool

    public static var unavailable: SystemVolumeSnapshot {
        SystemVolumeSnapshot(level: 0, muted: false, isAvailable: false)
    }

    public init(level: Double, muted: Bool, isAvailable: Bool = true) {
        self.level = min(1, max(0, level))
        self.muted = muted
        self.isAvailable = isAvailable
    }

    public var displayedLevel: Double {
        guard isAvailable, !muted else { return 0 }
        return level
    }
}
