import NotchCommandCenterCore
import SwiftUI

/// The room a module page has inside the expanded surface. Pages size
/// themselves from it so they follow the width and height settings.
struct NotchStage: Equatable {
    var width: CGFloat
    var height: CGFloat

    /// Width inside the side insets.
    var contentWidth: CGFloat {
        max(0, width - NotchTheme.contentInset * 2)
    }

    /// Height above the bottom inset.
    var contentHeight: CGFloat {
        CGFloat(NotchContentLayout.contentHeight(stageHeight: Double(height)))
    }

    static let standard = NotchStage(
        width: CGFloat(NotchDimensions().expandedWidth),
        height: CGFloat(NotchSurfaceLayout.expandedContentHeight(for: .media))
    )
}

private struct NotchStageKey: EnvironmentKey {
    static let defaultValue = NotchStage.standard
}

extension EnvironmentValues {
    var notchStage: NotchStage {
        get { self[NotchStageKey.self] }
        set { self[NotchStageKey.self] = newValue }
    }
}
