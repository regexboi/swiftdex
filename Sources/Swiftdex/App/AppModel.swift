import Foundation

struct AttachmentSelection: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let isImage: Bool
}

struct ComposerSettingsSelection: Hashable {
    var model: String?
    var reasoningEffort: ReasoningEffort?
    var reasoningSummary: ReasoningSummary?
    var sandboxMode: SandboxMode?
    var serviceTier: ServiceTier?
    var personality: Personality?

    static func seeded(from config: CodexConfig?) -> ComposerSettingsSelection {
        ComposerSettingsSelection(
            model: config?.model,
            reasoningEffort: config?.modelReasoningEffort,
            reasoningSummary: config?.modelReasoningSummary,
            sandboxMode: config?.sandboxMode,
            serviceTier: config?.serviceTier,
            personality: config?.personality
        )
    }
}

enum AppRoute: Equatable {
    case home
    case projects
    case settings
    case project(String)
    case thread(String)
}

@MainActor
final class AppModel: ObservableObject {
    @Published private var routeStack: [AppRoute] = [.home]
    @Published var bootstrapCompleted = false
    @Published var searchQuery = ""
    @Published var renameDraft = ""
    @Published private(set) var effectiveConfigsByPath: [String: CodexConfig] = [:]

    let sessionStore = SessionStore()
    let threadIndexStore = ThreadIndexStore()
    let threadStore = ThreadStore()
    let preferencesStore = PreferencesStore()

    var currentRoute: AppRoute {
        routeStack.last ?? .home
    }

    func bootstrapIfNeeded() async {
        guard !bootstrapCompleted else { return }

        await sessionStore.start(
            notificationHandler: { [weak self] event in
                guard let self else { return }
                self.threadIndexStore.apply(event)
                self.threadStore.apply(event, summaryProvider: { self.threadIndexStore.thread(id: $0) })
            },
            serverRequestHandler: { [weak self] request in
                self?.sessionStore.client?.rejectServerRequest(request, message: "Swiftdex v1 does not support \(request.method)")
            },
            readyHandler: { [weak self] in
                guard let self, let client = self.sessionStore.client else { return }
                await self.threadIndexStore.reload(using: client)
                switch self.currentRoute {
                case .thread(let threadID):
                    let response = try? await client.readThread(threadID: threadID, includeTurns: true)
                    if let thread = response?.thread {
                        self.threadStore.replace(with: thread)
                        await self.loadEffectiveConfigIfNeeded(for: thread.cwd)
                    }
                case .project(let path):
                    await self.loadEffectiveConfigIfNeeded(for: path)
                case .home, .projects, .settings:
                    break
                }
            }
        )

        sessionStore.seedReasoningPreferenceIfNeeded(into: preferencesStore)
        bootstrapCompleted = true
    }

    func goHome() {
        routeStack = [.home]
    }

    func goBack() {
        guard routeStack.count > 1 else { return }
        routeStack.removeLast()
    }

    func openProject(_ path: String) {
        routeStack.append(.project(path))
        Task {
            await loadEffectiveConfigIfNeeded(for: path)
        }
    }

    func openProjectsBrowser() {
        routeStack.append(.projects)
    }

    func openSettings() {
        routeStack.append(.settings)
    }

    func openThread(_ threadID: String) {
        routeStack.append(.thread(threadID))
        Task {
            await loadThreadIfNeeded(threadID: threadID)
            if let cwd = self.threadStore.thread(id: threadID)?.summary.cwd ?? self.threadIndexStore.thread(id: threadID)?.cwd {
                await loadEffectiveConfigIfNeeded(for: cwd)
            }
        }
    }

    func loadThreadIfNeeded(threadID: String) async {
        guard threadStore.thread(id: threadID) == nil, let client = sessionStore.client else { return }

        do {
            let response = try await client.readThread(threadID: threadID, includeTurns: true)
            threadStore.replace(with: response.thread)
            await loadEffectiveConfigIfNeeded(for: response.thread.cwd)
        } catch {
            sessionStore.lastError = error.localizedDescription
        }
    }

