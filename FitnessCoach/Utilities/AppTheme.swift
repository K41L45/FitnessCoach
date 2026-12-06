// AppTheme.swift
// Premium design system — Dark · Red · Neon Lime

import SwiftUI

enum AppTheme {

    // MARK: - Brand Colors
    static let primaryRed       = Color(hex: "DA291C")
    static let accentOrange     = Color(hex: "FF6B35")
    static let primaryBlack     = Color(hex: "000000")
    static let primaryWhite     = Color.white

    // MARK: - Surface Colors
    static let surface          = Color(hex: "161616")
    static let surfaceElevated  = Color(hex: "1E1E1E")
    static let surfaceCard      = Color(hex: "131313")
    static let surfaceDeep      = Color(hex: "0D0D0D")
    static let glassBackground  = Color(hex: "111111")

    // MARK: - Semantic Colors
    static let success  = Color(hex: "2ECC71")
    static let warning  = Color(hex: "F1C40F")
    static let error    = Color(hex: "FF3B3B")
    static let info     = Color(hex: "5AC8FA")
    static let purple   = Color(hex: "BF5AF2")

    // MARK: - Text Colors
    static let textPrimary   = Color.white
    static let textSecondary = Color.white.opacity(0.6)
    static let textTertiary  = Color.white.opacity(0.3)
    static let textMuted     = Color(hex: "6E6E73")

    // MARK: - Gradients
    static let redGradient = LinearGradient(
        colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C"), Color(hex: "A8200D")],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    static let heroGradient = LinearGradient(
        colors: [Color(hex: "0D0D0D"), Color(hex: "1A1A1A")],
        startPoint: .top, endPoint: .bottom
    )

    static let cardGradient = LinearGradient(
        colors: [Color(hex: "1A1A1A"), Color(hex: "101010")],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    static let photoOverlay = LinearGradient(
        colors: [.black.opacity(0.85), .black.opacity(0.3), .clear],
        startPoint: .bottom, endPoint: .top
    )

    static let photoOverlayMid = LinearGradient(
        colors: [.black.opacity(0.75), .black.opacity(0.1)],
        startPoint: .bottom, endPoint: .center
    )

    // MARK: - Spacing
    enum Spacing {
        static let xs: CGFloat  = 4
        static let sm: CGFloat  = 8
        static let md: CGFloat  = 12
        static let lg: CGFloat  = 16
        static let xl: CGFloat  = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }

    // MARK: - Corner Radius
    enum Radius {
        static let sm: CGFloat   = 8
        static let md: CGFloat   = 12
        static let lg: CGFloat   = 16
        static let xl: CGFloat   = 20
        static let xxl: CGFloat  = 24
        static let full: CGFloat = 100
    }

    // MARK: - Typography
    enum Font {
        static func display(_ size: CGFloat, weight: SwiftUI.Font.Weight = .black) -> SwiftUI.Font {
            .system(size: size, weight: weight, design: .default)
        }
        static func rounded(_ size: CGFloat, weight: SwiftUI.Font.Weight = .regular) -> SwiftUI.Font {
            .system(size: size, weight: weight, design: .rounded)
        }
        static func mono(_ size: CGFloat) -> SwiftUI.Font {
            .system(size: size, weight: .bold, design: .monospaced)
        }
    }

    // MARK: - Animation
    static let spring     = Animation.spring(response: 0.4, dampingFraction: 0.75)
    static let springFast = Animation.spring(response: 0.25, dampingFraction: 0.7)
    static let easeOut    = Animation.easeOut(duration: 0.3)
    static let easeIn     = Animation.easeIn(duration: 0.2)
}

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
