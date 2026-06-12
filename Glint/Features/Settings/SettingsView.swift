//
//  SettingsView.swift
//  Glint
//
//  Subscription status, default sensitivity, and standard about/support rows.
//

import StoreKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.requestReview) private var requestReview

    @AppStorage("glint.defaultSensitivity") private var sensitivityRaw = IRDetectionEngine.Sensitivity.balanced.rawValue

    var body: some View {
        ZStack {
            GlintBackground()
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    subscriptionCard
                    sensitivitySection
                    aboutSection
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.md)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - Subscription

    private var subscriptionCard: some View {
        GlintCard(padding: Spacing.lg, cornerRadius: Radius.xl) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack {
                    Image(systemName: app.purchases.isPremium ? "checkmark.seal.fill" : "lock.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(app.purchases.isPremium ? AnyShapeStyle(GlintGradient.glint)
                                                                 : AnyShapeStyle(GlintColor.textSecondary))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.purchases.isPremium ? "Glint Premium" : "Free")
                            .font(.glintHeadline())
                            .foregroundStyle(GlintColor.textPrimary)
                        Text(app.purchases.isPremium ? "All detection modes unlocked"
                                                     : "Detection results are locked")
                            .font(.glintCaption())
                            .foregroundStyle(GlintColor.textSecondary)
                    }
                    Spacer()
                }
                if !app.purchases.isPremium {
                    GlintButton(title: "Unlock Premium", icon: "sparkles") {
                        app.showPaywall()
                    }
                }
            }
        }
    }

    // MARK: - Sensitivity

    private var sensitivitySection: some View {
        SettingsSection(title: "Detection") {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Default IR sensitivity")
                    .font(.glintCaption())
                    .foregroundStyle(GlintColor.textSecondary)
                HStack(spacing: 0) {
                    ForEach(IRDetectionEngine.Sensitivity.allCases, id: \.self) { s in
                        Button {
                            HapticManager.select()
                            sensitivityRaw = s.rawValue
                        } label: {
                            Text(s.title)
                                .font(.glintCaption())
                                .foregroundStyle(sensitivityRaw == s.rawValue ? Color(hex: 0x05070C) : GlintColor.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, Spacing.sm)
                                .background {
                                    if sensitivityRaw == s.rawValue {
                                        Capsule().fill(GlintGradient.glintHorizontal)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(Capsule().fill(GlintColor.surfaceHover))
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        SettingsSection(title: "About") {
            VStack(spacing: 0) {
                SettingsRow(icon: "star.fill", title: "Rate Glint", tint: GlintColor.caution) {
                    requestReview()
                }
                Divider().overlay(GlintColor.stroke)
                SettingsRow(icon: "envelope.fill", title: "Contact Support") {
                    if let url = URL(string: "mailto:support@glint.app") { openURL(url) }
                }
                Divider().overlay(GlintColor.stroke)
                SettingsRow(icon: "hand.raised.fill", title: "Privacy Policy") {
                    if let url = URL(string: "https://glint.app/privacy") { openURL(url) }
                }
                Divider().overlay(GlintColor.stroke)
                SettingsRow(icon: "doc.text.fill", title: "Terms of Use") {
                    if let url = URL(string: "https://glint.app/terms") { openURL(url) }
                }
            }
            HStack {
                Spacer()
                Text("Glint \(appVersion) • Made with care")
                    .font(.system(size: 12))
                    .foregroundStyle(GlintColor.textTertiary)
                Spacer()
            }
            .padding(.top, Spacing.md)
        }
    }

    @Environment(\.openURL) private var openURL

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "v\(v)"
    }
}

// MARK: - Pieces

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(GlintColor.textTertiary)
                .padding(.leading, Spacing.xs)
            GlintCard { content() }
        }
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    var tint: Color = GlintColor.glintCyan
    let action: () -> Void
    var body: some View {
        Button {
            HapticManager.tap()
            action()
        } label: {
            HStack(spacing: Spacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundStyle(tint)
                    .frame(width: 26)
                Text(title)
                    .font(.glintBody(15))
                    .foregroundStyle(GlintColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(GlintColor.textTertiary)
            }
            .padding(.vertical, Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        SettingsView().environmentObject(AppState())
    }
}
