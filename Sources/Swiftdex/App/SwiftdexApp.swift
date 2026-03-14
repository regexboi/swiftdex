import SwiftUI

@main
struct SwiftdexApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appModel)
                .environmentObject(appModel.sessionStore)
                .environmentObject(appModel.threadIndexStore)
                .environmentObject(appModel.threadStore)
                .environmentObject(appModel.preferencesStore)
                .task {
                    await appModel.bootstrapIfNeeded()
                }
                .background(WindowAccessor(configure: configureWindow))
                .frame(minWidth: 720, minHeight: 560)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Quick Chat") {
                    appModel.startQuickChat()
                }
                .keyboardShortcut("n", modifiers: [.command])

                Button("Browse Projects") {
                    appModel.openProjectsBrowser()
                }
                .keyboardShortcut("p", modifiers: [.command])

                Button("Focus Search") {
                    NotificationCenter.default.post(name: .swiftdexFocusSearch, object: nil)
                }
                .keyboardShortcut("k", modifiers: [.command])

                Button("Settings") {
                    appModel.openSettings()
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
        }
    }

    private func configureWindow(_ window: NSWindow) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        window.isOpaque = false
        window.backgroundColor = .clear
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.collectionBehavior.insert(.moveToActiveSpace)
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.setContentSize(NSSize(width: 760, height: 620))
        window.makeKeyAndOrderFront(nil)
    }
}
