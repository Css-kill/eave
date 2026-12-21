public enum TransientEventLayout {
    public static func usesNotchEdgeHUD(for kind: TransientEventKind) -> Bool {
        switch kind {
        case .volumeChanged, .bluetoothDevice:
            return true
        default:
            return false
        }
    }

    public static func surfaceHeight(
        baselineHeight: Double,
        geometry: NotchGeometry,
        kind: TransientEventKind?
    ) -> Double {
        baselineHeight
    }
}
