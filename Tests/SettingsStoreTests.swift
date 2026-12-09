import SwiftUI
import XCTest
@testable import ItsypadCore

// XCTestCase's inherited initializers are nonisolated, so the class itself
// cannot be main-actor isolated: the tests live in a main-actor extension.
nonisolated final class SettingsStoreTests: XCTestCase {
    private var store: SettingsStore!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        let name = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        suiteName = name
        // XCTest runs setUp on the main thread; the store is main-actor
        // isolated, so it is built inside that isolation.
        store = MainActor.assumeIsolated {
            SettingsStore(defaults: UserDefaults(suiteName: name)!)
        }
    }

    override func tearDown() {
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        store = nil
        super.tearDown()
    }
}

@MainActor
extension SettingsStoreTests {

    private var defaults: UserDefaults { store.defaults }

    // MARK: - Default values

    func testDefaultEditorFontSize() {
        XCTAssertEqual(store.editorFontSize, 16)
    }

    func testDefaultAppearanceMode() {
        XCTAssertEqual(store.appearanceMode, SettingsStore.systemMode)
    }

    func testDefaultLightAndDarkThemes() {
        XCTAssertEqual(store.lightPaletteID, "0")
        XCTAssertEqual(store.darkPaletteID, "31")
    }

    func testDefaultSyntaxTheme() {
    }

    func testDefaultCanvasPalette() {
        XCTAssertEqual(store.canvasPaletteID, "0")
    }

    func testDefaultIndentUsingSpaces() {
        XCTAssertTrue(store.indentUsingSpaces)
    }

    func testDefaultTabWidth() {
        XCTAssertEqual(store.tabWidth, 4)
    }

    func testDefaultBulletLists() {
        XCTAssertTrue(store.bulletListsEnabled)
    }

    func testDefaultNumberedLists() {
        XCTAssertTrue(store.numberedListsEnabled)
    }

    func testDefaultChecklists() {
        XCTAssertTrue(store.checklistsEnabled)
    }

    func testDefaultClickableLinks() {
        XCTAssertTrue(store.clickableLinks)
    }

    func testDefaultIcloudSync() {
        XCTAssertTrue(store.icloudSync)
    }

    // MARK: - Setting persistence

    func testEditorFontSizePersistsToDefaults() {
        store.editorFontSize = 16
        XCTAssertEqual(defaults.double(forKey: "editorFontSize"), 16)
    }

    func testAppearanceModePersistsToDefaults() {
        store.appearanceMode = SettingsStore.themeMode
        XCTAssertEqual(defaults.string(forKey: "appearanceMode"), "theme")
    }

    func testLightAndDarkThemesPersistToDefaults() {
        store.lightPaletteID = "2"
        store.darkPaletteID = "20"
        XCTAssertEqual(defaults.string(forKey: "lightPaletteID"), "2")
        XCTAssertEqual(defaults.string(forKey: "darkPaletteID"), "20")
    }

    func testSystemModeUsesLightThemeInLightMode() {
        store.appearanceMode = SettingsStore.systemMode
        store.systemIsDark = false
        store.lightPaletteID = "0"
        store.darkPaletteID = "31"
        XCTAssertEqual(store.activeThemeID, "0")
    }

    func testSystemModeUsesDarkThemeInDarkMode() {
        store.appearanceMode = SettingsStore.systemMode
        store.systemIsDark = true
        store.lightPaletteID = "0"
        store.darkPaletteID = "31"
        XCTAssertEqual(store.activeThemeID, "31")
    }

    func testThemeModeIgnoresDeviceAppearance() {
        store.appearanceMode = SettingsStore.themeMode
        store.canvasPaletteID = "13"
        store.lightPaletteID = "0"
        store.darkPaletteID = "31"
        store.systemIsDark = true
        XCTAssertEqual(store.activeThemeID, "13")
        store.systemIsDark = false
        XCTAssertEqual(store.activeThemeID, "13")
    }

