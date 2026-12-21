import Combine
import NotchCommandCenterCore

@MainActor
final class NotchGeometryModel: ObservableObject {
    @Published private(set) var geometry: NotchGeometry
    @Published private(set) var isAnchoredToScreenTop: Bool

    init(geometry: NotchGeometry = .fallback, isAnchoredToScreenTop: Bool = false) {
        self.geometry = geometry
        self.isAnchoredToScreenTop = isAnchoredToScreenTop
    }

    func update(_ geometry: NotchGeometry) {
        update(geometry, isAnchoredToScreenTop: isAnchoredToScreenTop)
    }

    func update(_ geometry: NotchGeometry, isAnchoredToScreenTop: Bool) {
        guard self.geometry != geometry || self.isAnchoredToScreenTop != isAnchoredToScreenTop else { return }
        self.geometry = geometry
        self.isAnchoredToScreenTop = isAnchoredToScreenTop
    }
}
