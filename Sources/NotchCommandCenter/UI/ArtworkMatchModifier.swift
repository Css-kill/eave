import SwiftUI

struct ArtworkMatchModifier: ViewModifier {
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace, !NotchMotion.reduceMotion {
            content.matchedGeometryEffect(id: "artwork", in: namespace)
        } else {
            content
        }
    }
}