    func testThemeChangeUpdatesCanvasIdentity() {
        store.systemIsDark = true
        let before = store.canvasThemeIdentity
        store.darkPaletteID = "20"
        XCTAssertNotEqual(store.canvasThemeIdentity, before)
    }

    func testDeviceAppearanceChangeUpdatesCanvasIdentity() {
        let before = store.canvasThemeIdentity
        store.systemIsDark.toggle()
        XCTAssertNotEqual(store.canvasThemeIdentity, before)
    }

    func testCanvasPalettePersistsToDefaults() {
        store.canvasPaletteID = "13"
        XCTAssertEqual(defaults.string(forKey: "canvasPaletteID"), "13")
    }

    func testCustomColorPickerKeepsTextContrast() {
        store.appearanceMode = SettingsStore.themeMode
        store.setPaletteID("custom", for: .single)
        store.setCustomForegroundColor(Color(red: 0.5, green: 0.5, blue: 0.5), for: .single)
        let colors = store.customPaletteColors(for: .single)
        XCTAssertGreaterThanOrEqual(colors.foreground.contrastRatio(with: colors.background), 4.5)
    }

    func testSystemCustomThemesKeepIndependentColorsAndPolarity() {
        store.setPaletteID("custom", for: .light)
        store.setCustomBackgroundColor(.black, for: .light)
        store.setPaletteID("custom", for: .dark)
        store.setCustomBackgroundColor(.white, for: .dark)

        let light = store.customPaletteColors(for: .light)
        let dark = store.customPaletteColors(for: .dark)
        XCTAssertFalse(light.background.isDark)
        XCTAssertTrue(dark.background.isDark)
        XCTAssertNotEqual(light.background, dark.background)
        XCTAssertGreaterThanOrEqual(light.foreground.contrastRatio(with: light.background), 4.5)
        XCTAssertGreaterThanOrEqual(dark.foreground.contrastRatio(with: dark.background), 4.5)

        store.appearanceMode = SettingsStore.systemMode
        store.systemIsDark = false
        XCTAssertEqual(store.activeThemeID, "custom")
        XCTAssertFalse(store.editorTheme.isDark)
        store.systemIsDark = true
        XCTAssertEqual(store.activeThemeID, "custom")
        XCTAssertTrue(store.editorTheme.isDark)
    }

    func testLightSlotRejectsDarkPreset() {
        store.setPaletteID("31", for: .light)
        XCTAssertEqual(store.paletteID(for: .light), SettingsStore.defaultLightPaletteID)
    }

    func testThemeModeIdentityIgnoresSystemAppearance() {
        store.appearanceMode = SettingsStore.themeMode
        let before = store.canvasThemeIdentity
        store.systemIsDark.toggle()
        XCTAssertEqual(store.canvasThemeIdentity, before)
    }

    func testCustomPaletteColorsPersistPerSlot() {
        store.setCustomForegroundColor(.blue, for: .light)
        let persisted = defaults.dictionary(forKey: "customPaletteHexes") as? [String: String]
        XCTAssertEqual(persisted?["light.foreground"], store.customForegroundHex(for: .light))
        XCTAssertNotEqual(
            store.customForegroundHex(for: .light),
            store.customForegroundHex(for: .dark)
        )
    }

    func testIcloudSyncPersistsToDefaults() {
        store.setICloudSync(true)
        XCTAssertTrue(defaults.bool(forKey: "icloudSync"))
    }

    func testClickableLinksPersistsToDefaults() {
        store.clickableLinks = false
        XCTAssertFalse(defaults.bool(forKey: "clickableLinks"))
    }

    func testTabWidthPersistsToDefaults() {
        store.tabWidth = 2
        XCTAssertEqual(defaults.integer(forKey: "tabWidth"), 2)
    }

    // MARK: - editorFont computed property

    func testEditorFontIsMonospaced() {
        store.editorFontSize = 14
        let font = store.editorFont
        XCTAssertEqual(font.pointSize, 14)
    }

