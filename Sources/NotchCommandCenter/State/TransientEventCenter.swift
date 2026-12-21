import Foundation
import NotchCommandCenterCore

@MainActor
final class TransientEventCenter {
    private var presenter = TransientEventPresentationController()
    private var dismissWorkItem: DispatchWorkItem?
    private let isExpanded: () -> Bool
    private let currentState: () -> NotchSurfaceState
    private let setActiveEvent: (TransientEvent?) -> Void
    private let applyEvent: (NotchEvent) -> Void

    init(
        isExpanded: @escaping () -> Bool,
        currentState: @escaping () -> NotchSurfaceState,
        setActiveEvent: @escaping (TransientEvent?) -> Void,
        applyEvent: @escaping (NotchEvent) -> Void
    ) {
        self.isExpanded = isExpanded
        self.currentState = currentState
        self.setActiveEvent = setActiveEvent
        self.applyEvent = applyEvent
    }

    func post(_ event: TransientEvent) {
        let family = String(describing: event.kind.family)
        let result = presenter.post(event, isExpanded: isExpanded(), now: Date())

        guard case .accepted(let arbitration, let current) = result else {
            switch result {
            case .droppedBecauseExpanded:
                AppLog.hud.info("HUD event dropped because surface is expanded family=\(family, privacy: .public)")
            case .rejected:
                AppLog.hud.info("HUD event rejected by arbiter family=\(family, privacy: .public)")
            case .accepted:
                break
            }
            return
        }

        let arbitrationDescription = String(describing: arbitration)
        AppLog.hud.info("HUD event displayed family=\(family, privacy: .public) arbitration=\(arbitrationDescription, privacy: .public)")
        dismissWorkItem?.cancel()
        setActiveEvent(current)
        applyEvent(.systemTransientEvent)

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.expire()
            }
        }
        dismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + current.duration, execute: workItem)
    }

    func clear() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        presenter.clear()
        setActiveEvent(nil)
    }

    func clearAndCloseSurfaceIfNeeded() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        let result = presenter.clear(currentState: currentState())
        setActiveEvent(nil)
        if result == .clearedAndCloseSurface {
            applyEvent(.mouseExitedSurface)
        }
    }

    private func expire() {
        dismissWorkItem = nil
        let result = presenter.expire(currentState: currentState())
        setActiveEvent(nil)
        if result == .clearedAndCloseSurface {
            applyEvent(.mouseExitedSurface)
        }
    }
}
