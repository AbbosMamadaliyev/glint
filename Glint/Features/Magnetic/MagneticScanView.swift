//
//  MagneticScanView.swift
//  Glint
//
//  Live magnetic sweep: animated gauge (0–300µT), baseline delta, alert zone,
//  and sweep guidance. Calls back with a ScanSummary when the user finishes.
//

import SwiftUI

struct MagneticScanView: View {
    var onFinish: (ScanSummary) -> Void

    @EnvironmentObject private var app: AppState
    @StateObject private var engine = MagneticSensorEngine()
    @Environment(\.dismiss) private var dismiss

    @State private var startedAt = Date()
    @State private var peakDeviation: Double = 0
    @State private var hitCount = 0

    var body: some View {
        ZStack {
            GlintBackground(tint: levelColor)
                .animation(.easeInOut(duration: 0.6), value: engine.level == .threat)

            VStack(spacing: Spacing.xl) {
                instruction
                Spacer()
                gauge
                Spacer()
                controls
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.lg)

            if engine.isCalibrating { calibrationOverlay }
        }
        .navigationTitle("Magnetic Sweep")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { finish() }
                    .foregroundStyle(GlintColor.glintCyan)
            }
        }
        .onAppear {
            startedAt = Date()
            engine.start()
            app.analytics.log("scan_started", ["mode": "magnetic"])
        }
        .onDisappear { engine.stop() }
        .onChange(of: engine.deviation) { _, dev in
            peakDeviation = max(peakDeviation, dev)
            if dev >= engine.alertThreshold { /* counted on rising edge below */ }
        }
        .onChange(of: engine.isAlerting) { _, alerting in
            if alerting { hitCount += 1 }
        }
    }

    // MARK: - Sections

    private var instruction: some View {
        VStack(spacing: 6) {
            Label("Move slowly across walls, vents and objects", systemImage: "hand.draw.fill")
                .font(.glintCaption())
                .foregroundStyle(GlintColor.textSecondary)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .background(Capsule().fill(GlintColor.surface))
        }
        .padding(.top, Spacing.sm)
    }

    private var gauge: some View {
        ZStack {
            GaugeView(fill: engine.gaugeFill, color: levelColor)
                .frame(width: 280, height: 280)

            VStack(spacing: 2) {
                Text("\(Int(engine.magnitude))")
                    .font(.glintMono(64))
                    .foregroundStyle(GlintColor.textPrimary)
                    .contentTransition(.numericText())
                Text("µT")
                    .font(.glintTitle(20))
                    .foregroundStyle(GlintColor.textSecondary)
                Text(statusText)
                    .font(.glintCaption())
                    .foregroundStyle(levelColor)
                    .padding(.top, Spacing.xs)
                    .animation(.smooth, value: engine.level == .threat)
            }
            .offset(y: 12)
        }
        .scaleEffect(engine.isAlerting ? 1.03 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: engine.isAlerting)
    }

    private var controls: some View {
        VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.lg) {
                metric(title: "Baseline", value: "\(Int(engine.baseline)) µT")
                Divider().frame(height: 32).overlay(GlintColor.stroke)
                metric(title: "Delta", value: "+\(Int(engine.deviation)) µT")
                Divider().frame(height: 32).overlay(GlintColor.stroke)
                metric(title: "Peak", value: "+\(Int(peakDeviation)) µT")
            }
            GlintButton(title: "Recalibrate Here", icon: "scope", style: .secondary) {
                engine.recalibrate()
            }
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.glintHeadline()).foregroundStyle(GlintColor.textPrimary)
            Text(title).font(.glintCaption()).foregroundStyle(GlintColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private var calibrationOverlay: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: Spacing.md) {
                ProgressView().controlSize(.large).tint(GlintColor.glintCyan)
                Text("Calibrating…")
                    .font(.glintHeadline())
                    .foregroundStyle(GlintColor.textPrimary)
                Text("Hold still for a moment")
                    .font(.glintCaption())
                    .foregroundStyle(GlintColor.textSecondary)
            }
            .padding(Spacing.xl)
            .background(RoundedRectangle(cornerRadius: Radius.lg).fill(GlintColor.surface))
        }
        .transition(.opacity)
    }

    // MARK: - Helpers

    private var levelColor: Color {
        switch engine.level {
        case .clear: return GlintColor.safe
        case .caution: return GlintColor.caution
        case .threat: return GlintColor.threat
        }
    }

    private var statusText: String {
        switch engine.level {
        case .clear: return "Normal field"
        case .caution: return "Slight elevation"
        case .threat: return "⚠︎ Strong field nearby"
        }
    }

    private func finish() {
        engine.stop()
        let summary = ScanSummary(
            mode: .magnetic,
            startedAt: startedAt,
            duration: Date().timeIntervalSince(startedAt),
            hitCount: hitCount
        )
        app.analytics.log("scan_completed", ["mode": "magnetic", "alerts": hitCount])
        HapticManager.soft()
        onFinish(summary)
        dismiss()
    }
}

// MARK: - Gauge

private struct GaugeView: View {
    /// 0...1.
    let fill: Double
    let color: Color

    private let startAngle: Double = 135
    private let sweep: Double = 270

    var body: some View {
        ZStack {
            // Track
            ArcShape(start: startAngle, sweep: sweep)
                .stroke(GlintColor.surface, style: .init(lineWidth: 18, lineCap: .round))

            // Tick marks
            ForEach(0..<31) { i in
                let t = Double(i) / 30
                Rectangle()
                    .fill(GlintColor.strokeStrong)
                    .frame(width: i % 5 == 0 ? 3 : 1.5, height: i % 5 == 0 ? 14 : 8)
                    .offset(y: -130)
                    .rotationEffect(.degrees(startAngle + sweep * t - 90 + 180))
            }

            // Progress
            ArcShape(start: startAngle, sweep: sweep * fill)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [GlintColor.glintCyan, color]),
                        center: .center,
                        startAngle: .degrees(startAngle),
                        endAngle: .degrees(startAngle + sweep)
                    ),
                    style: .init(lineWidth: 18, lineCap: .round)
                )
                .glintGlow(color, radius: 16, opacity: 0.6)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: fill)

            // Needle
            Needle()
                .fill(color)
                .frame(width: 6, height: 110)
                .glintGlow(color, radius: 8, opacity: 0.7)
                .rotationEffect(.degrees(startAngle + sweep * fill + 90))
                .animation(.spring(response: 0.45, dampingFraction: 0.7), value: fill)

            Circle().fill(GlintColor.surfaceHover).frame(width: 22, height: 22)
                .overlay(Circle().stroke(color, lineWidth: 2))
        }
    }
}

private struct ArcShape: Shape {
    var start: Double
    var sweep: Double
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: .degrees(start),
            endAngle: .degrees(start + sweep),
            clockwise: false
        )
        return p
    }
}

private struct Needle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 14))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 14))
        p.closeSubpath()
        return p
    }
}

#Preview {
    NavigationStack {
        MagneticScanView { _ in }.environmentObject(AppState())
    }
}
