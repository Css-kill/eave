public enum FileShelfModuleLayout {
    public static let headerHeight: Double = 18
    public static let headerSpacing: Double = 8
    public static let cardWidth: Double = 96
    public static let cardHeight: Double = 112
    public static let cardSpacing: Double = 8
    public static let iconSize: Double = 40
    public static let maxVisibleItems = 8

    public static var requiredContentHeight: Double {
        headerHeight + headerSpacing + cardHeight
    }
}
