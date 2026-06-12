//
//  OnboardingView.swift
//  Glint
//
//  Four-screen first-run flow. Last screen requests Camera + Motion, then
//  hands off to the paywall via AppState. Custom paging, progress, and
//  per-page animated illustrations.
//

import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var app: AppState
    @StateObject private var permissions = PermissionsManager()

    @State private var page = 0
    private let lastIndex = 3

    var body: some View {
        ZStack {
            GlintBackground()

            VStack(spacing: 0) {
                // Progress dots + skip
                HStack {
                    ProgressDots(count: lastIndex + 1, index: page)
                    Spacer()
                    if page < lastIndex {
                        Button("Skip") { advanceToEnd() }
                            .font(.glintCaption())
                            .foregroundStyle(GlintColor.textSecondary)
                    }
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)

                TabView(selection: $page) {
                    valuePage.tag(0)
                    howItWorksPage.tag(1)
                    privacyPage.tag(2)
                    permissionsPage.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.smooth, value: page)

                footer
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.md)
            }
        }
        .onAppear { app.analytics.log("onboarding_viewed", ["page": page]) }
    }

    // MARK: - Pages

    private var valuePage: some View {
        OnboardingPage(
            illustration: { RadarHero() },
            title: "Know your room is safe in 60 seconds",
            subtitle: "Glint sweeps any room for hidden spy cameras and surveillance devices — right from your iPhone."
        )
    }

    private var howItWorksPage: some View {
        OnboardingPage(
            illustration: { HowItWorksHero() },
            title: "Four senses, one sweep",
            subtitle: "Infrared lens reflections, magnetic fields, network devices and AI lens recognition — combined into one trustworthy result."
        )
    }

    private var privacyPage: some View {
        OnboardingPage(
            illustration: { PrivacyHero() },
            title: "Everything stays on your phone",
            subtitle: "Glint runs entirely on-device. No footage, no readings, and nothing about your scans ever leaves your iPhone."
        )
    }

    private var permissionsPage: some View {
        VStack(spacing: Spacing.lg) {
            Spacer(minLength: Spacing.xl)
            PermissionsHero()
            VStack(spacing: Spacing.xs) {
                Text("One quick permission")
                    .font(.glintDisplay(28))
                    .foregroundStyle(GlintColor.textPrimary)
                    .multilineTextAlignment(.center)
                Text("Glint needs your camera to spot infrared lens reflections. The magnetic sweep works instantly — no permission required.")
                    .font(.glintBody())
                    .foregroundStyle(GlintColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Spacing.lg)

            VStack(spacing: Spacing.sm) {
                PermissionRow(
                    icon: "camera.fill", title: "Camera",
                    detail: "Detect infrared lens glints",
                    granted: permissions.cameraGranted
                )
                PermissionRow(
                    icon: "wave.3.right", title: "Magnetic Sensor",
                    detail: "Ready — runs fully on-device",
                    granted: true
                )
            }
            .padding(.horizontal, Spacing.lg)
            Spacer()
        }
        .onAppear { permissions.refresh() }
    }

    // MARK: - Footer / navigation

    private var footer: some View {
        GlintButton(
            title: page == lastIndex ? "Continue" : "Next",
            icon: page == lastIndex ? "checkmark" : "arrow.right"
        ) {
            Task { await handleNext() }
        }
    }

    private func handleNext() async {
        if page < lastIndex {
            withAnimation(.smooth) { page += 1 }
            return
        }
        // Permissions page → request camera, then finish.
        if !permissions.cameraGranted {
            await permissions.requestCamera()
        }
        try? await Task.sleep(nanoseconds: 350_000_000)
        app.finishOnboarding()
    }

    private func advanceToEnd() {
        withAnimation(.smooth) { page = lastIndex }
    }
}

// MARK: - Page scaffold

private struct OnboardingPage<Illustration: View>: View {
    @ViewBuilder var illustration: () -> Illustration
    let title: String
    let subtitle: String

    @State private var appeared = false

