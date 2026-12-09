#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Runs `block` and returns NO if it raised an Objective-C exception, which
/// Swift cannot catch.
///
/// Some framework calls raise instead of throwing when the signed build lacks
/// an entitlement – `CKContainer(identifier:)` without an iCloud container and
/// `registerForRemoteNotifications()` without `aps-environment` both do. Those
/// must degrade to "feature unavailable" rather than terminate the app.
BOOL ThinkInkPerformCatchingExceptions(NS_NOESCAPE void (^block)(void));

/// Writes the name, reason and stack of a fatal exception or signal to
/// `Documents/thinkink-last-crash.txt`, which the next launch surfaces in the
/// UI so the crash reason survives an app the system just killed.
BOOL ThinkInkInstallCrashReporter(void);

NS_ASSUME_NONNULL_END
