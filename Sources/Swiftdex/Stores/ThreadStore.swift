import Foundation

struct LoadedThreadState: Identifiable {
    let id: String
    var summary: CodexThread
    var turns: [LoadedTurnState]
    var version: Int = 0

    var title: String {
        summary.name ?? summary.preview.split(separator: "\n").first.map(String.init) ?? "Untitled Thread"
    }

    var latestTurn: LoadedTurnState? {
        turns.last
    }
}

struct LoadedTurnState: Identifiable {
    let id: String
    var status: TurnStatus
    var errorMessage: String?
    var items: [TranscriptItemState]
    var plan: TurnPlanState?
    var diff: String = ""
    var tokenUsage: ThreadTokenUsage?
}

struct TurnPlanState {
    let explanation: String?
    let steps: [TurnPlanStep]
}

struct TranscriptItemState: Identifiable {
    enum Kind {
        case userMessage([RawCodexUserInput])
        case agentMessage(text: String, phase: String?)
        case reasoning(summary: [String], content: [String])
        case plan(text: String)
        case commandExecution(command: String, cwd: String, output: String, status: String, exitCode: Int?)
        case fileChange(changes: [FileChangeState], status: String)
        case webSearch(query: String)
        case imageView(path: String)
        case imageGeneration(status: String, revisedPrompt: String?, result: String)
        case unsupported(label: String, details: String?)
    }

    let id: String
    var kind: Kind
}

private struct ProtocolFileChange: Decodable {
    let path: String
    let kind: ProtocolPatchKind
    let diff: String
}

private struct ProtocolPatchKind: Decodable {
    let type: String
    let movePath: String?

    enum CodingKeys: String, CodingKey {
        case type
        case movePath = "move_path"
    }
}

@MainActor
final class ThreadStore: ObservableObject {
    @Published private(set) var loadedThreads: [String: LoadedThreadState] = [:]

    func thread(id: String) -> LoadedThreadState? {
        loadedThreads[id]
    }

    func mergeSummary(_ thread: CodexThread) {
        if var existing = loadedThreads[thread.id] {
            existing.summary = thread
            existing.version += 1
            loadedThreads[thread.id] = existing
        }
    }

    func replace(with thread: CodexThread) {
        loadedThreads[thread.id] = LoadedThreadState(
            id: thread.id,
            summary: thread,
            turns: thread.turns.map(Self.makeTurnState),
            version: (loadedThreads[thread.id]?.version ?? 0) + 1
        )
    }

