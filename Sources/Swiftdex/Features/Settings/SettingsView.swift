import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var preferencesStore: PreferencesStore
    @EnvironmentObject private var sessionStore: SessionStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 22) {
                        transcriptPreferences
                            .frame(maxWidth: .infinity, alignment: .top)
                        inheritedDefaults
                            .frame(maxWidth: .infinity, alignment: .top)
                    }

                    VStack(alignment: .leading, spacing: 22) {
                        transcriptPreferences
                        inheritedDefaults
                    }
                }

                if !sessionStore.unsupportedRequests.isEmpty || !sessionStore.unsupportedNotifications.isEmpty {
                    diagnostics
                }
            }
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }

    private var header: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Button("Back") {
                        appModel.goBack()
                    }
                    .buttonStyle(AppButtonStyle(tone: .secondary))

                    Spacer()
                }

                FormLabel(text: "Local Preferences")

                Text("Settings")
                    .font(.system(size: 40, weight: .bold, design: .serif))
                    .foregroundStyle(SwiftdexTheme.text)

                Text("These controls shape how Swiftdex presents Codex data locally. Execution defaults still inherit from `~/.codex/config.toml` unless you override them per thread.")
                    .font(.system(size: 14, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var transcriptPreferences: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(
                    title: "Transcript Behavior",
                    subtitle: "Choose how much detail expands automatically when you open a thread."
                )

                preferenceToggle(
                    title: "Expand reasoning cards by default",
                    detail: "Useful if you regularly inspect summaries and hidden reasoning metadata.",
                    value: $preferencesStore.expandReasoningByDefault
                )

                preferenceToggle(
                    title: "Expand tool and command cards by default",
                    detail: "Turn this on if you usually read command output without clicking into each step.",
                    value: $preferencesStore.expandToolsByDefault
                )
            }
        }
    }

    private var inheritedDefaults: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    SectionTitle(
                        title: "Inherited Codex Defaults",
                        subtitle: "Values read from the running Codex configuration."
                    )

                    StatusPill(
                        text: sessionStore.connectionState.rawValue.capitalized,
                        color: statusColor
                    )
                }

                settingsRow("Model", sessionStore.config?.model ?? "Unknown")
                settingsRow("Sandbox", sessionStore.config?.sandboxMode?.title ?? "Inherited")
                settingsRow("Reasoning effort", sessionStore.config?.modelReasoningEffort?.rawValue.capitalized ?? "Inherited")
                settingsRow("Reasoning summary", sessionStore.config?.modelReasoningSummary?.rawValue.capitalized ?? "Inherited")
                settingsRow("Service tier", sessionStore.config?.serviceTier?.rawValue.capitalized ?? "Inherited")
                settingsRow("Personality", sessionStore.config?.personality?.rawValue.capitalized ?? "Inherited")
            }
        }
    }

    private var diagnostics: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(
                    title: "Diagnostics",
                    subtitle: "Unsupported surfaces encountered from the server."
                )

                if !sessionStore.unsupportedRequests.isEmpty {
                    diagnosticGroup(title: "Server Requests", values: Array(Set(sessionStore.unsupportedRequests)).sorted())
                }

                if !sessionStore.unsupportedNotifications.isEmpty {
                    diagnosticGroup(title: "Notifications", values: Array(Set(sessionStore.unsupportedNotifications)).sorted())
                }
            }
        }
    }

    private func preferenceToggle(title: String, detail: String, value: Binding<Bool>) -> some View {
        InsetCard {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: value) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)
                }
                .toggleStyle(.switch)
                .tint(SwiftdexTheme.accent)

                Text(detail)
                    .font(.system(size: 12, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func settingsRow(_ label: String, _ value: String) -> some View {
        InsetCard {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(label)
                    .font(.system(size: 13, weight: .semibold, design: .default))
                    .foregroundStyle(SwiftdexTheme.mutedText)

                Spacer(minLength: 12)

                Text(value)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(SwiftdexTheme.text)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private func diagnosticGroup(title: String, values: [String]) -> some View {
        InsetCard {
            VStack(alignment: .leading, spacing: 8) {
                FormLabel(text: title)

                ForEach(values, id: \.self) { method in
                    Text(method)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.warning)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var statusColor: Color {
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
