//
//  PaywallView.swift
//  Glint
//
//  Hard paywall after onboarding. Three plans (yearly highlighted), feature
//  checklist, restore, legal links. Close button fades in after 2s. Wired to
//  the PurchaseService; on success it routes into the main app.
//

import SwiftUI

struct PaywallView: View {
    /// When true (post-onboarding gate), success routes to main app.
    /// When presented as a sheet from a locked feature, `onClose` dismisses.
    var asGate: Bool = true
    var onClose: (() -> Void)? = nil

    @EnvironmentObject private var app: AppState

    @State private var selected: GlintPlan = .yearly
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var showClose = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            GlintBackground(tint: GlintColor.glintIndigo)

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    header
                    features
                    planCards
                    legal
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.xxl)
                .padding(.bottom, 180)
            }
            .scrollIndicators(.hidden)

            VStack { Spacer(); ctaBar }
        }
        .overlay(alignment: .topTrailing) { closeButton }
        .onAppear {
            app.analytics.log("paywall_viewed", ["trigger": asGate ? "onboarding" : "locked_feature"])
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                withAnimation(.smooth) { showClose = true }
            }
        }
        .alert("Purchase issue", isPresented: .constant(errorMessage != nil)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                Circle().fill(GlintColor.glintCyan.opacity(0.14)).frame(width: 96, height: 96)
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(GlintGradient.glint)
            }
            .glintGlow(GlintColor.glintCyan, radius: 30, opacity: 0.4)

            Text("Unlock Glint Premium")
                .font(.glintDisplay(30))
                .foregroundStyle(GlintColor.textPrimary)
                .multilineTextAlignment(.center)
            Text("Stay private wherever you go.")
                .font(.glintBody())
                .foregroundStyle(GlintColor.textSecondary)
        }
    }

    private var features: some View {
        VStack(spacing: Spacing.sm) {
            FeatureRow(icon: "camera.viewfinder", text: "Infrared lens reflection detection")
            FeatureRow(icon: "wave.3.right", text: "Magnetic field hidden-device sweep")
            FeatureRow(icon: "sparkles.tv", text: "AI lens recognition & AR markers")
            FeatureRow(icon: "lock.shield", text: "100% on-device — nothing leaves your phone")
        }
        .padding(.top, Spacing.xs)
    }

    private var planCards: some View {
        VStack(spacing: Spacing.sm) {
            ForEach(GlintPlan.all) { plan in
                PlanCard(plan: plan, isSelected: selected.id == plan.id) {
                    HapticManager.select()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { selected = plan }
                }
            }
        }
    }

    private var legal: some View {
        VStack(spacing: Spacing.xs) {
            Button {
                Task { await restore() }
            } label: {
                HStack(spacing: 6) {
                    if isRestoring { ProgressView().controlSize(.small) }
                    Text("Restore Purchases")
                }
                .font(.glintCaption())
                .foregroundStyle(GlintColor.textSecondary)
            }
            HStack(spacing: Spacing.md) {
                Link("Terms", destination: URL(string: "https://glint.app/terms")!)
                Text("•").foregroundStyle(GlintColor.textTertiary)
                Link("Privacy Policy", destination: URL(string: "https://glint.app/privacy")!)
            }
            .font(.system(size: 12))
            .foregroundStyle(GlintColor.textTertiary)
        }
        .padding(.top, Spacing.xs)
    }

    // MARK: - Sticky CTA

    private var ctaBar: some View {
        VStack(spacing: Spacing.xs) {
            GlintButton(
                title: ctaTitle,
                icon: isPurchasing ? nil : "lock.open.fill",
                isLoading: isPurchasing
            ) {
                Task { await purchase() }
            }
            Text(reassurance)
                .font(.system(size: 11))
                .foregroundStyle(GlintColor.textTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.md)
        .padding(.bottom, Spacing.lg)
        .background(
            LinearGradient(
                colors: [GlintColor.background.opacity(0), GlintColor.background],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }

    private var ctaTitle: String {
        switch selected.period {
        case .lifetime: return "Unlock Lifetime — \(selected.price)"
        case .yearly: return "Continue — \(selected.price)/yr"
        case .monthly: return "Continue — \(selected.price)/mo"
        }
    }

    private var reassurance: String {
        selected.period == .lifetime ? "One-time payment. Yours forever."
                                     : "Cancel anytime in Settings."
    }

    @ViewBuilder private var closeButton: some View {
        if showClose {
            Button {
                HapticManager.tap()
                app.analytics.log("paywall_dismissed")
                if asGate { app.enterMainApp() } else { onClose?() }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(GlintColor.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(GlintColor.surface))
            }
            .padding(.top, Spacing.sm)
            .padding(.trailing, Spacing.lg)
            .transition(.opacity.combined(with: .scale))
        }
    }

    // MARK: - Actions

    private func purchase() async {
        isPurchasing = true
        app.analytics.log("purchase_started", ["plan": selected.id])
        defer { isPurchasing = false }
        do {
            try await app.purchases.purchase(selected)
            app.analytics.log("purchase_completed", ["plan": selected.id])
            HapticManager.success()
            if asGate { app.enterMainApp() } else { onClose?() }
        } catch {
            HapticManager.warning()
            errorMessage = (error as? PurchaseError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await app.purchases.restore()
            HapticManager.success()
            if asGate { app.enterMainApp() } else { onClose?() }
        } catch {
            errorMessage = "No previous purchases found."
        }
    }
}

// MARK: - Plan card

private struct PlanCard: View {
    let plan: GlintPlan
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.md) {
                ZStack {
                    Circle()
                        .stroke(isSelected ? GlintColor.glintCyan : GlintColor.strokeStrong, lineWidth: 2)
                        .frame(width: 24, height: 24)
                    if isSelected {
                        Circle().fill(GlintGradient.glintHorizontal).frame(width: 14, height: 14)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.glintHeadline()).foregroundStyle(GlintColor.textPrimary)
                    Text(plan.caption).font(.glintCaption()).foregroundStyle(GlintColor.textSecondary)
                }
                Spacer()
                Text(plan.price)
                    .font(.glintTitle(20))
                    .foregroundStyle(GlintColor.textPrimary)
            }
            .padding(Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .fill(isSelected ? GlintColor.surfaceHover : GlintColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .stroke(
                        isSelected ? AnyShapeStyle(GlintGradient.glintHorizontal)
                                   : AnyShapeStyle(GlintColor.stroke),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .overlay(alignment: .topTrailing) {
                if let badge = plan.badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(hex: 0x05070C))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(GlintGradient.glintHorizontal))
                        .offset(x: -Spacing.md, y: -10)
                }
            }
            .shadow(color: isSelected ? GlintColor.glintCyan.opacity(0.25) : .clear, radius: 16, y: 6)
        }
        .buttonStyle(.plain)
    }
}

private struct FeatureRow: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(GlintColor.glintCyan)
                .frame(width: 24)
            Text(text)
                .font(.glintBody(15))
                .foregroundStyle(GlintColor.textPrimary)
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(GlintColor.safe)
        }
    }
}

#Preview {
    PaywallView().environmentObject(AppState())
}
