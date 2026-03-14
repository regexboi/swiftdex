import Foundation

struct ClientInfo: Encodable {
    let name: String
    let version: String
}

struct InitializeParams: Encodable {
    let clientInfo: ClientInfo
    let capabilities: JSONValue?
}

struct InitializeResponse: Decodable {
    let userAgent: String
}

struct ConfigReadParams: Encodable {
    let includeLayers: Bool
    let cwd: String?
}

struct ConfigReadResponse: Decodable {
    let config: CodexConfig
}

struct CodexConfig: Decodable {
    let model: String?
    let approvalPolicy: ApprovalPolicy?
    let sandboxMode: SandboxMode?
    let modelReasoningEffort: ReasoningEffort?
    let modelReasoningSummary: ReasoningSummary?
    let serviceTier: ServiceTier?
    let personality: Personality?
    let showRawAgentReasoning: Bool?
    let hideAgentReasoning: Bool?
    let projects: [String: ProjectTrust]?

    enum CodingKeys: String, CodingKey {
        case model
        case approvalPolicy = "approval_policy"
        case sandboxMode = "sandbox_mode"
        case modelReasoningEffort = "model_reasoning_effort"
        case modelReasoningSummary = "model_reasoning_summary"
        case serviceTier = "service_tier"
        case personality
        case showRawAgentReasoning = "show_raw_agent_reasoning"
        case hideAgentReasoning = "hide_agent_reasoning"
        case projects
    }
}

struct ProjectTrust: Decodable {
    let trustLevel: String?

    enum CodingKeys: String, CodingKey {
        case trustLevel = "trust_level"
    }
}

struct ModelListParams: Encodable {
    let cursor: String?
    let limit: Int?
    let includeHidden: Bool?
}

struct ModelListResponse: Decodable {
    let data: [CodexModel]
    let nextCursor: String?
}

struct CodexModel: Decodable, Identifiable {
    let id: String
    let model: String
    let displayName: String
    let description: String
    let supportedReasoningEfforts: [SupportedReasoningEffort]
    let defaultReasoningEffort: ReasoningEffort?
    let inputModalities: [String]
    let supportsPersonality: Bool
    let isDefault: Bool
}

struct SupportedReasoningEffort: Decodable, Identifiable {
    let reasoningEffort: ReasoningEffort
    let description: String

    var id: String { reasoningEffort.rawValue }
}

struct ThreadListParams: Encodable {
    let cursor: String?
    let limit: Int?
    let sortKey: String?
    let modelProviders: [String]?
    let sourceKinds: [String]?
    let archived: Bool?
    let cwd: String?
    let searchTerm: String?
}

struct ThreadListResponse: Decodable {
    let data: [CodexThread]
    let nextCursor: String?
}

struct ThreadReadParams: Encodable {
    let threadId: String
    let includeTurns: Bool
}

struct ThreadReadResponse: Decodable {
    let thread: CodexThread
}

struct ThreadStartParams: Encodable {
    let model: String?
    let modelProvider: String?
    let serviceTier: ServiceTier?
    let cwd: String?
    let approvalPolicy: ApprovalPolicy?
    let sandbox: SandboxMode?
    let config: [String: JSONValue]?
    let serviceName: String?
    let baseInstructions: String?
    let developerInstructions: String?
    let personality: Personality?
    let ephemeral: Bool?
    let experimentalRawEvents: Bool
    let persistExtendedHistory: Bool
}

struct ThreadStartResponse: Decodable {
    let thread: CodexThread
    let model: String
    let cwd: String
    let reasoningEffort: ReasoningEffort?

    enum CodingKeys: String, CodingKey {
        case thread
        case model
        case cwd
        case reasoningEffort
    }
}

struct TurnStartParams: Encodable {
    let threadId: String
    let input: [CodexUserInput]
    let cwd: String?
    let approvalPolicy: ApprovalPolicy?
    let sandboxPolicy: SandboxPolicy?
    let model: String?
    let serviceTier: ServiceTier?
    let effort: ReasoningEffort?
    let summary: ReasoningSummary?
    let personality: Personality?
}

struct TurnStartResponse: Decodable {
    let turn: CodexTurn
}

struct TurnSteerParams: Encodable {
    let threadId: String
    let input: [CodexUserInput]
    let expectedTurnId: String
}

struct TurnSteerResponse: Decodable {
    let turnId: String
}

struct ThreadArchiveParams: Encodable {
    let threadId: String
}

