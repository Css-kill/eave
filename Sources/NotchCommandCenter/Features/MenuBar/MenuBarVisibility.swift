import Foundation
import NotchMenuBarVisibility

/// How a request to restrict the menu bar ended.
enum MenuBarRestrictionResult: Equatable {
    /// The menu bar now shows only the allowed apps' icons.
    case held
    /// The system said no; nothing is restricted.
    case refused
    /// A later request or a lift came first, and this one was undone.
    case superseded
}

/// Hides menu bar icons other than the allowed apps' and the system's own.
@MainActor
protocol MenuBarVisibilityRestricting: AnyObject {
    var isAvailable: Bool { get }
    /// Restricts the menu bar to `bundleIdentifiers`, replacing any earlier
    /// restriction once this one holds. When refused nothing stays restricted.
    func restrict(allowing bundleIdentifiers: [String], completion: @escaping @MainActor (MenuBarRestrictionResult) -> Void)
    /// Brings every icon back, overtaking any request still out.
    func lift()
}

/// The system's exam-mode menu bar restriction (macOS 27 and later). The
/// restriction ends with this process, so a crash cannot leave icons hidden.
@MainActor
final class MenuBarVisibility: MenuBarVisibilityRestricting {
    private var assertion: AnyObject?
    /// An answer overtaken by a later request, or by `lift`, is undone and
    /// reported as superseded; every request still gets its completion.
    private var generation = 0

    let isAvailable = NotchMenuBarVisibilityIsAvailable()

    func restrict(allowing bundleIdentifiers: [String], completion: @escaping @MainActor (MenuBarRestrictionResult) -> Void) {
        generation += 1
        let request = generation
        NotchMenuBarVisibilityActivate(bundleIdentifiers) { [weak self] newAssertion, error in
            MainActor.assumeIsolated {
                guard let self, request == self.generation else {
                    if let newAssertion { NotchMenuBarVisibilityInvalidate(newAssertion) }
                    completion(.superseded)
                    return
                }
                guard let newAssertion else {
                    AppLog.layout.info("menu bar restriction refused: \(error ?? "", privacy: .public)")
                    self.dropAssertion()
                    completion(.refused)
                    return
                }
                let old = self.assertion
                self.assertion = newAssertion as AnyObject
                if let old { NotchMenuBarVisibilityInvalidate(old) }
                completion(.held)
            }
        }
    }

    func lift() {
        generation += 1
        dropAssertion()
    }

    private func dropAssertion() {
        if let assertion {
            NotchMenuBarVisibilityInvalidate(assertion)
            self.assertion = nil
        }
    }
}
