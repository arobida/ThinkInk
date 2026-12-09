import SwiftUI

/// Reads and clears the crash report the Objective-C side writes to
/// `Documents/thinkink-last-crash.txt` when the previous run died.
enum CrashReporter {
    static var reportURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("thinkink-last-crash.txt")
    }

    static func storedReport() -> String? {
        guard let url = reportURL,
              let text = try? String(contentsOf: url, encoding: .utf8),
              !text.isEmpty else { return nil }
        return text
    }

    static func clearStoredReport() {
        guard let url = reportURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Shows the previous run's crash report instead of the app until the user
/// dismisses it, so a crash that kills the app at launch is still visible.
struct CrashReportGate<Content: View>: View {
    @ViewBuilder private let content: () -> Content
    @State private var report: String?

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
        _report = State(initialValue: CrashReporter.storedReport())
    }

    var body: some View {
        if let report {
            CrashReportView(report: report, onContinue: {
                CrashReporter.clearStoredReport()
                self.report = nil
            })
        } else {
            content()
        }
    }
}

private struct CrashReportView: View {
    let report: String
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("ThinkInk crashed last time it ran")
                .font(.headline)
            ScrollView {
                Text(report)
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            Button("Continue") { onContinue() }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
