//
//  ScanModeCard.swift
//  Glint
//
//  Tile in the dashboard grid for a single detection mode. Animates a press
//  spring and shows a "Soon" lock for modes not yet shipped.
//

import SwiftUI

struct ScanModeCard: View {
    let mode: ScanMode
    let action: () -> Void

    @State private var pressed = false

    var body: some View {
        Button {
            HapticManager.select()
            action()
        } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ZStack {
                    Circle()
                        .fill(mode.accent.opacity(0.16))
                        .frame(width: 48, height: 48)
                    Image(systemName: mode.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(mode.accent)
                }
                .glintGlow(mode.accent, radius: 12, opacity: 0.35)

                Spacer(minLength: Spacing.xs)

                Text(mode.title)
                    .font(.glintHeadline())
                    .foregroundStyle(GlintColor.textPrimary)
                Text(mode.subtitle)
                    .font(.glintCaption())
                    .foregroundStyle(GlintColor.textSecondary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
            .padding(Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .fill(GlintColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .stroke(GlintColor.stroke, lineWidth: 1)
            )
            .overlay(alignment: .topTrailing) {
                if !mode.isAvailable {
                    Text("SOON")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(GlintColor.textSecondary)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(GlintColor.surfaceHover))
                        .padding(Spacing.sm)
                }
            }
            .opacity(mode.isAvailable ? 1 : 0.6)
            .scaleEffect(pressed ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.65), value: pressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in pressed = true }
                .onEnded { _ in pressed = false }
        )
    }
}
