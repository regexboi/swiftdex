import SwiftUI

enum SwiftdexTheme {
    static let canvas = Color(hex: 0x0A0616)
    static let canvasShade = Color(hex: 0x130A25)
    static let panel = Color(hex: 0x24123F, alpha: 0.68)
    static let panelAlt = Color(hex: 0x311754, alpha: 0.54)
    static let panelMuted = Color(hex: 0x1A1030, alpha: 0.52)
    static let border = Color(hex: 0x8A63B5, alpha: 0.16)
    static let borderStrong = Color(hex: 0xB98CFF, alpha: 0.26)

    static let accent = Color(hex: 0xBF69FF)
    static let accentSoft = Color(hex: 0x8E52F3)
    static let accentWash = Color(hex: 0x522A82, alpha: 0.46)

    static let info = Color(hex: 0x7AB6FF)
    static let infoWash = Color(hex: 0x244E83, alpha: 0.4)
    static let success = Color(hex: 0x46D99B)
    static let successWash = Color(hex: 0x154E3A, alpha: 0.4)
    static let warning = Color(hex: 0xFFB25C)
    static let warningWash = Color(hex: 0x6A3A13, alpha: 0.4)
    static let danger = Color(hex: 0xFF6A95)
    static let dangerWash = Color(hex: 0x6A1836, alpha: 0.4)

    static let text = Color(hex: 0xF5EEFF)
    static let mutedText = Color(hex: 0xB7A7D7)
    static let quietText = Color(hex: 0x8B7DAE)
    static let shadow = Color.black.opacity(0.38)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
