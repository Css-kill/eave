public enum StatsRefreshPolicy {
    public static let backgroundInterval = 5

    public static func shouldRefresh(
        tick: Int,
        statsEnabled: Bool,
        isExpanded: Bool,
        selectedModule: FeatureID
    ) -> Bool {
        guard statsEnabled else { return false }
        if isExpanded, selectedModule == .stats {
            return true
        }
        return tick > 0 && tick % backgroundInterval == 0
    }
}