    var body: some View {
        VStack(spacing: Spacing.xl) {
            Spacer()
            illustration()
                .frame(height: 280)
                .scaleEffect(appeared ? 1 : 0.9)
                .opacity(appeared ? 1 : 0)
            VStack(spacing: Spacing.sm) {
                Text(title)
                    .font(.glintDisplay(30))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(GlintColor.textPrimary)
                Text(subtitle)
                    .font(.glintBody())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(GlintColor.textSecondary)
            }
            .padding(.horizontal, Spacing.lg)
            .offset(y: appeared ? 0 : 16)
            .opacity(appeared ? 1 : 0)
            Spacer()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appeared = true }
        }
    }
}

// MARK: - Hero illustrations

private struct RadarHero: View {
    var body: some View {
        RadarView(pings: [
            RadarPing(radius: 0.62, angle: -.pi / 2.4, color: GlintColor.threat),
            RadarPing(radius: 0.4, angle: .pi / 1.3, color: GlintColor.caution),
        ])
        .frame(width: 260, height: 260)
        .glintGlow(GlintColor.glintCyan, radius: 40, opacity: 0.3)
    }
}

private struct HowItWorksHero: View {
    private let items: [(String, Color)] = [
        ("camera.viewfinder", GlintColor.glintCyan),
        ("wave.3.right", GlintColor.glintIndigo),
        ("wifi", GlintColor.glintBlue),
        ("sparkles.tv", Color(hex: 0xA78BFA)),
    ]
    @State private var lit = 0

    var body: some View {
        VStack(spacing: Spacing.md) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                HStack(spacing: Spacing.md) {
                    ZStack {
                        Circle().fill(item.1.opacity(lit == idx ? 0.25 : 0.12))
                            .frame(width: 56, height: 56)
                        Image(systemName: item.0)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(item.1)
                    }
                    .glintGlow(item.1, radius: lit == idx ? 16 : 0, opacity: 0.6)
                    .scaleEffect(lit == idx ? 1.08 : 1)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(GlintColor.surface)
                        .frame(height: 12)
                        .frame(maxWidth: .infinity)
                    Spacer()
                }
            }
        }
        .frame(width: 240)
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 0.9, repeats: true) { _ in
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    lit = (lit + 1) % items.count
                }
            }
        }
    }
}

private struct PrivacyHero: View {
    @State private var pulse = false
    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(GlintColor.safe.opacity(0.3 - Double(i) * 0.08), lineWidth: 1)
                    .frame(width: 160 + CGFloat(i) * 50, height: 160 + CGFloat(i) * 50)
                    .scaleEffect(pulse ? 1.05 : 1)
            }
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 96, weight: .regular))
                .foregroundStyle(GlintGradient.safe)
                .glintGlow(GlintColor.safe, radius: 30, opacity: 0.5)
                .scaleEffect(pulse ? 1.04 : 1)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

private struct PermissionsHero: View {
    @State private var pulse = false
    var body: some View {
        ZStack {
            Circle().fill(GlintColor.glintBlue.opacity(0.14)).frame(width: 150, height: 150)
                .scaleEffect(pulse ? 1.08 : 1)
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 72))
                .foregroundStyle(GlintGradient.glint)
                .glintGlow(GlintColor.glintCyan, radius: 24, opacity: 0.4)
        }
        .frame(height: 160)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

// MARK: - Small pieces

private struct ProgressDots: View {
    let count: Int
    let index: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == index ? AnyShapeStyle(GlintGradient.glintHorizontal)
                                     : AnyShapeStyle(GlintColor.strokeStrong))
                    .frame(width: i == index ? 22 : 7, height: 7)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: index)
            }
        }
    }
}

private struct PermissionRow: View {
    let icon: String
    let title: String
    let detail: String
    let granted: Bool
    var body: some View {
        GlintCard(padding: Spacing.md, cornerRadius: Radius.md) {
            HStack(spacing: Spacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(GlintColor.glintCyan)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.glintHeadline()).foregroundStyle(GlintColor.textPrimary)
                    Text(detail).font(.glintCaption()).foregroundStyle(GlintColor.textSecondary)
                }
                Spacer()
                Image(systemName: granted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(granted ? GlintColor.safe : GlintColor.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
        }
    }
}

#Preview {
    OnboardingView().environmentObject(AppState())
}