    func startQuickChat() {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".swiftdex")

        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        } catch {
            sessionStore.lastError = error.localizedDescription
            return
        }

        Task {
            await loadEffectiveConfigIfNeeded(for: root.path)
            startThread(in: root.path, settings: settingsForPath(root.path))
        }
    }

    func startQuickChat(with settings: ComposerSettingsSelection) {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".swiftdex")

        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        } catch {
            sessionStore.lastError = error.localizedDescription
            return
        }

        Task {
            await loadEffectiveConfigIfNeeded(for: root.path)
            startThread(in: root.path, settings: settings)
        }
    }

    func startThread(in path: String, settings: ComposerSettingsSelection) {
        guard let client = sessionStore.client else { return }

        Task {
            do {
                await loadEffectiveConfigIfNeeded(for: path)
                let config = effectiveConfig(for: path)
                let response = try await client.startThread(
                    cwd: path,
                    settings: ThreadLaunchSettings(
                        model: settings.model,
                        serviceTier: settings.serviceTier,
                        approvalPolicy: config?.approvalPolicy ?? sessionStore.config?.approvalPolicy ?? .never,
                        sandboxMode: settings.sandboxMode ?? config?.sandboxMode ?? sessionStore.config?.sandboxMode,
                        personality: settings.personality
                    )
                )

                threadIndexStore.apply(.threadStarted(ThreadStartedNotification(thread: response.thread)))
                threadStore.replace(with: response.thread)
                openThread(response.thread.id)
            } catch {
                sessionStore.lastError = error.localizedDescription
            }
        }
    }

    func sendMessage(
        threadID: String,
        text: String,
        attachments: [AttachmentSelection],
        settings: ComposerSettingsSelection
    ) async {
        guard let client = sessionStore.client else { return }

        let inputs = buildInputs(text: text, attachments: attachments)
        guard !inputs.isEmpty else { return }

        let cwd = threadStore.thread(id: threadID)?.summary.cwd ?? threadIndexStore.thread(id: threadID)?.cwd

        do {
            if let cwd {
                await loadEffectiveConfigIfNeeded(for: cwd)
            }
            let config = cwd.flatMap(effectiveConfig(for:))
            _ = try await client.startTurn(
                threadID: threadID,
                workingDirectory: cwd,
                input: inputs,
                settings: TurnLaunchSettings(
                    model: settings.model,
                    serviceTier: settings.serviceTier,
                    approvalPolicy: config?.approvalPolicy ?? sessionStore.config?.approvalPolicy ?? .never,
                    sandboxPolicy: sandboxPolicy(for: settings.sandboxMode ?? config?.sandboxMode ?? sessionStore.config?.sandboxMode, cwd: cwd),
                    reasoningEffort: settings.reasoningEffort,
                    reasoningSummary: settings.reasoningSummary,
                    personality: settings.personality
                )
            )
        } catch {
            sessionStore.lastError = error.localizedDescription
        }
    }

    func interruptCurrentTurn(threadID: String) async {
        guard
            let client = sessionStore.client,
            let turnID = threadStore.thread(id: threadID)?.latestTurn?.id
        else {
            return
        }

        do {
            try await client.interruptTurn(threadID: threadID, turnID: turnID)
        } catch {
            sessionStore.lastError = error.localizedDescription
        }
    }

    func steerCurrentTurn(threadID: String, text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard
            !trimmed.isEmpty,
            let client = sessionStore.client,
            let turn = threadStore.thread(id: threadID)?.latestTurn,
            turn.status == .inProgress
        else {
            return
        }

        do {
            _ = try await client.steerTurn(
                threadID: threadID,
                expectedTurnID: turn.id,
                input: [.text(trimmed)]
            )
        } catch {
            sessionStore.lastError = error.localizedDescription
        }
    }

    func archiveThread(_ threadID: String) {
        guard let client = sessionStore.client else { return }

        Task {
            do {
                try await client.archiveThread(threadID: threadID)
            } catch {
                sessionStore.lastError = error.localizedDescription
            }
        }
    }

    func unarchiveThread(_ threadID: String) {
        guard let client = sessionStore.client else { return }

        Task {
            do {
                try await client.unarchiveThread(threadID: threadID)
            } catch {
                sessionStore.lastError = error.localizedDescription
            }
        }
    }

    func renameThread(_ threadID: String, to name: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let client = sessionStore.client else { return }

        Task {
            do {
                try await client.renameThread(threadID: threadID, name: name)
            } catch {
                sessionStore.lastError = error.localizedDescription
            }
        }
    }

    func effectiveConfig(for path: String) -> CodexConfig? {
        effectiveConfigsByPath[path] ?? sessionStore.config
    }

    func settingsForPath(_ path: String) -> ComposerSettingsSelection {
        ComposerSettingsSelection.seeded(from: effectiveConfig(for: path) ?? sessionStore.config)
    }

    func loadEffectiveConfigIfNeeded(for path: String) async {
        guard !path.isEmpty else { return }
        guard effectiveConfigsByPath[path] == nil, let client = sessionStore.client else { return }

        do {
            let response = try await client.readConfig(cwd: path)
            effectiveConfigsByPath[path] = response.config
        } catch {
            sessionStore.lastError = error.localizedDescription
        }
    }

    private func buildInputs(text: String, attachments: [AttachmentSelection]) -> [CodexUserInput] {
        var inputs: [CodexUserInput] = []
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmed.isEmpty {
            inputs.append(.text(trimmed))
        }

        for attachment in attachments {
            if attachment.isImage {
                inputs.append(.localImage(path: attachment.url.path))
            } else {
                inputs.append(.mention(name: attachment.url.lastPathComponent, path: attachment.url.path))
            }
        }

        return inputs
    }

    private func sandboxPolicy(for mode: SandboxMode?, cwd: String?) -> SandboxPolicy? {
        guard let mode else { return nil }
        let roots = cwd.map { [$0] } ?? []
        return SandboxPolicy(mode: mode, writableRoots: roots)
    }
}
