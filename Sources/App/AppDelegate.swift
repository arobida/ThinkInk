import UIKit

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // CKSyncEngine listens for CloudKit silent pushes itself, but the app
        // must register with APNs or no pushes are delivered at all.
        //
        // The call raises an uncatchable exception when the running build has
        // no `aps-environment` entitlement (a simulator build signed without a
        // provisioning profile, for instance), so it is guarded rather than
        // fatal – push delivery degrades, the app still launches.
        ThinkInkPerformCatchingExceptions {
            application.registerForRemoteNotifications()
        }
        return true
    }

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .phone && SettingsStore.shared.lockRotation {
            return .portrait
        }
        return .allButUpsideDown
    }
}