struct ThreadUnarchiveParams: Encodable {
    let threadId: String
}

struct ThreadSetNameParams: Encodable {
    let threadId: String
    let name: String
}

struct InterruptTurnParams: Encodable {
    let threadId: String
    let turnId: String
}

struct CodexThread: Decodable, Identifiable, Hashable {
    let id: String
    let preview: String
    let ephemeral: Bool
    let modelProvider: String
    let createdAt: TimeInterval
    let updatedAt: TimeInterval
    let status: ThreadRuntimeStatus
    let path: String?
    let cwd: String
    let cliVersion: String
    let source: String
    let name: String?
    let turns: [CodexTurn]
}

struct ThreadRuntimeStatus: Decodable, Hashable {
    let type: String
}

struct CodexTurn: Decodable, Identifiable, Hashable {
    let id: String
    let items: [RawCodexThreadItem]
    let status: TurnStatus
    let error: TurnErrorInfo?
}

struct TurnErrorInfo: Decodable, Hashable {
    let message: String
    let additionalDetails: String?

    enum CodingKeys: String, CodingKey {
        case message
        case additionalDetails
    }
}

struct RawCodexThreadItem: Decodable, Identifiable, Hashable {
    let id: String
    let type: String
    let payload: [String: JSONValue]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        var payload: [String: JSONValue] = [:]
        var identifier = UUID().uuidString
        var itemType = "unknown"

        for key in container.allKeys {
            let value = try container.decode(JSONValue.self, forKey: key)
            switch key.stringValue {
            case "id":
                identifier = value.stringValue ?? identifier
            case "type":
                itemType = value.stringValue ?? itemType
            default:
                payload[key.stringValue] = value
            }
        }

        self.id = identifier
        self.type = itemType
        self.payload = payload
    }
}

struct RawCodexUserInput: Decodable, Hashable, Identifiable {
    let id = UUID()
    let type: String
    let text: String?
    let path: String?
    let name: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case type
        case text
        case path
        case name
        case url
    }
}

enum CodexUserInput: Encodable, Hashable {
    case text(String)
    case localImage(path: String)
    case mention(name: String, path: String)

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKey.self)

        switch self {
        case .text(let text):
            try container.encode("text", forKey: DynamicCodingKey("type"))
            try container.encode(text, forKey: DynamicCodingKey("text"))
            try container.encode([JSONValue](), forKey: DynamicCodingKey("text_elements"))
        case .localImage(let path):
            try container.encode("localImage", forKey: DynamicCodingKey("type"))
            try container.encode(path, forKey: DynamicCodingKey("path"))
        case .mention(let name, let path):
            try container.encode("mention", forKey: DynamicCodingKey("type"))
            try container.encode(name, forKey: DynamicCodingKey("name"))
            try container.encode(path, forKey: DynamicCodingKey("path"))
        }
    }
}

enum SandboxMode: String, Codable, CaseIterable, Identifiable {
    case readOnly = "read-only"
    case workspaceWrite = "workspace-write"
    case dangerFullAccess = "danger-full-access"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .readOnly:
            return "Read Only"
        case .workspaceWrite:
            return "Workspace Write"
        case .dangerFullAccess:
            return "Danger Full Access"
        }
    }
}

enum ApprovalPolicy: Codable, Hashable {
    case untrusted
    case onFailure
    case onRequest
    case never
    case reject

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            switch string {
            case "untrusted":
                self = .untrusted
            case "on-failure":
                self = .onFailure
            case "on-request":
                self = .onRequest
            case "never":
                self = .never
            default:
                self = .never
            }
        } else {
            self = .reject
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .untrusted:
            try container.encode("untrusted")
        case .onFailure:
            try container.encode("on-failure")
        case .onRequest:
            try container.encode("on-request")
        case .never:
            try container.encode("never")
        case .reject:
            try container.encode(["reject": ["sandbox_approval": true, "rules": true, "request_permissions": true, "mcp_elicitations": true]])
        }
    }
}

enum ReasoningEffort: String, Codable, CaseIterable, Identifiable {
    case none
    case minimal
    case low
    case medium
    case high
    case xhigh

    var id: String { rawValue }
}

enum ReasoningSummary: String, Codable, CaseIterable, Identifiable {
    case auto
    case concise
    case detailed
    case none

    var id: String { rawValue }
}

enum Personality: String, Codable, CaseIterable, Identifiable {
    case none
    case friendly
    case pragmatic

