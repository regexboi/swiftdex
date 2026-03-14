import AppKit
import Foundation

enum OpenPanel {
    @MainActor
    static func chooseDirectory() -> URL? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Open Project"
        panel.title = "Choose a Project Folder"
        return panel.runModal() == .OK ? panel.url : nil
    }
}
