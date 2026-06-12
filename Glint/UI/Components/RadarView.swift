//
//  RadarView.swift
//  Glint
//
//  Glint's signature motif: concentric rings + a rotating gradient sweep +
//  pulsing pings. Used on the dashboard hero and during active scans.
//

import SwiftUI

struct RadarView: View {
    var tint: Color = GlintColor.glintCyan
    /// Number of detected pings to render around the radar.
    var pings: [RadarPing] = []
    var isScanning: Bool = true

    @State private var sweepAngle: Double = 0
    @State private var pulse: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                rings(size: size)
                crosshair(size: size)
                if isScanning { sweep(size: size) }
                pingsLayer(size: size)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { startAnimating() }
        .onChange(of: isScanning) { _, scanning in
            if scanning { startAnimating() }
        }
    }

    // MARK: Layers

    private func rings(size: CGFloat) -> some View {
        ZStack {
            ForEach(1...4, id: \.self) { i in
                let scale = CGFloat(i) / 4
                Circle()
                    .stroke(tint.opacity(0.12 + Double(4 - i) * 0.03), lineWidth: 1)
                    .frame(width: size * scale, height: size * scale)
            }
            // Expanding pulse ring while scanning.
            Circle()
                .stroke(tint.opacity(0.5 - Double(pulse) * 0.5), lineWidth: 1.5)
                .frame(width: size * pulse, height: size * pulse)
        }
    }

    private func crosshair(size: CGFloat) -> some View {
        ZStack {
            Rectangle().fill(tint.opacity(0.10)).frame(width: 1, height: size)
            Rectangle().fill(tint.opacity(0.10)).frame(width: size, height: 1)
        }
    }

    private func sweep(size: CGFloat) -> some View {
        // A conic gradient wedge that rotates, leaving a fading trail.
        AngularGradient(
            gradient: Gradient(stops: [
                .init(color: tint.opacity(0), location: 0),
                .init(color: tint.opacity(0.55), location: 0.92),
                .init(color: tint.opacity(0), location: 1),
            ]),
            center: .center
        )
        .frame(width: size, height: size)
        .clipShape(Circle())
        .rotationEffect(.degrees(sweepAngle))
        .blendMode(.plusLighter)
    }

    private func pingsLayer(size: CGFloat) -> some View {
        ZStack {
            ForEach(pings) { ping in
                let r = size / 2 * ping.radius
                Circle()
                    .fill(ping.color)
                    .frame(width: 12, height: 12)
                    .glintGlow(ping.color, radius: 10, opacity: 0.9)
                    .overlay(
                        Circle()
                            .stroke(ping.color.opacity(0.6), lineWidth: 1)
                            .scaleEffect(1 + pulse * 1.6)
                            .opacity(1 - Double(pulse))
                    )
                    .offset(
                        x: r * cos(ping.angle),
                        y: r * sin(ping.angle)
                    )
            }
        }
    }

    private func startAnimating() {
        withAnimation(.linear(duration: 2.6).repeatForever(autoreverses: false)) {
            sweepAngle = 360
        }
        withAnimation(.easeOut(duration: 2.0).repeatForever(autoreverses: false)) {
            pulse = 1
        }
    }
}

struct RadarPing: Identifiable {
    let id = UUID()
    /// 0...1 distance from center.
    var radius: CGFloat
    /// Radians.
    var angle: Double
    var color: Color = GlintColor.threat
}

#Preview {
    ZStack {
        GlintColor.background.ignoresSafeArea()
        RadarView(pings: [
            RadarPing(radius: 0.7, angle: .pi / 3),
            RadarPing(radius: 0.45, angle: -.pi / 1.5, color: GlintColor.caution),
        ])
        .padding(40)
    }
}
