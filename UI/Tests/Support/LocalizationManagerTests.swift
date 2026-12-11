import XCTest
import Shared

@testable import Retrace

@MainActor
final class LocalizationManagerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var savedAppleLanguages: [String]?

    override func setUp() async throws {
        suiteName = "test.retrace.localization.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        savedAppleLanguages = UserDefaults.standard.stringArray(forKey: "AppleLanguages")
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        // Restore process-level state that setLanguage primed for relaunch.
        if let savedAppleLanguages {
            UserDefaults.standard.set(savedAppleLanguages, forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
        // Leave the shared manager in its default follow-the-system state.
        LocalizationManager.shared.setLanguage(.system)
    }

    func testDefaultsToSystemLanguageWhenNothingStored() {
        let manager = LocalizationManager(defaults: defaults)
        XCTAssertEqual(manager.language, .system)
        XCTAssertFalse(manager.overridesSystemLanguage)
        XCTAssertNil(manager.swiftUILocale)
    }

    func testStoredPreferenceIsRestoredOnInit() {
        defaults.set(AppLanguage.simplifiedChinese.rawValue, forKey: "appLanguage")
        let manager = LocalizationManager(defaults: defaults)
        XCTAssertEqual(manager.language, .simplifiedChinese)
        XCTAssertTrue(manager.overridesSystemLanguage)
        XCTAssertEqual(manager.swiftUILocale, Locale(identifier: "zh-Hans"))
    }

    func testSetLanguagePersistsPostsNotificationAndBumpsRevision() {
        let manager = LocalizationManager(defaults: defaults)
        let originalRevision = manager.revision

        let notified = expectation(forNotification: LocalizationManager.languageDidChangeNotification)
        manager.setLanguage(.simplifiedChinese)

        await fulfillment(of: [notified], timeout: 1)
        XCTAssertEqual(manager.language, .simplifiedChinese)
        XCTAssertEqual(manager.revision, originalRevision + 1)
        XCTAssertEqual(defaults.string(forKey: "appLanguage"), "zh-Hans")
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["zh-Hans"])

        // Returning to System clears the relaunch priming.
        let secondNotification = expectation(forNotification: LocalizationManager.languageDidChangeNotification)
        manager.setLanguage(.system)
        await fulfillment(of: [secondNotification], timeout: 1)
        XCTAssertNil(UserDefaults.standard.stringArray(forKey: "AppleLanguages"))
        XCTAssertNil(manager.swiftUILocale)
    }

    func testLocalizedStringFallsBackToKeyWhenCatalogIsUnavailable() {
        let manager = LocalizationManager(defaults: defaults)
        // The test runner bundle ships no Retrace tables, so the English source
        // copy (the key itself) must come back unchanged.
        XCTAssertEqual(manager.localizedString("Cancel"), "Cancel")
        XCTAssertEqual(
            manager.localizedString("About %@", "Retrace"),
            String(format: "About %@", "Retrace")
        )
    }

    func testAppLanguageDisplayNamesRemainReadableInTheirOwnLanguage() {
        XCTAssertEqual(AppLanguage.simplifiedChinese.displayName, "简体中文")
        XCTAssertEqual(AppLanguage.english.displayName, "English")
        // The System entry resolves through the localization tables; in the test
        // environment that falls back to the English source copy.
        XCTAssertEqual(AppLanguage.system.displayName, "System")
    }

    func testSetLanguageIsANoopForTheSameSelection() {
        let manager = LocalizationManager(defaults: defaults)
        let originalRevision = manager.revision

        manager.setLanguage(.system)

        XCTAssertEqual(manager.language, .system)
        XCTAssertEqual(manager.revision, originalRevision)
        XCTAssertNil(defaults.string(forKey: "appLanguage"))
    }
}
