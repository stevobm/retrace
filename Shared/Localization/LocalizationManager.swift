import Combine
import Foundation

/// Languages Retrace ships. Raw values match `.lproj` directory names in the app bundle.
public enum AppLanguage: String, CaseIterable, Sendable {
    /// Follow the macOS system language.
    case system
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    /// The bundle localization code this option resolves to, or nil when following the system.
    public var localizationCode: String? {
        switch self {
        case .system:
            return nil
        case .english, .simplifiedChinese:
            return rawValue
        }
    }

    /// Picker label, always rendered in its own language so it is readable
    /// before the override takes effect. The system entry follows the active localization.
    @MainActor
    public var displayName: String {
        switch self {
        case .system:
            return L10n.string("System")
        case .english:
            return "English"
        case .simplifiedChinese:
            return "简体中文"
        }
    }
}

/// Tracks the in-app language preference and resolves localized strings for
/// imperative (AppKit) surfaces such as menus and alerts.
///
/// SwiftUI surfaces localize through the main bundle's `Localizable.strings`
/// tables, where the English source copy doubles as the key. This manager adds
/// manual language override resolution plus a change notification so AppKit
/// chrome (menus, status items) can rebuild. SwiftUI roots inject the override
/// through `.environment(\.locale)` via `L10nRootModifier`.
@MainActor
public final class LocalizationManager: ObservableObject {
    public static let shared = LocalizationManager()

    /// Posted on the main thread whenever the language preference changes.
    /// Menus and other AppKit surfaces rebuild in response.
    public static let languageDidChangeNotification = Notification.Name("retrace.languageDidChange")

    static let preferenceKey = "appLanguage"
    private static let appleLanguagesKey = "AppleLanguages"

    /// The selected language preference.
    @Published public private(set) var language: AppLanguage

    /// Monotonic token incremented on every change. Roots can key rebuilds on it.
    public private(set) var revision: Int = 0

    private let defaults: UserDefaults
    /// `.lproj` bundle for a manual override; nil when following the system language.
    private var overrideBundle: Bundle?

    public init(defaults: UserDefaults = UserDefaults(suiteName: AppPaths.settingsSuiteName) ?? .standard) {
        self.defaults = defaults
        let stored = defaults.string(forKey: Self.preferenceKey).flatMap(AppLanguage.init(rawValue:))
        self.language = stored ?? .system
        self.overrideBundle = Self.makeOverrideBundle(for: language)
    }

    /// True when a manual language is selected instead of following the system.
    public var overridesSystemLanguage: Bool { language != .system }

    /// Locale for SwiftUI `.environment(\.locale)` injection; nil when following the system.
    public var swiftUILocale: Locale? {
        language.localizationCode.map(Locale.init(identifier:))
    }

    /// Persists the preference, primes native resolution for the next launch
    /// (`AppleLanguages`), and notifies listeners. Most SwiftUI surfaces switch
    /// live through the locale environment; AppKit menus rebuild via the notification.
    public func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }

        language = newLanguage
        revision += 1

        defaults.set(newLanguage.rawValue, forKey: Self.preferenceKey)

        // Prime native resolution (system dialogs, helper processes, first render)
        // so the choice is fully applied even where live injection cannot reach.
        let standard = UserDefaults.standard
        if let code = newLanguage.localizationCode {
            standard.set([code], forKey: Self.appleLanguagesKey)
        } else {
            standard.removeObject(forKey: Self.appleLanguagesKey)
        }

        overrideBundle = Self.makeOverrideBundle(for: language)
        NotificationCenter.default.post(name: Self.languageDidChangeNotification, object: self)
    }

    /// Resolves a localized string for imperative surfaces. The English source
    /// copy doubles as the key, so a missing translation falls back to English.
    public func localizedString(_ key: String) -> String {
        if let overrideBundle {
            return overrideBundle.localizedString(forKey: key, value: key, table: nil)
        }
        return Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }

    /// Formatted variant for keys containing format specifiers.
    public func localizedString(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: localizedString(key), arguments: arguments)
    }

    private static func makeOverrideBundle(for language: AppLanguage) -> Bundle? {
        guard let code = language.localizationCode else { return nil }
        guard let path = Bundle.main.path(forResource: code, ofType: "lproj") else { return nil }
        return Bundle(path: path)
    }
}

/// Convenience lookups for AppKit surfaces (menus, alerts, status items).
/// Keys are the English source text.
@MainActor
public enum L10n {
    /// Resolves the localized string for `key`.
    public static func string(_ key: String) -> String {
        LocalizationManager.shared.localizedString(key)
    }

    /// Resolves the localized string for `key` and applies `arguments` as a format.
    public static func format(_ key: String, _ arguments: CVarArg...) -> String {
        LocalizationManager.shared.localizedString(key, arguments)
    }
}
