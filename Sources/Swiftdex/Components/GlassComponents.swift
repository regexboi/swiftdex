import AppKit
import SwiftUI

struct AtmosphereBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    SwiftdexTheme.canvas,
                    SwiftdexTheme.canvasShade,
                    Color.black.opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            SwiftdexTheme.accentWash.opacity(0.9),
                            .clear,
                            SwiftdexTheme.infoWash.opacity(0.5)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .blendMode(.screen)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            SwiftdexTheme.accent.opacity(0.24),
                            .clear
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: 260
                    )
                )
                .frame(width: 380, height: 380)
                .offset(x: -310, y: -210)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            SwiftdexTheme.info.opacity(0.16),
                            .clear
                        ],
                        center: .center,
                        startRadius: 18,
                        endRadius: 240
                    )
                )
                .frame(width: 340, height: 340)
                .offset(x: 360, y: 220)

            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(SwiftdexTheme.border.opacity(0.35), lineWidth: 1)
                .padding(12)
        }
        .ignoresSafeArea()
    }
}

struct GlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .background(
                ZStack {
                    VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)

                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    SwiftdexTheme.panel.opacity(0.95),
                                    SwiftdexTheme.panelAlt.opacity(0.82)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.08),
                                    .clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .center
                            )
                        )
                }
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.16),
                                .clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: SwiftdexTheme.shadow, radius: 18, x: 0, y: 12)
    }
}

struct InsetCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(SwiftdexTheme.panelMuted)
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            }
    }
}

enum AppButtonTone {
    case primary
    case secondary
    case quiet
    case positive
    case warning
    case danger
}

struct AppButtonStyle: ButtonStyle {
    let tone: AppButtonTone

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(background.opacity(configuration.isPressed ? 0.78 : 1))
            )
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(topHighlight, lineWidth: 1)
            }
            .shadow(color: shadow, radius: configuration.isPressed ? 4 : 8, x: 0, y: configuration.isPressed ? 2 : 6)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var foreground: Color {
        switch tone {
        case .primary, .positive, .warning, .danger:
            return .white
        case .secondary:
            return SwiftdexTheme.text
        case .quiet:
            return SwiftdexTheme.mutedText
        }
    }

    private var background: Color {
        switch tone {
        case .primary:
            return SwiftdexTheme.accentSoft
        case .secondary:
            return SwiftdexTheme.panelMuted
        case .quiet:
            return Color.white.opacity(0.03)
        case .positive:
            return SwiftdexTheme.success
        case .warning:
            return SwiftdexTheme.warning
        case .danger:
            return SwiftdexTheme.danger
        }
    }

    private var topHighlight: Color {
        switch tone {
        case .primary, .positive, .warning, .danger:
            return Color.white.opacity(0.16)
        case .secondary:
            return Color.white.opacity(0.1)
        case .quiet:
            return Color.clear
        }
    }

    private var shadow: Color {
        switch tone {
        case .primary:
            return SwiftdexTheme.accent.opacity(0.24)
        case .secondary, .quiet:
            return SwiftdexTheme.shadow.opacity(0.45)
        case .positive:
            return SwiftdexTheme.success.opacity(0.22)
        case .warning:
            return SwiftdexTheme.warning.opacity(0.22)
        case .danger:
            return SwiftdexTheme.danger.opacity(0.22)
        }
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.14))
            )
    }
}

struct SectionTitle: View {
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(SwiftdexTheme.text)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .default))
                    .foregroundStyle(SwiftdexTheme.mutedText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FormLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.1)
            .foregroundStyle(SwiftdexTheme.quietText)
    }
}

private struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
