import SwiftUI

struct ThreadDetailView: View {
    let threadID: String

    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var threadStore: ThreadStore
    @EnvironmentObject private var threadIndexStore: ThreadIndexStore
    @EnvironmentObject private var sessionStore: SessionStore
    @EnvironmentObject private var preferencesStore: PreferencesStore

    @State private var renameText = ""
    @State private var showSteerSheet = false
    @State private var steerText = ""

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                header

                Divider()
                    .overlay(Color.white.opacity(0.08))

                transcript
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                ComposerView(
                    threadID: threadID,
                    initialSettings: ComposerSettingsSelection.seeded(from: sessionStore.config)
                )
            }
        }
        .task {
            await appModel.loadThreadIfNeeded(threadID: threadID)
            renameText = thread?.summary.name ?? ""
        }
        .sheet(isPresented: $showSteerSheet) {
            steerSheet
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    appModel.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(AppButtonStyle(tone: .quiet))

                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)

                TextField("Untitled thread", text: $renameText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .semibold, design: .default))
                    .foregroundStyle(SwiftdexTheme.text)
                    .onSubmit {
                        appModel.renameThread(threadID, to: renameText)
                    }

                Spacer(minLength: 8)

                if thread?.latestTurn?.status == .inProgress {
                    Button("Steer") {
                        showSteerSheet = true
                    }
                    .buttonStyle(AppButtonStyle(tone: .quiet))
                }

                if isArchived {
                    Button("Restore") {
                        appModel.unarchiveThread(threadID)
                    }
                    .buttonStyle(AppButtonStyle(tone: .quiet))
                } else {
                    Button("Archive") {
                        appModel.archiveThread(threadID)
                    }
                    .buttonStyle(AppButtonStyle(tone: .quiet))
                }
            }

            Text(thread?.summary.cwd ?? threadIndexStore.thread(id: threadID)?.cwd ?? "")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(SwiftdexTheme.quietText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if let thread {
                        if thread.turns.isEmpty {
                            Text("Start the conversation below.")
                                .font(.system(size: 12, weight: .medium, design: .default))
                                .foregroundStyle(SwiftdexTheme.quietText)
                                .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                        } else {
                            ForEach(thread.turns) { turn in
                                TurnSection(turn: turn)
                            }
                        }
                    } else if let error = sessionStore.lastError, !error.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Failed to load thread")
                                .font(.system(size: 14, weight: .semibold, design: .default))
                                .foregroundStyle(SwiftdexTheme.text)
                            Text(error)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(SwiftdexTheme.danger)
                        }
                        .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                    } else {
                        HStack {
                            Spacer()
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(SwiftdexTheme.accent)
                            Spacer()
                        }
                        .frame(minHeight: 160)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: thread?.version ?? 0) {
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private var thread: LoadedThreadState? {
        threadStore.thread(id: threadID)
    }

    private var isArchived: Bool {
        threadIndexStore.archivedThreads.contains(where: { $0.id == threadID })
    }

    private var statusColor: Color {
        switch thread?.summary.status.type.lowercased() {
        case "completed":
            return SwiftdexTheme.success
        case "failed":
            return SwiftdexTheme.danger
        case "interrupted":
            return SwiftdexTheme.warning
        default:
            return SwiftdexTheme.info
        }
    }

    private var steerSheet: some View {
        ZStack {
            AtmosphereBackground()

            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Steer active turn")
                        .font(.system(size: 18, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.text)

                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $steerText)
                            .font(.system(size: 13, weight: .medium, design: .default))
                            .foregroundStyle(SwiftdexTheme.text)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 120, maxHeight: 180)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(SwiftdexTheme.panelMuted)
                            )

                        if steerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Describe what should change before the turn completes.")
                                .font(.system(size: 12, weight: .medium, design: .default))
                                .foregroundStyle(SwiftdexTheme.quietText)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }

                    HStack(spacing: 8) {
                        Button("Cancel") {
                            showSteerSheet = false
                        }
                        .buttonStyle(AppButtonStyle(tone: .quiet))

                        Spacer()

                        Button("Send") {
                            let payload = steerText
                            Task {
                                await appModel.steerCurrentTurn(threadID: threadID, text: payload)
                                steerText = ""
                                showSteerSheet = false
                            }
                        }
                        .buttonStyle(AppButtonStyle(tone: .primary))
                        .disabled(steerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity(steerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                    }
                }
                .frame(maxWidth: 520, alignment: .leading)
            }
            .padding(20)
        }
        .preferredColorScheme(.dark)
    }
}

