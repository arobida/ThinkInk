import SwiftUI

@main
struct ThinkInkApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var tabStore = TabStore.shared
    @StateObject private var settings = SettingsStore.shared

    init() {
        // First of all: so that if anything below kills the process, the next
        // launch can show why it happened.
        ThinkInkInstallCrashReporter()
        CloudSyncEngine.shared.startIfEnabled()
    }

    var body: some Scene {
        WindowGroup {
            CrashReportGate {
                ContentView()
                    .environmentObject(tabStore)
                    .environmentObject(settings)
                    .preferredColorScheme(colorScheme)
                    .background(SystemAppearanceReader(settings: settings))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                CloudSyncEngine.shared.fetchChanges()
            }
        }
    }

    /// In System mode the editor follows the device, so the app takes no scheme
    /// override. In Theme mode the single theme's darkness sets the scheme so
    /// system chrome (alerts, sheets) matches the editor.
    private var colorScheme: ColorScheme? {
        settings.appearanceMode == SettingsStore.themeMode
            ? (settings.editorTheme.isDark ? .dark : .light)
            : nil
    }
}

/// Reads the device's light or dark setting from the window's trait collection.
/// Unlike the SwiftUI environment, traits are not changed by a forced
/// `preferredColorScheme`, so the value stays the device's own.
private struct SystemAppearanceReader: UIViewRepresentable {
    let settings: SettingsStore

    func makeUIView(context: Context) -> UIView {
        let view = TraitReportingView()
        view.onStyleChange = { isDark in
            settings.systemIsDark = isDark
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

private final class TraitReportingView: UIView {
    var onStyleChange: ((Bool) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: TraitReportingView, _) in
            view.onStyleChange?(view.traitCollection.userInterfaceStyle == .dark)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        onStyleChange?(traitCollection.userInterfaceStyle == .dark)
    }
}
