//
//  IRScannerView.swift
//  Glint
//
//  Full-screen live camera scan. Overlays detection boxes + a moving scan
//  line, a bottom HUD (torch, sensitivity, alert count), a "no camera"
//  fallback, and a threat sheet when confirmed hits appear.
//

import SwiftUI

struct IRScannerView: View {
    var onFinish: (ScanSummary) -> Void

    @EnvironmentObject private var app: AppState
    @StateObject private var engine = IRDetectionEngine()
    @Environment(\.dismiss) private var dismiss

    @State private var startedAt = Date()
    @State private var totalHits = 0
    @State private var showAlert = false
    @State private var scanLine = false

    var body: some View {
        ZStack {
            if engine.isAuthorized {
                cameraLayer
            } else {
                permissionFallback
            }
            scrim
            VStack {
                topBar
                Spacer()
                statusPill
                Spacer()
                hud
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)
        }
        .background(Color.black)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            startedAt = Date()
            engine.configureAndStart()
            app.analytics.log("scan_started", ["mode": "ir"])
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                scanLine = true
            }
        }
        .onDisappear { engine.stop() }
        .onChange(of: engine.hits.count) { old, new in
            if new > old {
                totalHits += (new - old)
                showAlert = true
            }
        }
        .sheet(isPresented: $showAlert) { threatSheet }
    }

    // MARK: - Camera + overlays

    private var cameraLayer: some View {
        GeometryReader { geo in
            ZStack {
                CameraPreview(session: engine.session)
                    .ignoresSafeArea()

                // IR tint to sell the "infrared scope" feel.
                Color(hex: 0xFF2D55).opacity(engine.hits.isEmpty ? 0.05 : 0.12)
                    .ignoresSafeArea()
                    .animation(.easeInOut, value: engine.hits.isEmpty)

                // Moving scan line.
                LinearGradient(
                    colors: [.clear, GlintColor.glintCyan.opacity(0.5), .clear],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 120)
                .offset(y: scanLine ? geo.size.height / 2 : -geo.size.height / 2)
                .blendMode(.plusLighter)
                .allowsHitTesting(false)

                // Detection boxes.
                ForEach(engine.hits) { hit in
                    DetectionBox(level: hit.level, confidence: hit.confidence)
                        .frame(width: hit.boundingBox.width * geo.size.width + 40,
                               height: hit.boundingBox.height * geo.size.height + 40)
                        .position(x: hit.boundingBox.midX * geo.size.width,
                                  y: hit.boundingBox.midY * geo.size.height)
                }
            }
        }
        .ignoresSafeArea()
    }

    private var scrim: some View {
        VStack {
            LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 160)
            Spacer()
            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            CircleIconButton(icon: "xmark") { finish() }
            Spacer()
            Text("Infrared Scan")
                .font(.glintHeadline())
                .foregroundStyle(.white)
            Spacer()
            CircleIconButton(icon: engine.torchOn ? "bolt.fill" : "bolt.slash.fill",
                             tint: engine.torchOn ? GlintColor.caution : .white) {
                engine.toggleTorch()
            }
        }
    }

    private var statusPill: some View {
        Group {
            if !engine.hits.isEmpty {
                Label("\(engine.hits.count) suspected lens", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.md).padding(.vertical, Spacing.sm)
                    .background(Capsule().fill(GlintColor.threat))
                    .glintGlow(GlintColor.threat, radius: 16, opacity: 0.6)
            } else {
                Label("Scanning… aim at smoke detectors, vents, mirrors",
                      systemImage: "dot.radiowaves.left.and.right")
                    .font(.glintCaption())
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, Spacing.md).padding(.vertical, Spacing.sm)
                    .background(Capsule().fill(.black.opacity(0.4)))
            }
        }
        .animation(.spring, value: engine.hits.isEmpty)
    }

    private var hud: some View {
        VStack(spacing: Spacing.md) {
            // Sensitivity segmented control.
            HStack(spacing: 0) {
                ForEach(IRDetectionEngine.Sensitivity.allCases, id: \.self) { s in
                    Button {
                        HapticManager.select()
                        engine.sensitivity = s
                    } label: {
                        Text(s.title)
                            .font(.glintCaption())
                            .foregroundStyle(engine.sensitivity == s ? Color(hex: 0x05070C) : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Spacing.sm)
                            .background {
                                if engine.sensitivity == s {
                                    Capsule().fill(GlintGradient.glintHorizontal)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Capsule().fill(.black.opacity(0.4)))
            .overlay(Capsule().stroke(GlintColor.stroke, lineWidth: 1))

            HStack {
                Label("\(totalHits) flagged", systemImage: "scope")
                Spacer()
                Label("\(engine.candidateCount) candidates", systemImage: "circle.dotted")
            }
            .font(.glintCaption())
            .foregroundStyle(.white.opacity(0.8))
        }
    }

    // MARK: - Fallback / sheet

    private var permissionFallback: some View {
        ZStack {
            GlintBackground(tint: GlintColor.threat)
            VStack(spacing: Spacing.md) {
                Image(systemName: "camera.fill.badge.ellipsis")
                    .font(.system(size: 56))
                    .foregroundStyle(GlintColor.textSecondary)
                Text("Camera access needed")
                    .font(.glintTitle())
                    .foregroundStyle(GlintColor.textPrimary)
                Text("Enable the camera in Settings to run the infrared scan.")
                    .font(.glintBody())
                    .foregroundStyle(GlintColor.textSecondary)
                    .multilineTextAlignment(.center)
                GlintButton(title: "Open Settings", icon: "gearshape.fill", fullWidth: false) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .padding(.top, Spacing.sm)
            }
            .padding(Spacing.xl)
        }
    }

    private var threatSheet: some View {
        VStack(spacing: Spacing.lg) {
            Capsule().fill(GlintColor.strokeStrong).frame(width: 40, height: 5).padding(.top, Spacing.sm)
            ZStack {
                Circle().fill(GlintColor.threat.opacity(0.16)).frame(width: 96, height: 96)
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(GlintGradient.threat)
            }
            .glintGlow(GlintColor.threat, radius: 24, opacity: 0.5)
            Text("Possible hidden lens")
                .font(.glintTitle())
                .foregroundStyle(GlintColor.textPrimary)
            Text("Glint detected a reflective spot consistent with a camera lens. Inspect it closely — and remember no detector is 100% certain.")
                .font(.glintBody())
                .foregroundStyle(GlintColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.lg)
            VStack(spacing: Spacing.sm) {
                GlintButton(title: "Keep Scanning", icon: "viewfinder") { showAlert = false }
                GlintButton(title: "Report False Positive", style: .secondary) {
                    app.analytics.log("false_positive_reported", ["mode": "ir"])
                    engine.reset()
                    showAlert = false
                }
            }
            .padding(.horizontal, Spacing.lg)
            Spacer()
        }
        .padding(.bottom, Spacing.lg)
        .background(GlintColor.backgroundElevated)
        .presentationDetents([.medium])
        .presentationDragIndicator(.hidden)
        .presentationBackground(GlintColor.backgroundElevated)
    }

    // MARK: - Finish

    private func finish() {
        engine.stop()
        let summary = ScanSummary(
            mode: .infrared,
            startedAt: startedAt,
            duration: Date().timeIntervalSince(startedAt),
            hitCount: totalHits
        )
        app.analytics.log("scan_completed", ["mode": "ir", "alerts": totalHits])
        HapticManager.soft()
        onFinish(summary)
        dismiss()
    }
}

// MARK: - Pieces

private struct DetectionBox: View {
    let level: ThreatLevel
    let confidence: Double
    @State private var pulse = false

    private var color: Color {
        switch level {
        case .clear: return GlintColor.glintCyan
        case .caution: return GlintColor.caution
        case .threat: return GlintColor.threat
        }
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(color, lineWidth: 2.5)
            .background(RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.10)))
            .overlay(alignment: .topLeading) {
                Text("\(Int(confidence * 100))%")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(color))
                    .offset(x: 6, y: -10)
            }
            .glintGlow(color, radius: 12, opacity: 0.7)
            .scaleEffect(pulse ? 1.04 : 1)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

private struct CircleIconButton: View {
    let icon: String
    var tint: Color = .white
    let action: () -> Void
    var body: some View {
        Button {
            HapticManager.tap()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(Circle().fill(.black.opacity(0.4)))
                .overlay(Circle().stroke(GlintColor.stroke, lineWidth: 1))
        }
    }
}

#Preview {
    IRScannerView { _ in }.environmentObject(AppState())
}
