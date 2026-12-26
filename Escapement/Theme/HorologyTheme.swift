import SwiftUI

struct HorologyTheme: Sendable {
    let isDark: Bool

    init(colorScheme: ColorScheme) {
        self.isDark = (colorScheme == .dark)
    }

    init(isDark: Bool) {
        self.isDark = isDark
    }

    // Window & panel surfaces
    var background: Color {
        isDark ? Color(hex: 0x111214) : Color(hex: 0xF4F1EA)
    }

    var surface: Color {
        isDark ? Color(hex: 0x181A1E) : Color(hex: 0xFAF8F3)
    }

    var scopeWell: Color {
        isDark ? Color(hex: 0x0E0F12) : Color(hex: 0xFAF8F3)
    }

    var surfaceSecondary: Color {
        isDark ? Color(hex: 0x22252A) : Color(hex: 0xECE7DC)
    }

    // Inks
    var ink: Color {
        isDark ? Color(hex: 0xEFECE5) : Color(hex: 0x171614)
    }

    var inkSecondary: Color {
        isDark ? Color(hex: 0xA6A096) : Color(hex: 0x524D46)
    }

    var inkTertiary: Color {
        isDark ? Color(hex: 0x7A746B) : Color(hex: 0x7D766B)
    }

    // Rules
    var rule: Color {
        isDark ? Color(hex: 0x2A2D33) : Color(hex: 0xD6CFC1)
    }

    var ruleStrong: Color {
        isDark ? Color(hex: 0x3B3F47) : Color(hex: 0xBDB3A0)
    }

    var gridLine: Color {
        isDark ? Color.white.opacity(0.055) : Color(hex: 0xBDB3A0).opacity(0.38)
    }

    var targetLine: Color {
        accent.opacity(isDark ? 0.72 : 0.65)
    }

    // Semantic instrument accents
    var accent: Color {
        isDark ? Color(hex: 0xFF6B42) : Color(hex: 0xD44A27)
    }

    var accentSoft: Color {
        accent.opacity(isDark ? 0.16 : 0.11)
    }

    var ghost: Color {
        isDark ? Color(hex: 0x5B9BFF) : Color(hex: 0x2B6AD0)
    }

    var ghostSoft: Color {
        ghost.opacity(isDark ? 0.12 : 0.08)
    }

    var brass: Color {
        isDark ? Color(hex: 0xE0B866) : Color(hex: 0xA67E35)
    }

    var success: Color {
        isDark ? Color(hex: 0x45C486) : Color(hex: 0x1D7A4D)
    }

    var danger: Color {
        isDark ? Color(hex: 0xFF6B6B) : Color(hex: 0xC62F2F)
    }

    // Code terminal (always rich machined obsidian for syntax contrast)
    var codeSurface: Color {
        isDark ? Color(hex: 0x0C0D10) : Color(hex: 0x161513)
    }

    var codeHeader: Color {
        isDark ? Color(hex: 0x14161A) : Color(hex: 0x1E1C19)
    }

    var codeBorder: Color {
        isDark ? Color(hex: 0x32363E) : Color(hex: 0x2A2723)
    }

    var codeText: Color {
        isDark ? Color(hex: 0xEFECE5) : Color(hex: 0xEAE4D8)
    }

    var codeKeyword: Color { Color(hex: 0xFF8A65) }
    var codeSymbol: Color { Color(hex: 0x7FB2FF) }
    var codeNumber: Color { Color(hex: 0xE8C57B) }
    var codeComment: Color { Color(hex: 0x8C857A) }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

enum HorologyTypography {
    static let stageTitle = Font.system(size: 20, weight: .semibold)
    static let brand = Font.system(size: 13, weight: .bold)
    static let sectionLabel = Font.system(size: 10, weight: .semibold, design: .monospaced)
    static let presetName = Font.system(size: 12.5, weight: .medium)
    static let presetMeta = Font.system(size: 10.5, weight: .regular, design: .monospaced)
    static let body = Font.system(size: 12, weight: .medium)
    static let control = Font.system(size: 11.5, weight: .medium)
    static let readout = Font.system(size: 12, weight: .semibold, design: .monospaced)
    static let metricValue = Font.system(size: 14.5, weight: .semibold, design: .monospaced)
    static let axis = Font.system(size: 10, weight: .regular, design: .monospaced)
    static let code = Font.system(size: 11, weight: .regular, design: .monospaced)
}