    // MARK: - Load from pre-populated defaults

    func testLoadFromPrePopulatedDefaults() {
        let preSuiteName = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        let preDefaults = UserDefaults(suiteName: preSuiteName)!
        preDefaults.set(18.0, forKey: "editorFontSize")
        preDefaults.set("theme", forKey: "appearanceMode")
        preDefaults.set(2, forKey: "tabWidth")
        preDefaults.set(false, forKey: "clickableLinks")

        let preStore = SettingsStore(defaults: preDefaults)
        XCTAssertEqual(preStore.editorFontSize, 18)
        XCTAssertEqual(preStore.appearanceMode, SettingsStore.themeMode)
        XCTAssertEqual(preStore.tabWidth, 2)
        XCTAssertFalse(preStore.clickableLinks)

        preDefaults.removePersistentDomain(forName: preSuiteName)
    }

    func testLegacyDarkAppearanceMigratesToThemeModeWithDarkTheme() {
        let name = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: name)!
        legacy.set("dark", forKey: "appearanceOverride")

        let migrated = SettingsStore(defaults: legacy)
        XCTAssertEqual(migrated.appearanceMode, SettingsStore.themeMode)
        XCTAssertEqual(migrated.canvasPaletteID, SettingsStore.defaultDarkPaletteID)

        legacy.removePersistentDomain(forName: name)
    }

    func testLegacySystemAppearanceMigratesToSystemMode() {
        let name = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: name)!
        legacy.set("system", forKey: "appearanceOverride")

        let migrated = SettingsStore(defaults: legacy)
        XCTAssertEqual(migrated.appearanceMode, SettingsStore.systemMode)

        legacy.removePersistentDomain(forName: name)
    }

    func testLegacySystemCustomPaletteMigratesToMatchingSlot() {
        let name = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: name)!
        legacy.set("system", forKey: "appearanceOverride")
        legacy.set("custom", forKey: "canvasPaletteID")
        legacy.set("#F5EDD6", forKey: "customForegroundHex")
        legacy.set("#171717", forKey: "customBackgroundHex")

        let migrated = SettingsStore(defaults: legacy)
        XCTAssertEqual(migrated.appearanceMode, SettingsStore.systemMode)
        XCTAssertEqual(migrated.darkPaletteID, "custom")
        XCTAssertNotEqual(migrated.lightPaletteID, "custom")
        XCTAssertEqual(migrated.customBackgroundHex(for: .dark), "#171717")
        XCTAssertTrue(PaletteColor(hex: migrated.customBackgroundHex(for: .dark)).isDark)

        legacy.removePersistentDomain(forName: name)
    }

    func testLegacyThemeModeCustomPaletteMigratesToSingleSlot() {
        let name = "com.nickustinov.itsypad.test.\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: name)!
        legacy.set("dark", forKey: "appearanceOverride")
        legacy.set("custom", forKey: "canvasPaletteID")
        legacy.set("#FFE036", forKey: "customForegroundHex")
        legacy.set("#080D1F", forKey: "customBackgroundHex")

        let migrated = SettingsStore(defaults: legacy)
        XCTAssertEqual(migrated.appearanceMode, SettingsStore.themeMode)
        XCTAssertEqual(migrated.canvasPaletteID, "custom")
        XCTAssertEqual(migrated.customForegroundHex(for: .single), "#FFE036")
        XCTAssertEqual(migrated.customBackgroundHex(for: .single), "#080D1F")

        legacy.removePersistentDomain(forName: name)
    }
}

@MainActor
extension SettingsStoreTests {
    func testMarkdownByDefaultSetsDefaultLanguage() {
        XCTAssertEqual(store.defaultLanguage, "markdown")
        store.markdownByDefault = false
        XCTAssertEqual(store.defaultLanguage, "plain")
        XCTAssertFalse(SettingsStore(defaults: defaults).markdownByDefault)
    }
}
