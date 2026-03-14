import Foundation

@MainActor
final class PreferencesStore: ObservableObject {
    @Published var expandReasoningByDefault: Bool {
        didSet { UserDefaults.standard.set(expandReasoningByDefault, forKey: Self.reasoningKey) }
    }

    @Published var expandToolsByDefault: Bool {
        didSet { UserDefaults.standard.set(expandToolsByDefault, forKey: Self.toolsKey) }
    }

    private static let reasoningKey = "Swiftdex.expandReasoningByDefault"
    private static let toolsKey = "Swiftdex.expandToolsByDefault"

    init() {
        expandReasoningByDefault = UserDefaults.standard.object(forKey: Self.reasoningKey) as? Bool ?? false
        expandToolsByDefault = UserDefaults.standard.object(forKey: Self.toolsKey) as? Bool ?? true
    }

    func seedFromConfigIfNeeded(_ config: CodexConfig) {
        if UserDefaults.standard.object(forKey: Self.reasoningKey) == nil {
            expandReasoningByDefault = (config.showRawAgentReasoning ?? false) && !(config.hideAgentReasoning ?? false)
        }

        if UserDefaults.standard.object(forKey: Self.toolsKey) == nil {
            expandToolsByDefault = true
        }
    }
}
