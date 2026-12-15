import SwiftUI
import AppKit

@main
struct JQPlaygroundApp: App {
    @StateObject private var tabs = TabStore()

    init() {
        // Writing to jq's stdin after it exited early must not kill the app.
        signal(SIGPIPE, SIG_IGN)
        // The app has its own tabs; hide the system's window tab menu items.
        NSWindow.allowsAutomaticWindowTabbing = false
        // Needed when launched via `swift run` (no Info.plist / bundle).
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    }

    var body: some Scene {
        // A single window: all windows would otherwise show and persist the same tabs.
        Window("JQ Playground", id: "main") {
            ContentView(tabs: tabs)
        }
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Tab") { tabs.addTab() }
                    .keyboardShortcut("t", modifiers: .command)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Close Tab", action: closeTab)
                    .keyboardShortcut("w", modifiers: .command)
                Button("Close Window") { NSApp.mainWindow?.performClose(nil) }
                    .keyboardShortcut("w", modifiers: [.command, .shift])
            }
            CommandGroup(before: .windowList) {
                // Never disabled: that state can go stale and swallow the shortcut.
                // With a single tab these do nothing.
                Button("Show Next Tab") { tabs.selectTab(offset: 1) }
                    .keyboardShortcut(.tab, modifiers: .control)
                Button("Show Previous Tab") { tabs.selectTab(offset: -1) }
                    .keyboardShortcut(.tab, modifiers: [.control, .shift])
                Divider()
            }
        }
    }

    /// ⌘W closes the current tab, or the window when it's the last one.
    private func closeTab() {
        guard let window = NSApp.mainWindow, nil == window.attachedSheet else { return }
        guard true == tabs.hasMultipleTabs else {
            window.performClose(nil)
            return
        }
        tabs.close(tabs.selected)
    }
}