    func apply(_ event: AppServerNotificationEvent, summaryProvider: (String) -> CodexThread?) {
        switch event {
        case .threadStarted(let notification):
            mergeSummary(notification.thread)
        case .threadStatusChanged(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                thread.summary = CodexThread(
                    id: thread.summary.id,
                    preview: thread.summary.preview,
                    ephemeral: thread.summary.ephemeral,
                    modelProvider: thread.summary.modelProvider,
                    createdAt: thread.summary.createdAt,
                    updatedAt: Date().timeIntervalSince1970,
                    status: notification.status,
                    path: thread.summary.path,
                    cwd: thread.summary.cwd,
                    cliVersion: thread.summary.cliVersion,
                    source: thread.summary.source,
                    name: thread.summary.name,
                    turns: thread.summary.turns
                )
            }
        case .turnStarted(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                upsertTurn(notification.turn, into: &thread)
            }
        case .turnCompleted(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                upsertTurn(notification.turn, into: &thread)
            }
        case .itemStarted(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    upsertItem(Self.makeItemState(from: notification.item), into: &turn)
                }
            }
        case .itemCompleted(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    upsertItem(Self.makeItemState(from: notification.item), into: &turn)
                }
            }
        case .agentMessageDelta(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .agentMessage(let text, let phase):
                            item.kind = .agentMessage(text: text + notification.delta, phase: phase)
                        default:
                            item.kind = .agentMessage(text: notification.delta, phase: nil)
                        }
                    }
                }
            }
        case .reasoningTextDelta(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .reasoning(let summary, var content):
                            ensureCount(&content, minimum: notification.contentIndex + 1)
                            content[notification.contentIndex] += notification.delta
                            item.kind = .reasoning(summary: summary, content: content)
                        default:
                            var content = [String]()
                            ensureCount(&content, minimum: notification.contentIndex + 1)
                            content[notification.contentIndex] = notification.delta
                            item.kind = .reasoning(summary: [], content: content)
                        }
                    }
                }
            }
        case .reasoningSummaryPartAdded(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .reasoning(var summary, let content):
                            ensureCount(&summary, minimum: notification.summaryIndex + 1)
                            item.kind = .reasoning(summary: summary, content: content)
                        default:
                            var summary = [String]()
                            ensureCount(&summary, minimum: notification.summaryIndex + 1)
                            item.kind = .reasoning(summary: summary, content: [])
                        }
                    }
                }
            }
        case .reasoningSummaryTextDelta(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .reasoning(var summary, let content):
                            ensureCount(&summary, minimum: notification.summaryIndex + 1)
                            summary[notification.summaryIndex] += notification.delta
                            item.kind = .reasoning(summary: summary, content: content)
                        default:
                            var summary = [String]()
                            ensureCount(&summary, minimum: notification.summaryIndex + 1)
                            summary[notification.summaryIndex] = notification.delta
                            item.kind = .reasoning(summary: summary, content: [])
                        }
                    }
                }
            }
        case .commandOutputDelta(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .commandExecution(let command, let cwd, let output, let status, let exitCode):
                            item.kind = .commandExecution(command: command, cwd: cwd, output: output + notification.delta, status: status, exitCode: exitCode)
                        default:
                            item.kind = .commandExecution(command: "", cwd: "", output: notification.delta, status: "inProgress", exitCode: nil)
                        }
                    }
                }
            }
        case .fileChangeOutputDelta(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    updateItem(notification.itemId, in: &turn) { item in
                        switch item.kind {
                        case .fileChange(var changes, let status):
                            if changes.isEmpty {
                                changes = [FileChangeState(path: "Streaming patch", kind: "Updating", diff: notification.delta)]
                            } else {
                                var latest = changes.removeLast()
                                latest = FileChangeState(path: latest.path, kind: latest.kind, diff: latest.diff + notification.delta)
                                changes.append(latest)
                            }
                            item.kind = .fileChange(changes: changes, status: status)
                        default:
                            item.kind = .fileChange(
                                changes: [FileChangeState(path: "Streaming patch", kind: "Updating", diff: notification.delta)],
                                status: "inProgress"
                            )
                        }
                    }
                }
            }
        case .turnPlanUpdated(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    turn.plan = TurnPlanState(explanation: notification.explanation, steps: notification.plan)
                }
            }
        case .turnDiffUpdated(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    turn.diff = notification.diff
                }
            }
        case .tokenUsage(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    turn.tokenUsage = notification.tokenUsage
                }
            }
        case .error(let notification):
            updateThread(notification.threadId, summaryProvider: summaryProvider) { thread in
                updateTurn(notification.turnId, in: &thread) { turn in
                    turn.status = .failed
                    turn.errorMessage = notification.error.message
                }
            }
        case .threadArchived,
             .threadUnarchived,
             .threadNameUpdated,
             .unsupported:
            break
        }
    }

    private func updateThread(_ threadID: String, summaryProvider: (String) -> CodexThread?, mutate: (inout LoadedThreadState) -> Void) {
        var thread = loadedThreads[threadID] ?? LoadedThreadState(
            id: threadID,
            summary: summaryProvider(threadID) ?? Self.placeholderThread(id: threadID),
            turns: []
        )

        mutate(&thread)
        thread.version += 1
        loadedThreads[threadID] = thread
    }

    private func updateTurn(_ turnID: String, in thread: inout LoadedThreadState, mutate: (inout LoadedTurnState) -> Void) {
        if let index = thread.turns.firstIndex(where: { $0.id == turnID }) {
            mutate(&thread.turns[index])
            return
        }

        var turn = LoadedTurnState(id: turnID, status: .inProgress, errorMessage: nil, items: [], plan: nil)
        mutate(&turn)
        thread.turns.append(turn)
    }

    private func upsertTurn(_ turn: CodexTurn, into thread: inout LoadedThreadState) {
        let turnState = Self.makeTurnState(turn)
        if let index = thread.turns.firstIndex(where: { $0.id == turn.id }) {
            thread.turns[index] = turnState
        } else {
            thread.turns.append(turnState)
        }
    }

    private func upsertItem(_ item: TranscriptItemState, into turn: inout LoadedTurnState) {
        if let index = turn.items.firstIndex(where: { $0.id == item.id }) {
            turn.items[index] = item
        } else {
            turn.items.append(item)
        }
    }

    private func updateItem(_ itemID: String, in turn: inout LoadedTurnState, mutate: (inout TranscriptItemState) -> Void) {
        if let index = turn.items.firstIndex(where: { $0.id == itemID }) {
            mutate(&turn.items[index])
            return
        }

        var item = TranscriptItemState(id: itemID, kind: .unsupported(label: "Streaming Item", details: nil))
        mutate(&item)
        turn.items.append(item)
    }

    private static func makeTurnState(_ turn: CodexTurn) -> LoadedTurnState {
        LoadedTurnState(
            id: turn.id,
            status: turn.status,
            errorMessage: turn.error?.message,
            items: turn.items.map(makeItemState),
            plan: nil
        )
    }

    private static func makeItemState(from raw: RawCodexThreadItem) -> TranscriptItemState {
        switch raw.type {
        case "userMessage":
            let inputs = (try? raw.payload["content"]?.decode([RawCodexUserInput].self)) ?? []
            return TranscriptItemState(id: raw.id, kind: .userMessage(inputs))
        case "agentMessage":
            return TranscriptItemState(
                id: raw.id,
                kind: .agentMessage(
                    text: raw.payload["text"]?.stringValue ?? "",
                    phase: raw.payload["phase"]?.stringValue
                )
            )
        case "plan":
            return TranscriptItemState(id: raw.id, kind: .plan(text: raw.payload["text"]?.stringValue ?? ""))
        case "reasoning":
            let summary = (try? raw.payload["summary"]?.decode([String].self)) ?? []
            let content = (try? raw.payload["content"]?.decode([String].self)) ?? []
            return TranscriptItemState(id: raw.id, kind: .reasoning(summary: summary, content: content))
        case "commandExecution":
            return TranscriptItemState(
                id: raw.id,
                kind: .commandExecution(
                    command: raw.payload["command"]?.stringValue ?? "",
                    cwd: raw.payload["cwd"]?.stringValue ?? "",
                    output: raw.payload["aggregatedOutput"]?.stringValue ?? "",
                    status: raw.payload["status"]?.stringValue ?? "inProgress",
                    exitCode: raw.payload["exitCode"]?.intValue
                )
            )
        case "fileChange":
            let changes = ((try? raw.payload["changes"]?.decode([ProtocolFileChange].self)) ?? []).map {
                let kindText: String
                switch $0.kind.type {
                case "add":
                    kindText = "Added"
                case "delete":
                    kindText = "Deleted"
                case "update":
                    kindText = $0.kind.movePath == nil ? "Updated" : "Moved"
                default:
                    kindText = "Changed"
                }
                return FileChangeState(path: $0.path, kind: kindText, diff: $0.diff)
            }
            return TranscriptItemState(
                id: raw.id,
                kind: .fileChange(changes: changes, status: raw.payload["status"]?.stringValue ?? "inProgress")
            )
        case "webSearch":
            return TranscriptItemState(id: raw.id, kind: .webSearch(query: raw.payload["query"]?.stringValue ?? ""))
        case "imageView":
            return TranscriptItemState(id: raw.id, kind: .imageView(path: raw.payload["path"]?.stringValue ?? ""))
        case "imageGeneration":
            return TranscriptItemState(
                id: raw.id,
                kind: .imageGeneration(
                    status: raw.payload["status"]?.stringValue ?? "",
                    revisedPrompt: raw.payload["revisedPrompt"]?.stringValue,
                    result: raw.payload["result"]?.stringValue ?? ""
                )
            )
        default:
            return TranscriptItemState(
                id: raw.id,
                kind: .unsupported(label: raw.type, details: JSONValue.object(raw.payload).prettyPrinted)
            )
        }
    }

    private static func placeholderThread(id: String) -> CodexThread {
        CodexThread(
            id: id,
            preview: "Loading thread…",
            ephemeral: false,
            modelProvider: "openai",
            createdAt: Date().timeIntervalSince1970,
            updatedAt: Date().timeIntervalSince1970,
            status: ThreadRuntimeStatus(type: "notLoaded"),
            path: nil,
            cwd: "",
            cliVersion: "",
            source: "app-server",
            name: nil,
            turns: []
        )
    }
}

private func ensureCount(_ array: inout [String], minimum count: Int) {
    while array.count < count {
        array.append("")
    }
}