    var id: String { rawValue }
}

enum ServiceTier: String, Codable, CaseIterable, Identifiable {
    case fast
    case flex

    var id: String { rawValue }
}

enum TurnStatus: String, Codable, Hashable {
    case completed
    case interrupted
    case failed
    case inProgress
}

struct SandboxPolicy: Encodable, Hashable {
    let mode: SandboxMode
    let writableRoots: [String]

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DynamicCodingKey.self)

        switch mode {
        case .dangerFullAccess:
            try container.encode("dangerFullAccess", forKey: DynamicCodingKey("type"))
        case .readOnly:
            try container.encode("readOnly", forKey: DynamicCodingKey("type"))
            try container.encode(
                ["type": JSONValue.string("fullAccess")],
                forKey: DynamicCodingKey("access")
            )
            try container.encode(true, forKey: DynamicCodingKey("networkAccess"))
        case .workspaceWrite:
            try container.encode("workspaceWrite", forKey: DynamicCodingKey("type"))
            try container.encode(writableRoots, forKey: DynamicCodingKey("writableRoots"))
            try container.encode(
                ["type": JSONValue.string("fullAccess")],
                forKey: DynamicCodingKey("readOnlyAccess")
            )
            try container.encode(true, forKey: DynamicCodingKey("networkAccess"))
            try container.encode(false, forKey: DynamicCodingKey("excludeTmpdirEnvVar"))
            try container.encode(false, forKey: DynamicCodingKey("excludeSlashTmp"))
        }
    }
}

struct ThreadStartedNotification: Decodable {
    let thread: CodexThread
}

struct ThreadStatusChangedNotification: Decodable {
    let threadId: String
    let status: ThreadRuntimeStatus
}

struct ThreadArchivedNotification: Decodable {
    let threadId: String
}

struct ThreadUnarchivedNotification: Decodable {
    let threadId: String
}

struct ThreadNameUpdatedNotification: Decodable {
    let threadId: String
    let threadName: String?
}

struct TurnStartedNotification: Decodable {
    let threadId: String
    let turn: CodexTurn
}

struct TurnCompletedNotification: Decodable {
    let threadId: String
    let turn: CodexTurn
}

struct ItemLifecycleNotification: Decodable {
    let item: RawCodexThreadItem
    let threadId: String
    let turnId: String
}

struct AgentMessageDeltaNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let delta: String
}

struct ReasoningTextDeltaNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let delta: String
    let contentIndex: Int
}

struct ReasoningSummaryPartAddedNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let summaryIndex: Int
}

struct ReasoningSummaryTextDeltaNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let delta: String
    let summaryIndex: Int
}

struct CommandExecutionOutputDeltaNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let delta: String
}

struct FileChangeOutputDeltaNotification: Decodable {
    let threadId: String
    let turnId: String
    let itemId: String
    let delta: String
}

struct TurnPlanUpdatedNotification: Decodable {
    let threadId: String
    let turnId: String
    let explanation: String?
    let plan: [TurnPlanStep]
}

struct TurnPlanStep: Decodable, Hashable, Identifiable {
    let step: String
    let status: String

    var id: String { step }
}

struct TurnDiffUpdatedNotification: Decodable {
    let threadId: String
    let turnId: String
    let diff: String
}

struct TokenUsageBreakdown: Decodable, Hashable {
    let totalTokens: Int
    let inputTokens: Int
    let cachedInputTokens: Int
    let outputTokens: Int
    let reasoningOutputTokens: Int
}

struct ThreadTokenUsage: Decodable, Hashable {
    let total: TokenUsageBreakdown
    let last: TokenUsageBreakdown
    let modelContextWindow: Int?
}

struct ThreadTokenUsageUpdatedNotification: Decodable {
    let threadId: String
    let turnId: String
    let tokenUsage: ThreadTokenUsage
}

struct ErrorNotification: Decodable {
    let error: TurnErrorInfo
    let willRetry: Bool
    let threadId: String
    let turnId: String
}

struct FileChangeState: Hashable, Identifiable {
    let id = UUID()
    let path: String
    let kind: String
    let diff: String
}

struct DynamicCodingKey: CodingKey, Hashable {
    let stringValue: String
    let intValue: Int?

    init(_ string: String) {
        self.stringValue = string
        self.intValue = nil
    }

    init?(stringValue: String) {
        self.init(stringValue)
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}
