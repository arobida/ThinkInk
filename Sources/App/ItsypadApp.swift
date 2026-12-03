import SwiftUI

@main
struct ItsypadApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var tabStore = TabStore.shared
    @StateObject private var settings = SettingsStore.shared

    init() {
        // First of all: so that if anything below kills the process, the next
        // launch can show why it happened.
        ItsypadInstallCrashReporter()
        CloudSyncEngine.shared.startIfEnabled()
    }

    var body: some Scene {
        WindowGroup {
            CrashReportGate {
                ContentView()
                    .environmentObject(tabStore)
                    .environmentObject(settings)
                    .preferredColorScheme(colorScheme)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                CloudSyncEngine.shared.fetchChanges()
            }
        }
    }

    private var colorScheme: ColorScheme? {
        switch settings.appearanceOverride {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
