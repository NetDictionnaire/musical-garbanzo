import SwiftUI

enum AppTheme {
    static let background = Color(hex: "#0A0A0D")
    static let surface = Color(hex: "#141419")
    static let surfaceElevated = Color(hex: "#1F1F28")
    static let border = Color(hex: "#2C2C38")
    static let accent = Color(hex: "#1DB954")          // Spotify-inspired emerald
    static let accentSecondary = Color(hex: "#4F8CFF")
    static let warning = Color(hex: "#FFD60A")
    static let danger = Color(hex: "#FF453A")
    static let textPrimary = Color(hex: "#F5F5F7")
    static let textSecondary = Color(hex: "#9A9AA8")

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
            (r, g, b, a) = (29, 185, 84, 255)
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
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

struct PulseCardModifier: ViewModifier {
    var elevated: Bool = false
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                elevated ? AppTheme.surfaceElevated : AppTheme.surface,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(AppTheme.border.opacity(0.8), lineWidth: 1)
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
