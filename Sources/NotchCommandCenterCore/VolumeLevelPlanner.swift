public enum VolumeLevelPlanner {
    public static func clamp(_ level: Double) -> Double {
        guard level.isFinite else { return 0 }
        return min(1, max(0, level))
    }

    public static func level(locationX: Double, width: Double) -> Double {
        guard width.isFinite, width > 0, locationX.isFinite else { return 0 }
        return clamp(locationX / width)
    }
}