private struct TurnSection: View {
    let turn: LoadedTurnState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(turn.id)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(SwiftdexTheme.quietText)

                Spacer(minLength: 8)

                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
            }

            ForEach(turn.items) { item in
                TranscriptCard(item: item)
            }

            if let plan = turn.plan {
                TranscriptBlock(label: "Plan", accent: SwiftdexTheme.info) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let explanation = plan.explanation, !explanation.isEmpty {
                            Text(explanation)
                                .font(.system(size: 11, weight: .medium, design: .default))
                                .foregroundStyle(SwiftdexTheme.mutedText)
                        }

                        ForEach(plan.steps) { step in
                            HStack(alignment: .top, spacing: 8) {
                                Circle()
                                    .fill(color(for: step.status))
                                    .frame(width: 5, height: 5)
                                    .padding(.top, 5)
                                Text(step.step)
                                    .font(.system(size: 12, weight: .medium, design: .default))
                                    .foregroundStyle(SwiftdexTheme.text)
                            }
                        }
                    }
                }
            }

            if !turn.diff.isEmpty {
                DisclosureCard(title: "Diff", subtitle: "Live file changes", initiallyExpanded: true) {
                    Text(turn.diff)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.text)
                        .textSelection(.enabled)
                }
            }

            if let error = turn.errorMessage, !error.isEmpty {
                Text(error)
                    .font(.system(size: 11, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.danger)
            }
        }
        .padding(.top, 10)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 1)
        }
    }

    private var statusColor: Color {
        switch turn.status {
        case .completed:
            return SwiftdexTheme.success
        case .interrupted:
            return SwiftdexTheme.warning
        case .failed:
            return SwiftdexTheme.danger
        case .inProgress:
            return SwiftdexTheme.info
        }
    }

    private func color(for value: String) -> Color {
        switch value {
        case "completed":
            return SwiftdexTheme.success
        case "inProgress":
            return SwiftdexTheme.info
        default:
            return SwiftdexTheme.warning
        }
    }
}

private struct TranscriptCard: View {
    @EnvironmentObject private var preferencesStore: PreferencesStore

    let item: TranscriptItemState

