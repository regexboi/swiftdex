import Foundation

enum AppServerNotificationEvent {
    case threadStarted(ThreadStartedNotification)
    case threadStatusChanged(ThreadStatusChangedNotification)
    case threadArchived(ThreadArchivedNotification)
    case threadUnarchived(ThreadUnarchivedNotification)
    case threadNameUpdated(ThreadNameUpdatedNotification)
    case tokenUsage(ThreadTokenUsageUpdatedNotification)
    case turnStarted(TurnStartedNotification)
    case turnCompleted(TurnCompletedNotification)
    case itemStarted(ItemLifecycleNotification)
    case itemCompleted(ItemLifecycleNotification)
    case agentMessageDelta(AgentMessageDeltaNotification)
    case reasoningTextDelta(ReasoningTextDeltaNotification)
    case reasoningSummaryPartAdded(ReasoningSummaryPartAddedNotification)
    case reasoningSummaryTextDelta(ReasoningSummaryTextDeltaNotification)
    case commandOutputDelta(CommandExecutionOutputDeltaNotification)
    case fileChangeOutputDelta(FileChangeOutputDeltaNotification)
    case turnPlanUpdated(TurnPlanUpdatedNotification)
    case turnDiffUpdated(TurnDiffUpdatedNotification)
    case error(ErrorNotification)
    case unsupported(method: String, payload: JSONValue?)
}

final class AppServerClient {
    let process: CodexServerProcess
    let transport: JSONRPCTransport

    var onNotification: ((AppServerNotificationEvent) -> Void)?
    var onServerRequest: ((JSONRPCServerRequest) -> Void)?
    var onTransportClosed: ((Error?) -> Void)?

    init(process: CodexServerProcess) {
        self.process = process
        self.transport = JSONRPCTransport(
            input: process.stdoutPipe.fileHandleForReading,
            output: process.stdinPipe.fileHandleForWriting
        )

        transport.onNotification = { [weak self] notification in
            self?.route(notification: notification)
        }

        transport.onServerRequest = { [weak self] request in
            self?.onServerRequest?(request)
        }

        transport.onClosed = { [weak self] error in
            self?.onTransportClosed?(error)
        }
    }

    func start() throws {
        try process.start()
        transport.start()
    }

    func stop() {
        transport.stop()
        process.stop()
    }

    func initialize(clientName: String, clientVersion: String) async throws -> InitializeResponse {
        try await transport.sendRequest(
            method: "initialize",
            params: InitializeParams(clientInfo: ClientInfo(name: clientName, version: clientVersion), capabilities: nil),
            responseType: InitializeResponse.self
        )
    }

    func sendInitialized() throws {
        try transport.sendNotification(method: "initialized", params: Optional<String>.none)
    }

    func readConfig(cwd: String? = nil) async throws -> ConfigReadResponse {
        try await transport.sendRequest(
            method: "config/read",
            params: ConfigReadParams(includeLayers: true, cwd: cwd),
            responseType: ConfigReadResponse.self
        )
    }

    func listModels(cursor: String? = nil, limit: Int? = 100, includeHidden: Bool? = false) async throws -> ModelListResponse {
        try await transport.sendRequest(
            method: "model/list",
            params: ModelListParams(cursor: cursor, limit: limit, includeHidden: includeHidden),
            responseType: ModelListResponse.self
        )
    }

    func listThreads(cursor: String? = nil, limit: Int? = 100, archived: Bool? = false, cwd: String? = nil, searchTerm: String? = nil) async throws -> ThreadListResponse {
        try await transport.sendRequest(
            method: "thread/list",
            params: ThreadListParams(
                cursor: cursor,
                limit: limit,
                sortKey: nil,
                modelProviders: nil,
                sourceKinds: nil,
                archived: archived,
                cwd: cwd,
                searchTerm: searchTerm
            ),
            responseType: ThreadListResponse.self
        )
    }

    func readThread(threadID: String, includeTurns: Bool = true) async throws -> ThreadReadResponse {
        try await transport.sendRequest(
            method: "thread/read",
            params: ThreadReadParams(threadId: threadID, includeTurns: includeTurns),
            responseType: ThreadReadResponse.self
        )
    }

    func startThread(cwd: String, settings: ThreadLaunchSettings) async throws -> ThreadStartResponse {
        try await transport.sendRequest(
            method: "thread/start",
            params: ThreadStartParams(
                model: settings.model,
                modelProvider: nil,
                serviceTier: settings.serviceTier,
                cwd: cwd,
                approvalPolicy: settings.approvalPolicy,
                sandbox: settings.sandboxMode,
                config: nil,
                serviceName: nil,
                baseInstructions: nil,
                developerInstructions: nil,
                personality: settings.personality,
                ephemeral: false,
                experimentalRawEvents: false,
                persistExtendedHistory: false
            ),
            responseType: ThreadStartResponse.self
        )
    }

    func startTurn(threadID: String, workingDirectory: String?, input: [CodexUserInput], settings: TurnLaunchSettings) async throws -> TurnStartResponse {
        try await transport.sendRequest(
            method: "turn/start",
            params: TurnStartParams(
                threadId: threadID,
                input: input,
                cwd: workingDirectory,
                approvalPolicy: settings.approvalPolicy,
                sandboxPolicy: settings.sandboxPolicy,
                model: settings.model,
                serviceTier: settings.serviceTier,
                effort: settings.reasoningEffort,
                summary: settings.reasoningSummary,
                personality: settings.personality
            ),
            responseType: TurnStartResponse.self
        )
    }

