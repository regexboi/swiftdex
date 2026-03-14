import SwiftUI
import UniformTypeIdentifiers

struct ComposerView: View {
    let threadID: String
    let initialSettings: ComposerSettingsSelection

    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var threadStore: ThreadStore

    @State private var text = ""
    @State private var attachments: [AttachmentSelection] = []
    @State private var showImporter = false
    @State private var settings = ComposerSettingsSelection(model: nil, reasoningEffort: nil, reasoningSummary: nil, sandboxMode: nil, serviceTier: nil, personality: nil)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(attachments) { attachment in
                            HStack(spacing: 6) {
                                Image(systemName: attachment.isImage ? "photo" : "doc")
                                    .foregroundStyle(attachment.isImage ? SwiftdexTheme.accent : SwiftdexTheme.info)

                                Text(attachment.url.lastPathComponent)
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(SwiftdexTheme.text)
                                    .lineLimit(1)

                                Button {
                                    attachments.removeAll { $0.id == attachment.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(SwiftdexTheme.quietText)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(SwiftdexTheme.panelMuted)
                            )
                        }
                    }
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.text)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 96, maxHeight: 160)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)

                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Ask Codex for the next step.")
                        .font(.system(size: 13, weight: .medium, design: .default))
                        .foregroundStyle(SwiftdexTheme.quietText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.08))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    Button("Attach") {
                        showImporter = true
                    }
                    .buttonStyle(AppButtonStyle(tone: .quiet))

                    SettingsControls(settings: $settings, fallbackSettings: initialSettings)

                    Spacer(minLength: 6)

                    if threadStore.thread(id: threadID)?.latestTurn?.status == .inProgress {
                        Button("Stop") {
                            Task {
                                await appModel.interruptCurrentTurn(threadID: threadID)
                            }
                        }
                        .buttonStyle(AppButtonStyle(tone: .warning))
                    }

                    Button("Send") {
                        send()
                    }
                    .buttonStyle(AppButtonStyle(tone: .primary))
                    .disabled(sendDisabled)
                    .opacity(sendDisabled ? 0.55 : 1)
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsControls(settings: $settings, fallbackSettings: initialSettings)

                    HStack(spacing: 8) {
                        Button("Attach") {
                            showImporter = true
                        }
                        .buttonStyle(AppButtonStyle(tone: .quiet))

                        if threadStore.thread(id: threadID)?.latestTurn?.status == .inProgress {
                            Button("Stop") {
                                Task {
                                    await appModel.interruptCurrentTurn(threadID: threadID)
                                }
                            }
                            .buttonStyle(AppButtonStyle(tone: .warning))
                        }

                        Spacer(minLength: 6)

                        Button("Send") {
                            send()
                        }
                        .buttonStyle(AppButtonStyle(tone: .primary))
                        .disabled(sendDisabled)
                        .opacity(sendDisabled ? 0.55 : 1)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(SwiftdexTheme.panelMuted)
        )
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        }
        .onAppear {
            settings = initialSettings
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.data, .image],
            allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            attachments.append(contentsOf: urls.map {
                AttachmentSelection(url: $0, isImage: isImageURL($0))
            })
        }
    }

    private var sendDisabled: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty
    }

    private func send() {
        let payloadText = text
        let payloadAttachments = attachments
        Task {
            await appModel.sendMessage(
                threadID: threadID,
                text: payloadText,
                attachments: payloadAttachments,
                settings: settings
            )
            text = ""
            attachments = []
        }
    }

    private func isImageURL(_ url: URL) -> Bool {
        if let type = UTType(filenameExtension: url.pathExtension) {
            return type.conforms(to: .image)
        }
        return false
    }
}