    var body: some View {
        switch item.kind {
        case .userMessage(let inputs):
            TranscriptBlock(label: "User", accent: SwiftdexTheme.accent) {
                ForEach(inputs) { input in
                    switch input.type {
                    case "text":
                        Text(input.text ?? "")
                            .font(.system(size: 12, weight: .medium, design: .default))
                            .foregroundStyle(SwiftdexTheme.text)
                    case "localImage":
                        attachmentChip(title: input.path ?? "Image")
                    case "mention":
                        attachmentChip(title: input.name ?? input.path ?? "File")
                    default:
                        attachmentChip(title: input.type)
                    }
                }
            }

        case .agentMessage(let text, _):
            TranscriptBlock(label: "Assistant", accent: SwiftdexTheme.info) {
                Text(text.isEmpty ? "…" : text)
                    .font(.system(size: 12, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.text)
                    .textSelection(.enabled)
            }

        case .reasoning(let summary, let content):
            DisclosureCard(
                title: "Reasoning",
                subtitle: summary.isEmpty ? nil : summary.joined(separator: " "),
                initiallyExpanded: preferencesStore.expandReasoningByDefault
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    if !summary.isEmpty {
                        Text(summary.joined(separator: "\n"))
                            .font(.system(size: 11, weight: .medium, design: .default))
                            .foregroundStyle(SwiftdexTheme.mutedText)
                    }

                    if !content.isEmpty {
                        Text(content.joined(separator: "\n\n"))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(SwiftdexTheme.text)
                            .textSelection(.enabled)
                    }
                }
            }

        case .plan(let text):
            TranscriptBlock(label: "Plan Delta", accent: SwiftdexTheme.warning) {
                Text(text)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(SwiftdexTheme.text)
            }

        case .commandExecution(let command, let cwd, let output, let status, let exitCode):
            DisclosureCard(
                title: command,
                subtitle: cwd,
                initiallyExpanded: preferencesStore.expandToolsByDefault
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(exitCode == 0 ? SwiftdexTheme.success : SwiftdexTheme.warning)
                            .frame(width: 5, height: 5)
                        Text(status.capitalized)
                            .font(.system(size: 10, weight: .semibold, design: .default))
                            .foregroundStyle(SwiftdexTheme.quietText)
                    }

                    Text(output.isEmpty ? "Waiting for output…" : output)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.text)
                        .textSelection(.enabled)
                }
            }

        case .fileChange(let changes, let status):
            DisclosureCard(
                title: "File Changes",
                subtitle: status,
                initiallyExpanded: preferencesStore.expandToolsByDefault
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(changes) { change in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(change.kind): \(change.path)")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(SwiftdexTheme.text)
                            Text(change.diff)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(SwiftdexTheme.mutedText)
                                .textSelection(.enabled)
                        }
                    }
                }
            }

        case .webSearch(let query):
            TranscriptBlock(label: "Web Search", accent: SwiftdexTheme.info) {
                Text(query)
                    .font(.system(size: 11, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.text)
            }

        case .imageView(let path):
            TranscriptBlock(label: "Image", accent: SwiftdexTheme.accent) {
                Text(path)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(SwiftdexTheme.text)
            }

        case .imageGeneration(let status, let revisedPrompt, let result):
            TranscriptBlock(label: "Image Generation", accent: SwiftdexTheme.warning) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(status)
                        .font(.system(size: 11, weight: .semibold, design: .default))
                        .foregroundStyle(SwiftdexTheme.info)
                    if let revisedPrompt {
                        Text(revisedPrompt)
                            .font(.system(size: 11, weight: .medium, design: .default))
                            .foregroundStyle(SwiftdexTheme.mutedText)
                    }
                    Text(result)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.text)
                }
            }

        case .unsupported(let labelText, let details):
            DisclosureCard(
                title: labelText,
                subtitle: "Unsupported in v1",
                initiallyExpanded: false
            ) {
                if let details {
                    Text(details)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.quietText)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func attachmentChip(title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(SwiftdexTheme.info)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(SwiftdexTheme.panelMuted)
            )
    }
}

private struct TranscriptBlock<Content: View>: View {
    let label: String
    let accent: Color
    let content: Content

    init(label: String, accent: Color, @ViewBuilder content: () -> Content) {
        self.label = label
        self.accent = accent
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle()
                .fill(accent)
                .frame(width: 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(label.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(SwiftdexTheme.quietText)
                content
            }
        }
    }
}

private struct DisclosureCard<Content: View>: View {
    let title: String
    let subtitle: String?
    let initiallyExpanded: Bool
    let content: Content

    @State private var expanded = false

    init(
        title: String,
        subtitle: String?,
        initiallyExpanded: Bool,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.initiallyExpanded = initiallyExpanded
        self.content = content()
    }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            content
                .padding(.top, 6)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .default))
                    .foregroundStyle(SwiftdexTheme.text)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SwiftdexTheme.quietText)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
        .onAppear {
            expanded = initiallyExpanded
        }
    }
}
