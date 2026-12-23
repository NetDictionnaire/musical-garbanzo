import SwiftUI
import UIKit

enum AppTheme {
    private static var tm: ThemeManager { ThemeManager.shared }

    static var background: Color { tm.backgroundColor }
    static var surface: Color { tm.surfaceColor }
    static var surfaceElevated: Color { tm.surfaceElevatedColor }
    static var card: Color { tm.cardColor }
    static var border: Color { tm.borderColor }
    static var accent: Color { tm.accentColor }
    static var accentForeground: Color { tm.accentForegroundColor }
    static var buttonPrimaryBg: Color { tm.buttonPrimaryBg }
    static var buttonPrimaryFg: Color { tm.buttonPrimaryFg }
    static var accentSecondary: Color { Color(hex: "#4F8CFF") }
    static var warning: Color { Color(hex: "#F59E0B") }
    static var danger: Color { Color(hex: "#EF4444") }
    static var textPrimary: Color { tm.textPrimaryColor }
    static var textSecondary: Color { tm.textSecondaryColor }
    static var isDark: Bool { tm.isDarkBackground }

    static let curatedBackgroundSwatches: [String] = [
        "#1DB954", "#0D7A5F", "#1D4ED8", "#4F46E5",
        "#7C3AED", "#DB2777", "#DC2626", "#EA580C",
        "#D97706", "#0891B2", "#334155", "#141419"
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b, a) = (int >> 16, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = (int >> 24, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (21, 24, 34, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    var toHex: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int(max(0, min(255, (r * 255).rounded())))
        let gi = Int(max(0, min(255, (g * 255).rounded())))
        let bi = Int(max(0, min(255, (b * 255).rounded())))
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    /// Relative perceptual luminance (`0` = black, `1` = white)
    var luminance: Double {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)
    }

    func blended(with other: Color, amount: CGFloat) -> Color {
        let t = max(0, min(1, amount))
        let u1 = UIColor(self)
        let u2 = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        u1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        u2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return Color(
            .sRGB,
            red: Double(r1 + (r2 - r1) * t),
            green: Double(g1 + (g2 - g1) * t),
            blue: Double(b1 + (b2 - b1) * t),
            opacity: Double(a1 + (a2 - a1) * t)
        )
    }
}

struct PulseCardModifier: ViewModifier {
    var elevated: Bool = false
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        let dark = AppTheme.isDark
        content
            .padding(padding)
            .background(
                elevated ? AppTheme.card : AppTheme.surfaceElevated.opacity(dark ? 0.9 : 0.75),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(AppTheme.border, lineWidth: 1)
            )
            .shadow(
                color: dark ? .clear : Color.black.opacity(elevated ? 0.06 : 0.03),
                radius: elevated ? 14 : 6,
                x: 0,
                y: elevated ? 5 : 2
            )
    }
}

extension View {
    func pulseCard(elevated: Bool = false, padding: CGFloat = 14) -> some View {
        modifier(PulseCardModifier(elevated: elevated, padding: padding))
    }

    func pulsePill(background: Color, foreground: Color, border: Color? = nil) -> some View {
        self
            .font(.caption2.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
            .overlay {
                if let border {
                    Capsule().strokeBorder(border, lineWidth: 1)
                }
            }
    }
}
