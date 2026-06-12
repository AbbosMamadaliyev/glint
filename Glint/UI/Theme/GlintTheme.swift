//
//  GlintTheme.swift
//  Glint
//
//  Central design system: color tokens, typography, spacing, radii, shadows.
//  Dark-first. Signature is the cyan→indigo "glint" gradient on near-black.
//

import SwiftUI

// MARK: - Color Tokens

enum GlintColor {
    // Surfaces — app canvas is pure black; elevated tones used only for cards.
    static let background = Color(hex: 0x000000)
    static let backgroundElevated = Color(hex: 0x10121A)
    static let surface = Color(hex: 0x161924)
    static let surfaceHover = Color(hex: 0x1E2230)
    static let stroke = Color.white.opacity(0.08)
    static let strokeStrong = Color.white.opacity(0.16)

    // Text
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.62)
    static let textTertiary = Color.white.opacity(0.38)

    // Brand "glint" accent
    static let glintCyan = Color(hex: 0x1FE3D6)
    static let glintBlue = Color(hex: 0x3B82F6)
    static let glintIndigo = Color(hex: 0x6366F1)

    // Semantic state
    static let safe = Color(hex: 0x30D158)
    static let caution = Color(hex: 0xFFB020)
    static let threat = Color(hex: 0xFF453A)
}

// MARK: - Gradients

enum GlintGradient {
    /// Primary brand gradient — used on CTAs, the radar beam, key accents.
    static let glint = LinearGradient(
        colors: [GlintColor.glintCyan, GlintColor.glintBlue, GlintColor.glintIndigo],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let glintHorizontal = LinearGradient(
        colors: [GlintColor.glintCyan, GlintColor.glintIndigo],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let threat = LinearGradient(
        colors: [GlintColor.threat, Color(hex: 0xFF7A4D)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let safe = LinearGradient(
        colors: [GlintColor.safe, GlintColor.glintCyan],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Subtle top-down vignette for full-screen backgrounds.
    static let backgroundFade = LinearGradient(
        colors: [GlintColor.backgroundElevated, GlintColor.background],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Typography

extension Font {
    static func glintDisplay(_ size: CGFloat = 34) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
    static func glintTitle(_ size: CGFloat = 22) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }
    static func glintHeadline(_ size: CGFloat = 17) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }
    static func glintBody(_ size: CGFloat = 16) -> Font {
        .system(size: size, weight: .regular)
    }
    static func glintCaption(_ size: CGFloat = 13) -> Font {
        .system(size: size, weight: .medium, design: .rounded)
    }
    /// Tabular figures for live sensor readouts.
    static func glintMono(_ size: CGFloat = 48) -> Font {
        .system(size: size, weight: .bold, design: .rounded).monospacedDigit()
    }
}

// MARK: - Spacing & Layout

enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
}

enum Radius {
    static let sm: CGFloat = 10
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let pill: CGFloat = 999
}

// MARK: - Color hex helper

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - Reusable view modifiers

extension View {
    /// Soft glow halo in the given color — the core of Glint's lighting language.
    func glintGlow(_ color: Color = GlintColor.glintCyan, radius: CGFloat = 24, opacity: Double = 0.55) -> some View {
        shadow(color: color.opacity(opacity), radius: radius)
    }
}
