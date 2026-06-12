//
//  HomeView.swift
//  Glint
//
//  Dashboard hub: hero radar + Quick Scan CTA, last-scan summary, the mode
//  grid, and a sweep-tips card. Navigates to individual scanners.
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var app: AppState
    @State private var path: [ScanMode] = []
    @State private var appeared = false

    // Most-recent session, persisted lightly via AppState in a later phase.
    @State private var lastSummary: ScanSummary?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                GlintBackground()
                ScrollView {
                    VStack(spacing: Spacing.lg) {
                        topBar
                        hero
                        lastScanCard
                        modeGrid
                        tipsCard
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.xxl)
                }
                .scrollIndicators(.hidden)
            }
            .navigationDestination(for: ScanMode.self) { mode in
                destination(for: mode)
            }
        }
        .tint(GlintColor.glintCyan)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) { appeared = true }
        }
    }

    // MARK: - Sections

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Glint")
                    .font(.glintDisplay(28))
                    .foregroundStyle(GlintGradient.glintHorizontal)
                Text("Privacy sweep")
                    .font(.glintCaption())
                    .foregroundStyle(GlintColor.textSecondary)
            }
            Spacer()
            NavigationLink {
                SettingsView()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(GlintColor.textSecondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(GlintColor.surface))
            }
        }
        .padding(.top, Spacing.sm)
    }

    private var hero: some View {
        GlintCard(padding: Spacing.lg, cornerRadius: Radius.xl) {
            VStack(spacing: Spacing.md) {
                RadarView(isScanning: true)
                    .frame(height: 200)
                VStack(spacing: 4) {
                    Text("Ready to sweep")
                        .font(.glintTitle())
                        .foregroundStyle(GlintColor.textPrimary)
                    Text("Run a quick infrared + magnetic check of your space.")
                        .font(.glintCaption())
                        .foregroundStyle(GlintColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                GlintButton(title: "Quick Scan", icon: "bolt.fill") {
                    app.analytics.log("quick_scan_tapped")
                    path.append(.infrared)
                }
            }
        }
        .scaleEffect(appeared ? 1 : 0.96)
        .opacity(appeared ? 1 : 0)
    }

    @ViewBuilder private var lastScanCard: some View {
        if let s = lastSummary {
            GlintCard {
                HStack(spacing: Spacing.md) {
                    StatusDot(level: s.level)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.level == .clear ? "Last scan: all clear" : "Last scan: \(s.hitCount) flagged")
                            .font(.glintHeadline())
                            .foregroundStyle(GlintColor.textPrimary)
                        Text("\(s.mode.title) • \(Int(s.duration))s")
                            .font(.glintCaption())
                            .foregroundStyle(GlintColor.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(GlintColor.textTertiary)
                }
            }
        }
    }

    private var modeGrid: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Detection modes")
                .font(.glintHeadline())
                .foregroundStyle(GlintColor.textSecondary)
            LazyVGrid(columns: [GridItem(spacing: Spacing.sm), GridItem(spacing: Spacing.sm)],
                      spacing: Spacing.sm) {
                ForEach(ScanMode.allCases) { mode in
                    ScanModeCard(mode: mode) {
                        if mode.isAvailable {
                            path.append(mode)
                        } else {
                            HapticManager.warning()
                        }
                    }
                }
            }
        }
    }

    private var tipsCard: some View {
        GlintCard(cornerRadius: Radius.lg) {
            HStack(spacing: Spacing.md) {
                Image(systemName: "lightbulb.max.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(GlintColor.caution)
                VStack(alignment: .leading, spacing: 4) {
                    Text("How to sweep a hotel room")
                        .font(.glintHeadline())
                        .foregroundStyle(GlintColor.textPrimary)
                    Text("Dim the lights, then slowly scan smoke detectors, vents, and outlets facing the bed.")
                        .font(.glintCaption())
                        .foregroundStyle(GlintColor.textSecondary)
                }
            }
        }
    }

    // MARK: - Routing

    @ViewBuilder private func destination(for mode: ScanMode) -> some View {
        switch mode {
        case .infrared, .ai:
            IRScannerView { summary in
                lastSummary = summary
                path.removeAll()
            }
        case .magnetic:
            MagneticScanView { summary in
                lastSummary = summary
                path.removeAll()
            }
        default:
            ComingSoonView(mode: mode)
        }
    }
}

// MARK: - Pieces

private struct StatusDot: View {
    let level: ThreatLevel
    var color: Color {
        switch level {
        case .clear: return GlintColor.safe
        case .caution: return GlintColor.caution
        case .threat: return GlintColor.threat
        }
    }
    var body: some View {
        Circle().fill(color).frame(width: 12, height: 12)
            .glintGlow(color, radius: 8, opacity: 0.8)
    }
}

struct ComingSoonView: View {
    let mode: ScanMode
    var body: some View {
        ZStack {
            GlintBackground(tint: mode.accent)
            VStack(spacing: Spacing.md) {
                Image(systemName: mode.icon)
                    .font(.system(size: 64))
                    .foregroundStyle(mode.accent)
                    .glintGlow(mode.accent, radius: 24, opacity: 0.4)
                Text("\(mode.title) is coming soon")
                    .font(.glintTitle())
                    .foregroundStyle(GlintColor.textPrimary)
                Text("Shipping in the next Glint update.")
                    .font(.glintBody())
                    .foregroundStyle(GlintColor.textSecondary)
            }
        }
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    HomeView().environmentObject(AppState())
}
