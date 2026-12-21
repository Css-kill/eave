/// Metrics shared by every module's content inside the expanded surface.
public enum NotchContentLayout {
    public static let horizontalInset: Double = 16
    public static let bottomInset: Double = 14

    /// Height left for a module once the stage's bottom inset is taken out.
    public static func contentHeight(stageHeight: Double) -> Double {
        max(0, stageHeight - bottomInset)
    }
}

public enum MediaControlLayout {
    /// The artwork fills the content height, up to this size on tall stages.
    public static let artworkMaxSize: Double = 180
    public static let artworkCornerRadius: Double = 16
    public static let artworkSpacing: Double = 16
    public static let sourceBadgeSize: Double = 22
    public static let transportButtonSize: Double = 30
    public static let primaryButtonSize: Double = 38
    public static let transportControlSpacing: Double = 2
    public static let volumeTrackWidth: Double = 64
    public static let visualizerBarCount = 6
    public static let visualizerHeight: Double = 22
    public static let timeLabelWidth: Double = 34
    /// The bottom capsule holding transport and timeline.
    public static let capsuleHeight: Double = 46
    public static let waveHeight: Double = 26
    /// Taller when there is no capsule below it.
    public static let audioOnlyWaveHeight: Double = 44

    /// Width left for the title once artwork, spacing and volume are placed.
    public static func metadataWidth(expandedWidth: Double) -> Double {
        expandedWidth
            - NotchContentLayout.horizontalInset * 2
            - artworkMaxSize
            - artworkSpacing
            - volumeTrackWidth
            - 36
    }
}
