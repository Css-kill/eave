import SwiftUI

/// Text comes from `L10n`, which SwiftUI cannot observe. Keying a window's
/// root on the language makes it rebuild in the new one when it changes.
struct LanguageRefresh: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        content.id(model.settings.languagePreference)
    }
}

extension View {
    func refreshesOnLanguageChange(_ model: AppModel) -> some View {
        modifier(LanguageRefresh(model: model))
    }
}
