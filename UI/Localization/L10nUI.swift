import SwiftUI
import Shared

/// Applies the in-app language override to hosted SwiftUI roots.
///
/// English source copy doubles as the localization key, so when the override
/// locale changes, `Text`, `Button`, and other `LocalizedStringKey` surfaces
/// re-resolve in the selected language. Following the system language needs no
/// injection: the main bundle resolves the system localization natively.
struct L10nRootModifier: ViewModifier {
    @ObservedObject private var manager = LocalizationManager.shared

    func body(content: Content) -> some View {
        if let locale = manager.swiftUILocale {
            content
                .environment(\.locale, locale)
                .environment(\.layoutDirection, .leftToRight)
        } else {
            content
        }
    }
}

extension View {
    /// Marks a hosted SwiftUI root as language-aware so the Settings language
    /// override applies to that window (including live switching).
    func l10nRoot() -> some View {
        modifier(L10nRootModifier())
    }
}

extension String {
    /// Wraps display copy in a localization key. Components that receive
    /// dynamic strings keep working: a missing table entry renders the string
    /// itself, while literal call sites resolve their translation.
    var l10nKey: LocalizedStringKey {
        LocalizedStringKey(stringLiteral: self)
    }
}
