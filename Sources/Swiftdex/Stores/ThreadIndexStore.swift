import Foundation

struct ProjectRecord: Identifiable, Hashable {
    let path: String

    var id: String { path }
    var title: String { URL(fileURLWithPath: path).lastPathComponent.isEmpty ? path : URL(fileURLWithPath: path).lastPathComponent }
}

@MainActor
final class ThreadIndexStore: ObservableObject {
    @Published var activeThreads: [CodexThread] = []
    @Published var archivedThreads: [CodexThread] = []
    @Published var isLoading = false

    func reload(using client: AppServerClient) async {
        isLoading = true
        defer { isLoading = false }

        do {
            activeThreads = try await loadThreadPages(using: client, archived: false)
            archivedThreads = try await loadThreadPages(using: client, archived: true)
        } catch {
            activeThreads = []
            archivedThreads = []
        }
    }

    func thread(id: String) -> CodexThread? {
        activeThreads.first(where: { $0.id == id }) ?? archivedThreads.first(where: { $0.id == id })
    }

    func threads(forProject path: String, includeArchived: Bool = true) -> [CodexThread] {
        let source = includeArchived ? activeThreads + archivedThreads : activeThreads
        return source
            .filter { $0.cwd == path }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func filteredThreads(query: String, includeArchived: Bool = true) -> [CodexThread] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = includeArchived ? activeThreads + archivedThreads : activeThreads

        guard !trimmed.isEmpty else {
            return source.sorted { $0.updatedAt > $1.updatedAt }
        }

        let lowercased = trimmed.lowercased()
        return source
            .filter {
                $0.preview.lowercased().contains(lowercased) ||
                ($0.name?.lowercased().contains(lowercased) ?? false) ||
                $0.cwd.lowercased().contains(lowercased)
            }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    func projects(config: CodexConfig?) -> [ProjectRecord] {
        var paths = Set(activeThreads.map(\.cwd) + archivedThreads.map(\.cwd))

        if let configProjects = config?.projects {
            paths.formUnion(configProjects.keys)
        }

        return paths
            .filter { !$0.isEmpty }
            .map(ProjectRecord.init(path:))
            .sorted { $0.path.localizedCaseInsensitiveCompare($1.path) == .orderedAscending }
    }

    func apply(_ event: AppServerNotificationEvent) {
        switch event {
        case .threadStarted(let notification):
            upsert(notification.thread, intoArchived: false)
        case .threadStatusChanged(let notification):
            updateThread(notification.threadId) { thread in
                thread = CodexThread(
                    id: thread.id,
                    preview: thread.preview,
                    ephemeral: thread.ephemeral,
                    modelProvider: thread.modelProvider,
                    createdAt: thread.createdAt,
                    updatedAt: Date().timeIntervalSince1970,
                    status: notification.status,
                    path: thread.path,
                    cwd: thread.cwd,
                    cliVersion: thread.cliVersion,
                    source: thread.source,
                    name: thread.name,
                    turns: thread.turns
                )
            }
        case .threadArchived(let notification):
            if let thread = removeThread(notification.threadId, fromArchived: false) {
                archivedThreads.insert(thread, at: 0)
            }
        case .threadUnarchived(let notification):
            if let thread = removeThread(notification.threadId, fromArchived: true) {
                activeThreads.insert(thread, at: 0)
            }
        case .threadNameUpdated(let notification):
            updateThread(notification.threadId) { thread in
                thread = CodexThread(
                    id: thread.id,
                    preview: thread.preview,
                    ephemeral: thread.ephemeral,
                    modelProvider: thread.modelProvider,
                    createdAt: thread.createdAt,
                    updatedAt: Date().timeIntervalSince1970,
                    status: thread.status,
                    path: thread.path,
                    cwd: thread.cwd,
                    cliVersion: thread.cliVersion,
                    source: thread.source,
                    name: notification.threadName,
                    turns: thread.turns
                )
            }
        default:
            break
        }
    }

    private func loadThreadPages(using client: AppServerClient, archived: Bool) async throws -> [CodexThread] {
        var threads: [CodexThread] = []
        var cursor: String?

        repeat {
            let response = try await client.listThreads(cursor: cursor, limit: 100, archived: archived)
            threads.append(contentsOf: response.data)
            cursor = response.nextCursor
        } while cursor != nil

        return threads.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func upsert(_ thread: CodexThread, intoArchived archived: Bool) {
        if archived {
            archivedThreads.removeAll { $0.id == thread.id }
            archivedThreads.insert(thread, at: 0)
            activeThreads.removeAll { $0.id == thread.id }
        } else {
            activeThreads.removeAll { $0.id == thread.id }
            activeThreads.insert(thread, at: 0)
            archivedThreads.removeAll { $0.id == thread.id }
        }
    }

    private func removeThread(_ id: String, fromArchived archived: Bool) -> CodexThread? {
        if archived {
            guard let index = archivedThreads.firstIndex(where: { $0.id == id }) else { return nil }
            return archivedThreads.remove(at: index)
        }

        guard let index = activeThreads.firstIndex(where: { $0.id == id }) else { return nil }
        return activeThreads.remove(at: index)
    }

    private func updateThread(_ id: String, mutate: (inout CodexThread) -> Void) {
        if let index = activeThreads.firstIndex(where: { $0.id == id }) {
            mutate(&activeThreads[index])
        } else if let index = archivedThreads.firstIndex(where: { $0.id == id }) {
            mutate(&archivedThreads[index])
        }
    }
}
