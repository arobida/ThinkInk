#import <Foundation/Foundation.h>
#import <fcntl.h>
#import <unistd.h>
#import <signal.h>
#import <string.h>
#import <execinfo.h>

static char crashReportPath[1024];
static volatile BOOL crashReportWritten = NO;

static void WriteCrashReport(const char *text) {
    if (crashReportWritten) return;
    crashReportWritten = YES;
    int fd = open(crashReportPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    if (text != NULL) {
        ssize_t ignored = write(fd, text, strlen(text));
        (void)ignored;
    }
    close(fd);
}

static void WriteSignalReport(int sig) {
    if (crashReportWritten) return;  // keep the richer NSException report
    crashReportWritten = YES;
    const char *name =
        sig == SIGABRT ? "SIGABRT" :
        sig == SIGSEGV ? "SIGSEGV" :
        sig == SIGBUS  ? "SIGBUS"  :
        sig == SIGILL  ? "SIGILL"  :
        sig == SIGFPE  ? "SIGFPE"  : "SIGTRAP";
    int fd = open(crashReportPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    char header[128];
    int len = snprintf(header, sizeof header, "Terminated by signal %s\n", name);
    if (len > 0) {
        ssize_t ignored = write(fd, header, (size_t)len);
        (void)ignored;
    }
    void *frames[64];
    int count = backtrace(frames, 64);
    if (count > 0) backtrace_symbols_fd(frames, count, fd);
    close(fd);
}

static void SignalHandler(int sig) {
    WriteSignalReport(sig);
    signal(sig, SIG_DFL);
    raise(sig);
}

static void ExceptionHandler(NSException *exception) {
    NSMutableString *text = [NSMutableString stringWithFormat:@"%@: %@\n",
                             exception.name, exception.reason ?: @"(no reason)"];
    NSArray<NSString *> *symbols = exception.callStackSymbols;
    for (NSUInteger i = 0; i < symbols.count && i < 20; i++) {
        [text appendFormat:@"%@\n", symbols[i]];
    }
    WriteCrashReport(text.UTF8String);
}

BOOL ThinkInkPerformCatchingExceptions(NS_NOESCAPE void (^block)(void)) {
    @try {
        block();
        return YES;
    } @catch (NSException *exception) {
        NSLog(@"[ThinkInk] Caught %@: %@", exception.name, exception.reason);
        return NO;
    }
}

BOOL ThinkInkInstallCrashReporter(void) {
    if (crashReportPath[0] == '\0') {
        NSArray<NSString *> *documents =
            NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        if (documents.count == 0) return NO;
        snprintf(crashReportPath, sizeof crashReportPath, "%s/thinkink-last-crash.txt",
                 documents.firstObject.UTF8String);
    }
    // NSExceptions (CloudKit entitlement checks, unbalanced calls, …) arrive
    // here first and write name, reason and stack; the abort they end in is
    // then skipped by WriteSignalReport. Swift traps and signal kills land in
    // the signal handler directly, with a raw backtrace.
    NSSetUncaughtExceptionHandler(ExceptionHandler);
    struct sigaction action;
    memset(&action, 0, sizeof action);
    action.sa_handler = SignalHandler;
    sigemptyset(&action.sa_mask);
    sigaction(SIGABRT, &action, NULL);
    sigaction(SIGSEGV, &action, NULL);
    sigaction(SIGBUS, &action, NULL);
    sigaction(SIGILL, &action, NULL);
    sigaction(SIGFPE, &action, NULL);
    sigaction(SIGTRAP, &action, NULL);
    return YES;
}
