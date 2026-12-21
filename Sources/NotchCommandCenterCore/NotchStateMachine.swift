public enum NotchSurfaceState: String, Codable, Equatable, Sendable {
    case hidden
    case closed
    case hoverPreview
    case open
    case pinned
    case transientEvent
}

public enum NotchEvent: String, Codable, Equatable, Sendable {
    case mouseEnteredHotZone
    case mouseExitedSurface
    case shortcutToggle
    case clickPin
    case moduleRequestedOpen
    case fileDragEntered
    case systemTransientEvent
    case swipeOpen
    case swipeClose
    case fullscreenDetected
    case screenLocked
    case displayChanged
}

public struct NotchStateMachine: Equatable, Sendable {
    public private(set) var state: NotchSurfaceState

    public init(initialState: NotchSurfaceState = .closed) {
        self.state = initialState
    }

    @discardableResult
    public mutating func handle(_ event: NotchEvent) -> NotchSurfaceState {
        state = nextState(from: state, event: event)
        return state
    }

    private func nextState(from state: NotchSurfaceState, event: NotchEvent) -> NotchSurfaceState {
        switch event {
        case .screenLocked:
            return .hidden
        case .displayChanged:
            return .closed
        case .fullscreenDetected:
            return state == .pinned ? .pinned : .closed
        case .shortcutToggle:
            switch state {
            case .hidden, .closed, .hoverPreview, .transientEvent:
                return .open
            case .open, .pinned:
                return .closed
            }
        case .mouseEnteredHotZone:
            switch state {
            case .closed, .hidden:
                return .hoverPreview
            case .hoverPreview, .open, .pinned, .transientEvent:
                return state
            }
        case .mouseExitedSurface:
            switch state {
            case .hoverPreview, .open, .transientEvent:
                return .closed
            case .hidden, .closed, .pinned:
                return state
            }
        case .clickPin:
            switch state {
            case .open, .hoverPreview, .transientEvent:
                return .pinned
            case .pinned:
                return .open
            case .hidden, .closed:
                return .pinned
            }
        case .moduleRequestedOpen:
            return state == .pinned ? .pinned : .open
        case .fileDragEntered:
            switch state {
            case .hidden:
                return .hidden
            case .pinned:
                return .pinned
            case .closed, .hoverPreview, .open, .transientEvent:
                return .open
            }
        case .systemTransientEvent:
            switch state {
            case .closed, .hoverPreview, .transientEvent:
                return .transientEvent
            case .open, .pinned, .hidden:
                return state
            }
        case .swipeOpen:
            switch state {
            case .hidden:
                return .hidden
            case .closed, .hoverPreview, .transientEvent:
                return .open
            case .open:
                return .open
            case .pinned:
                return .pinned
            }
        case .swipeClose:
            switch state {
            case .hidden:
                return .hidden
            case .closed, .hoverPreview, .open, .pinned, .transientEvent:
                return .closed
            }
        }
    }
}
