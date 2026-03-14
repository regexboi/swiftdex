import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        ZStack {
            AtmosphereBackground()

            content
                .frame(maxWidth: 900, maxHeight: .infinity, alignment: .top)
                .padding(16)
        }
        .preferredColorScheme(.dark)
        .tint(SwiftdexTheme.accent)
        .onExitCommand {
            appModel.goBack()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch appModel.currentRoute {
        case .home:
            HomeView()
        case .projects:
            ProjectsBrowserView()
        case .settings:
            SettingsView()
        case .project(let path):
            ProjectThreadsView(projectPath: path)
        case .thread(let threadID):
            ThreadDetailView(threadID: threadID)
        }
    }
}
