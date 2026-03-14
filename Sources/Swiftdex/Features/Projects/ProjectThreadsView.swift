import SwiftUI

struct ProjectThreadsView: View {
    let projectPath: String

    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var threadIndexStore: ThreadIndexStore
    @EnvironmentObject private var sessionStore: SessionStore

    @State private var query = ""
    @State private var showNewThreadSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                GlassCard {
                    VStack(alignment: .leading, spacing: 16) {
                        SectionTitle(
                            title: "Project Threads",
                            subtitle: threads.isEmpty ? "No sessions match the current filter." : "\(threads.count) sessions in this workspace"
                        )

                        if threads.isEmpty {
                            InsetCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("No threads found for this project.")
                                        .font(.system(size: 14, weight: .semibold, design: .default))
                                        .foregroundStyle(SwiftdexTheme.text)

                                    Text("Start a new thread or clear the filter to see older sessions.")
                                        .font(.system(size: 12, weight: .medium, design: .default))
                                        .foregroundStyle(SwiftdexTheme.mutedText)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            ForEach(threads, id: \.id) { thread in
                                ThreadRow(thread: thread) {
                                    appModel.openThread(thread.id)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .task {
            await appModel.loadEffectiveConfigIfNeeded(for: projectPath)
        }
        .sheet(isPresented: $showNewThreadSheet) {
            NewThreadSheet(
                title: "Start Project Thread",
                subtitle: projectPath,
                initialSettings: appModel.settingsForPath(projectPath)
            ) { settings in
                appModel.startThread(in: projectPath, settings: settings)
            }
        }
    }

    private var header: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 18) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 20) {
                        headerCopy
                        Spacer(minLength: 12)
                        headerActions
                    }

                    VStack(alignment: .leading, spacing: 16) {
                        headerCopy
                        headerActions
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        metadataPill("Model", effectiveConfig?.model ?? "Inherited")
                        metadataPill("Effort", effectiveConfig?.modelReasoningEffort?.rawValue.capitalized ?? "Inherited")
                        metadataPill("Sandbox", effectiveConfig?.sandboxMode?.title ?? "Inherited")
                    }
                    .padding(.vertical, 2)
                }

                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(SwiftdexTheme.quietText)

                    TextField("Filter project threads", text: $query)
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
            FormLabel(text: "Project Workspace")

            Text(URL(fileURLWithPath: projectPath).lastPathComponent)
                .font(.system(size: 38, weight: .bold, design: .serif))
                .foregroundStyle(SwiftdexTheme.text)

            Text(projectPath)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(SwiftdexTheme.quietText)
                .lineLimit(2)
                .truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            Button("Back") {
                appModel.goBack()
            }
            .buttonStyle(AppButtonStyle(tone: .secondary))

            Button("New Thread") {
                showNewThreadSheet = true
            }
            .buttonStyle(AppButtonStyle(tone: .primary))
        }
    }

    private var threads: [CodexThread] {
        let base = threadIndexStore.threads(forProject: projectPath)
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return base }
        return base.filter {
            $0.preview.localizedCaseInsensitiveContains(query) ||
            ($0.name?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private var effectiveConfig: CodexConfig? {
        appModel.effectiveConfig(for: projectPath)
    }

    private func metadataPill(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            FormLabel(text: label)
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .default))
                .foregroundStyle(SwiftdexTheme.text)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SwiftdexTheme.panelMuted)
        )
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
    }
}
