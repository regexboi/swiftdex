import SwiftUI

struct NewThreadSheet: View {
    let title: String
    let subtitle: String
    let initialSettings: ComposerSettingsSelection
    let onStart: (ComposerSettingsSelection) -> Void

    @State private var settings = ComposerSettingsSelection(model: nil, reasoningEffort: nil, reasoningSummary: nil, sandboxMode: nil, serviceTier: nil, personality: nil)
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AtmosphereBackground()

            GlassCard {
                VStack(alignment: .leading, spacing: 18) {
                    FormLabel(text: "Launch Thread")

                    Text(title)
                        .font(.system(size: 32, weight: .bold, design: .serif))
                        .foregroundStyle(SwiftdexTheme.text)

                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)

                    SettingsControls(settings: $settings, fallbackSettings: initialSettings)

                    HStack(spacing: 10) {
                        Button("Cancel") {
                            dismiss()
                        }
                        .buttonStyle(AppButtonStyle(tone: .secondary))

                        Spacer()

                        Button("Start Thread") {
                            onStart(settings)
                            dismiss()
                        }
                        .buttonStyle(AppButtonStyle(tone: .primary))
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
            }
            .padding(24)
        }
        .onAppear {
            settings = initialSettings
        }
        .preferredColorScheme(.dark)
    }
}