    func interruptTurn(threadID: String, turnID: String) async throws {
        _ = try await transport.sendRequest(
            method: "turn/interrupt",
            params: InterruptTurnParams(threadId: threadID, turnId: turnID),
            responseType: JSONValue.self
        )
    }

    func steerTurn(threadID: String, expectedTurnID: String, input: [CodexUserInput]) async throws -> TurnSteerResponse {
        try await transport.sendRequest(
            method: "turn/steer",
            params: TurnSteerParams(threadId: threadID, input: input, expectedTurnId: expectedTurnID),
            responseType: TurnSteerResponse.self
        )
    }

    func archiveThread(threadID: String) async throws {
        _ = try await transport.sendRequest(
            method: "thread/archive",
            params: ThreadArchiveParams(threadId: threadID),
            responseType: JSONValue.self
        )
    }

    func unarchiveThread(threadID: String) async throws {
        _ = try await transport.sendRequest(
            method: "thread/unarchive",
            params: ThreadUnarchiveParams(threadId: threadID),
            responseType: JSONValue.self
        )
    }

    func renameThread(threadID: String, name: String) async throws {
        _ = try await transport.sendRequest(
            method: "thread/name/set",
            params: ThreadSetNameParams(threadId: threadID, name: name),
            responseType: JSONValue.self
        )
    }

    func rejectServerRequest(_ request: JSONRPCServerRequest, message: String) {
        try? transport.sendErrorResponse(id: request.id, code: -32601, message: message)
    }

    private func route(notification: JSONRPCNotification) {
        let payload = notification.params
        let decoder = JSONDecoder()

        func decode<T: Decodable>(_ type: T.Type) -> T? {
            guard let payload else { return nil }
            return try? payload.decode(type, decoder: decoder)
        }

        switch notification.method {
        case "thread/started":
            if let decoded = decode(ThreadStartedNotification.self) {
                onNotification?(.threadStarted(decoded))
            }
        case "thread/status/changed":
            if let decoded = decode(ThreadStatusChangedNotification.self) {
                onNotification?(.threadStatusChanged(decoded))
            }
        case "thread/archived":
            if let decoded = decode(ThreadArchivedNotification.self) {
                onNotification?(.threadArchived(decoded))
            }
        case "thread/unarchived":
            if let decoded = decode(ThreadUnarchivedNotification.self) {
                onNotification?(.threadUnarchived(decoded))
            }
        case "thread/name/updated":
            if let decoded = decode(ThreadNameUpdatedNotification.self) {
                onNotification?(.threadNameUpdated(decoded))
            }
        case "thread/tokenUsage/updated":
            if let decoded = decode(ThreadTokenUsageUpdatedNotification.self) {
                onNotification?(.tokenUsage(decoded))
            }
        case "turn/started":
            if let decoded = decode(TurnStartedNotification.self) {
                onNotification?(.turnStarted(decoded))
            }
        case "turn/completed":
            if let decoded = decode(TurnCompletedNotification.self) {
                onNotification?(.turnCompleted(decoded))
            }
        case "item/started":
            if let decoded = decode(ItemLifecycleNotification.self) {
                onNotification?(.itemStarted(decoded))
            }
        case "item/completed":
            if let decoded = decode(ItemLifecycleNotification.self) {
                onNotification?(.itemCompleted(decoded))
            }
        case "item/agentMessage/delta":
            if let decoded = decode(AgentMessageDeltaNotification.self) {
                onNotification?(.agentMessageDelta(decoded))
            }
        case "item/reasoning/textDelta":
            if let decoded = decode(ReasoningTextDeltaNotification.self) {
                onNotification?(.reasoningTextDelta(decoded))
            }
        case "item/reasoning/summaryPartAdded":
            if let decoded = decode(ReasoningSummaryPartAddedNotification.self) {
                onNotification?(.reasoningSummaryPartAdded(decoded))
            }
        case "item/reasoning/summaryTextDelta":
            if let decoded = decode(ReasoningSummaryTextDeltaNotification.self) {
                onNotification?(.reasoningSummaryTextDelta(decoded))
            }
        case "item/commandExecution/outputDelta":
            if let decoded = decode(CommandExecutionOutputDeltaNotification.self) {
                onNotification?(.commandOutputDelta(decoded))
            }
        case "item/fileChange/outputDelta":
            if let decoded = decode(FileChangeOutputDeltaNotification.self) {
                onNotification?(.fileChangeOutputDelta(decoded))
            }
        case "turn/plan/updated":
            if let decoded = decode(TurnPlanUpdatedNotification.self) {
                onNotification?(.turnPlanUpdated(decoded))
            }
        case "turn/diff/updated":
            if let decoded = decode(TurnDiffUpdatedNotification.self) {
                onNotification?(.turnDiffUpdated(decoded))
            }
        case "error":
            if let decoded = decode(ErrorNotification.self) {
                onNotification?(.error(decoded))
            }
        default:
            onNotification?(.unsupported(method: notification.method, payload: payload))
        }
    }
}

struct ThreadLaunchSettings {
    let model: String?
    let serviceTier: ServiceTier?
    let approvalPolicy: ApprovalPolicy?
    let sandboxMode: SandboxMode?
    let personality: Personality?
}

struct TurnLaunchSettings {
    let model: String?
    let serviceTier: ServiceTier?
    let approvalPolicy: ApprovalPolicy?
    let sandboxPolicy: SandboxPolicy?
    let reasoningEffort: ReasoningEffort?
    let reasoningSummary: ReasoningSummary?
    let personality: Personality?
}
