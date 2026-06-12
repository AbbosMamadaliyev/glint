//
//  GlintButton.swift
//  Glint
//
//  Primary CTA with the glint gradient, press-spring scale, glow, haptics,
//  and an inline async loading state. Plus a quieter secondary style.
//

import SwiftUI

struct GlintButton: View {
    enum Style { case primary, secondary, destructive }

    let title: String
    var icon: String? = nil
    var style: Style = .primary
    var isLoading: Bool = false
    var fullWidth: Bool = true
    let action: () -> Void

    @State private var pressed = false

    var body: some View {
        Button {
            HapticManager.tap()
            action()
        } label: {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(foreground)
                } else {
                    if let icon { Image(systemName: icon) }
                    Text(title)
                }
            }
            .font(.glintHeadline())
            .foregroundStyle(foreground)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: 56)
            .padding(.horizontal, fullWidth ? 0 : Spacing.lg)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .stroke(strokeColor, lineWidth: 1)
            )
            .shadow(color: glowColor, radius: pressed ? 8 : 18, y: pressed ? 2 : 8)
            .scaleEffect(pressed ? 0.97 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: pressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
    }

    // MARK: Styling

    @ViewBuilder private var background: some View {
        switch style {
        case .primary: GlintGradient.glintHorizontal
        case .secondary: GlintColor.surface
        case .destructive: GlintGradient.threat
        }
    }

    private var foreground: Color {
        switch style {
        case .primary, .destructive: return Color(hex: 0x05070C)
        case .secondary: return GlintColor.textPrimary
        }
    }

    private var strokeColor: Color {
        style == .secondary ? GlintColor.strokeStrong : .clear
    }

    private var glowColor: Color {
        switch style {
        case .primary: return GlintColor.glintCyan.opacity(0.45)
        case .destructive: return GlintColor.threat.opacity(0.45)
        case .secondary: return .clear
        }
    }
}

#Preview {
    ZStack {
        GlintColor.background.ignoresSafeArea()
        VStack(spacing: 16) {
            GlintButton(title: "Start Scan", icon: "viewfinder") {}
            GlintButton(title: "Restore Purchases", style: .secondary) {}
            GlintButton(title: "Loading", isLoading: true) {}
        }
        .padding()
    }
}
