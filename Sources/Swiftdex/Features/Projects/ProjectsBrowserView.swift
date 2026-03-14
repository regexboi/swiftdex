import SwiftUI

struct ProjectsBrowserView: View {
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var threadIndexStore: ThreadIndexStore
    @EnvironmentObject private var sessionStore: SessionStore

    @State private var query = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                GlassCard {
                    VStack(alignment: .leading, spacing: 16) {
                        SectionTitle(
                            title: "Available Projects",
                            subtitle: projects.isEmpty ? "No matching workspaces found." : "\(projects.count) discovered workspaces"
                        )

                        if projects.isEmpty {
                            InsetCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("No projects match the current filter.")
                                        .font(.system(size: 14, weight: .semibold, design: .default))
                                        .foregroundStyle(SwiftdexTheme.text)

                                    Text("Try a broader query or open a folder manually.")
                                        .font(.system(size: 12, weight: .medium, design: .default))
                                        .foregroundStyle(SwiftdexTheme.mutedText)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            ForEach(projects) { project in
                                ProjectRow(
                                    project: project,
                                    threadCount: threadIndexStore.threads(forProject: project.path).count
                                ) {
                                    appModel.openProject(project.path)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 18) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        headerCopy
                        Spacer(minLength: 16)
                        headerActions
                    }

                    VStack(alignment: .leading, spacing: 16) {
                        headerCopy
                        headerActions
                    }
                }

                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(SwiftdexTheme.quietText)

                    TextField("Search projects by name or path", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(SwiftdexTheme.panelMuted)
                )
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                }
            }
        }
    }

    private var headerCopy: some View {
        VStack(alignment: .leading, spacing: 10) {
            FormLabel(text: "Workspace Browser")

            Text("Projects")
                .font(.system(size: 42, weight: .bold, design: .serif))
                .foregroundStyle(SwiftdexTheme.text)

            Text("Trusted Codex roots, known thread workspaces, and folders you decide to inspect manually.")
                .font(.system(size: 14, weight: .medium, design: .default))
                .foregroundStyle(SwiftdexTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            Button("Back") {
                appModel.goBack()
            }
            .buttonStyle(AppButtonStyle(tone: .secondary))

            Button("Open Folder") {
                if let url = OpenPanel.chooseDirectory() {
                    appModel.openProject(url.path)
                }
            }
            .buttonStyle(AppButtonStyle(tone: .primary))
        }
    }

    private var projects: [ProjectRecord] {
        threadIndexStore.projects(config: sessionStore.config).filter {
            query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            $0.path.localizedCaseInsensitiveContains(query) ||
            $0.title.localizedCaseInsensitiveContains(query)
        }
    }
}
