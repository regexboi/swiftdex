import SwiftUI

struct SettingsControls: View {
    @EnvironmentObject private var sessionStore: SessionStore

    @Binding var settings: ComposerSettingsSelection
    let fallbackSettings: ComposerSettingsSelection

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) {
                modelPicker
                effortPicker
                summaryPicker
                sandboxPicker
            }

            VStack(alignment: .leading, spacing: 12) {
                modelPicker
                effortPicker
                summaryPicker
                sandboxPicker
            }
        }
    }

    private var modelPicker: some View {
        pickerField("Model") {
            Picker("Model", selection: Binding(
                get: { settings.model ?? fallbackSettings.model ?? sessionStore.config?.model ?? "" },
                set: { settings.model = $0.isEmpty ? nil : $0 }
            )) {
                Text("Inherited").tag("")
                ForEach(sessionStore.models) { model in
                    Text(model.displayName).tag(model.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private var effortPicker: some View {
        pickerField("Effort") {
            Picker("Effort", selection: Binding(
                get: { settings.reasoningEffort ?? fallbackSettings.reasoningEffort ?? .medium },
                set: { settings.reasoningEffort = $0 }
            )) {
                ForEach(ReasoningEffort.allCases) { effort in
                    Text(effort.rawValue.capitalized).tag(effort)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private var summaryPicker: some View {
        pickerField("Summary") {
            Picker("Summary", selection: Binding(
                get: { settings.reasoningSummary ?? fallbackSettings.reasoningSummary ?? .detailed },
                set: { settings.reasoningSummary = $0 }
            )) {
                ForEach(ReasoningSummary.allCases) { summary in
                    Text(summary.rawValue.capitalized).tag(summary)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private var sandboxPicker: some View {
        pickerField("Sandbox") {
            Picker("Sandbox", selection: Binding(
                get: { settings.sandboxMode ?? fallbackSettings.sandboxMode ?? .dangerFullAccess },
                set: { settings.sandboxMode = $0 }
            )) {
                ForEach(SandboxMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private func pickerField<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FormLabel(text: title)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .controlSize(.small)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(SwiftdexTheme.panelMuted)
        )
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
    }
}
