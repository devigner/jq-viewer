import SwiftUI
import AppKit

@main
struct JQPlaygroundApp: App {
    init() {
        // Writing to jq's stdin after it exited early must not kill the app.
        signal(SIGPIPE, SIG_IGN)
        // Needed when launched via `swift run` (no Info.plist / bundle).
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        WindowGroup("JQ Playground") {
            ContentView()
        }
        .windowToolbarStyle(.unifiedCompact)
    }
}
