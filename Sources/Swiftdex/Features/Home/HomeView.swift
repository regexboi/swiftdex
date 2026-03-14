import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var threadIndexStore: ThreadIndexStore

    @FocusState private var searchFocused: Bool
    @State private var showQuickChatSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            searchPanel

            if trimmedQuery.isEmpty {
                launcherPanel
            } else {
                searchResultsPanel
            }

            Spacer(minLength: 0)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                searchFocused = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .swiftdexFocusSearch)) { _ in
            searchFocused = true
        }
        .sheet(isPresented: $showQuickChatSheet) {
            NewThreadSheet(
                title: "Start Quick Chat",
                subtitle: "Launch a workspace rooted at ~/.swiftdex without leaving the launcher.",
                initialSettings: appModel.settingsForPath(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".swiftdex").path)
            ) { settings in
                appModel.startQuickChat(with: settings)
            }
        }
    }

    private var searchPanel: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SwiftdexTheme.quietText)

                    TextField("Search threads and projects", text: $appModel.searchQuery)
                        .focused($searchFocused)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)

                    if !trimmedQuery.isEmpty {
                        Button {
                            appModel.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(SwiftdexTheme.quietText)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Clear search")
                    }

                    Circle()
                        .fill(connectionColor)
                        .frame(width: 8, height: 8)
                        .accessibilityLabel(sessionStore.connectionState.rawValue.capitalized)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(SwiftdexTheme.panelMuted)
                )
                .overlay(alignment: .top) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                }

                Text(trimmedQuery.isEmpty ? "Jump into a thread, project, or start a new chat." : "Top matches")
                    .font(.system(size: 10, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.quietText)
            }
        }
    }

    private var launcherPanel: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                FormLabel(text: "Actions")

                VStack(alignment: .leading, spacing: 8) {
                    launcherRow(
                        title: "New Chat",
                        detail: "Quick chat in ~/.swiftdex",
                        systemImage: "plus"
                    ) {
                        showQuickChatSheet = true
                    }

                    launcherRow(
                        title: "Projects",
                        detail: "\(threadIndexStore.projects(config: sessionStore.config).count) known workspaces",
                        systemImage: "folder"
                    ) {
                        appModel.openProjectsBrowser()
                    }

                    launcherRow(
                        title: "Settings",
                        detail: "Transcript and local defaults",
                        systemImage: "slider.horizontal.3"
                    ) {
                        appModel.openSettings()
                    }
                }
            }
        }
    }

    private var searchResultsPanel: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                if filteredThreads.isEmpty && filteredProjects.isEmpty {
                    compactEmpty("No threads or projects match this search.")
                } else {
                    if !filteredThreads.isEmpty {
                        FormLabel(text: "Threads")
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(filteredThreads, id: \.id) { thread in
                                CompactThreadRow(thread: thread) {
                                    appModel.openThread(thread.id)
                                }
                            }
                        }
                    }

                    if !filteredProjects.isEmpty {
                        FormLabel(text: "Projects")
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(filteredProjects, id: \.id) { project in
                                CompactProjectRow(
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
        }
    }

    private func launcherRow(title: String, detail: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SwiftdexTheme.accent)
                    .frame(width: 14)

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)
                    Text(detail)
                        .font(.system(size: 10, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.quietText)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SwiftdexTheme.panelMuted)
            )
        }
        .buttonStyle(.plain)
    }

    private func compactEmpty(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .default))
            .foregroundStyle(SwiftdexTheme.mutedText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }

    private var trimmedQuery: String {
        appModel.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredThreads: [CodexThread] {
        Array(threadIndexStore.filteredThreads(query: trimmedQuery, includeArchived: false).prefix(5))
    }

    private var filteredProjects: [ProjectRecord] {
        Array(
            threadIndexStore.projects(config: sessionStore.config)
                .filter {
                    trimmedQuery.isEmpty ||
                    $0.path.localizedCaseInsensitiveContains(trimmedQuery) ||
                    $0.title.localizedCaseInsensitiveContains(trimmedQuery)
                }
                .prefix(5)
        )
    }

    private var connectionColor: Color {
        switch sessionStore.connectionState {
        case .idle, .starting, .reconnecting:
            return SwiftdexTheme.warning
        case .ready:
            return SwiftdexTheme.success
        case .failed:
            return SwiftdexTheme.danger
        }
    }
}

struct ThreadRow: View {
    let thread: CodexThread
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(thread.name ?? previewTitle)
                        .font(.system(size: 13, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)
                        .lineLimit(1)

                    Text(thread.preview)
                        .font(.system(size: 11, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.mutedText)
                        .lineLimit(2)

                    Text(thread.cwd)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.quietText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    StatusPill(text: thread.status.type.capitalized, color: statusColor(for: thread.status.type))
                    Text(relativeDate(from: thread.updatedAt))
                        .font(.system(size: 10, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.quietText)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SwiftdexTheme.panelMuted)
            )
        }
        .buttonStyle(.plain)
    }

    private var previewTitle: String {
        thread.preview.split(separator: "\n").first.map(String.init) ?? "Untitled Thread"
    }
}

struct ProjectRow: View {
    let project: ProjectRecord
    let threadCount: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.title)
                        .font(.system(size: 13, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)
                        .lineLimit(1)

                    Text(project.path)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.quietText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                StatusPill(
                    text: threadCount == 1 ? "1 thread" : "\(threadCount) threads",
                    color: SwiftdexTheme.info
                )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SwiftdexTheme.panelMuted)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CompactThreadRow: View {
    let thread: CodexThread
    let action: () -> Void

    var body: some View {
        ThreadRow(thread: thread, action: action)
    }
}

private struct CompactProjectRow: View {
    let project: ProjectRecord
    let threadCount: Int
    let action: () -> Void

    var body: some View {
        ProjectRow(project: project, threadCount: threadCount, action: action)
    }
}

private func statusColor(for status: String) -> Color {
    switch status.lowercased() {
    case "completed", "ready":
        return SwiftdexTheme.success
    case "failed":
        return SwiftdexTheme.danger
    case "interrupted":
        return SwiftdexTheme.warning
    default:
        return SwiftdexTheme.info
    }
}

func relativeDate(from timestamp: TimeInterval) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.unitsStyle = .short
    return formatter.localizedString(for: Date(timeIntervalSince1970: timestamp), relativeTo: .now)
}
