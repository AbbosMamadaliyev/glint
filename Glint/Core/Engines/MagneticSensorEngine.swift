//
//  MagneticSensorEngine.swift
//  Glint
//
//  Reads the raw magnetometer at ~20Hz, computes field magnitude in µT,
//  calibrates an ambient baseline, and emits the deviation used to flag
//  nearby electronics. No user permission required for raw magnetometer.
//

import Combine
import CoreMotion
import Foundation

@MainActor
final class MagneticSensorEngine: ObservableObject {
    /// Live field magnitude in microtesla.
    @Published private(set) var magnitude: Double = 0
    /// Deviation from the calibrated ambient baseline.
    @Published private(set) var deviation: Double = 0
    @Published private(set) var baseline: Double = 0
    @Published private(set) var isRunning = false
    @Published private(set) var isCalibrating = false

    /// µT deviation above baseline that counts as a hit.
    var alertThreshold: Double = 80

    var isAlerting: Bool { deviation >= alertThreshold }
    /// 0...1 fill for the gauge, mapped to a 0–300µT display range.
    var gaugeFill: Double { min(1, magnitude / 300) }

    var level: ThreatLevel {
        switch deviation {
        case ..<(alertThreshold * 0.5): return .clear
        case ..<alertThreshold: return .caution
        default: return .threat
        }
    }

    private let manager = CMMotionManager()
    private var calibrationSamples: [Double] = []
    private var smoothed: Double = 0

    func start() {
        guard manager.isMagnetometerAvailable, !isRunning else { return }
        isRunning = true
        isCalibrating = true
        calibrationSamples.removeAll()

        manager.magnetometerUpdateInterval = 1.0 / 20.0
        manager.startMagnetometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let field = data?.magneticField else { return }
            let raw = sqrt(field.x * field.x + field.y * field.y + field.z * field.z)
            self.ingest(raw)
        }
    }

    func stop() {
        manager.stopMagnetometerUpdates()
        isRunning = false
        isCalibrating = false
    }

    /// Re-run ambient calibration where the user currently stands.
    func recalibrate() {
        isCalibrating = true
        calibrationSamples.removeAll()
    }

    // MARK: - Sampling

    private func ingest(_ raw: Double) {
        // Exponential smoothing to keep the gauge from jittering.
        smoothed = smoothed == 0 ? raw : smoothed * 0.8 + raw * 0.2
        magnitude = smoothed

        if isCalibrating {
            calibrationSamples.append(raw)
            if calibrationSamples.count >= 30 { // ~1.5s
                baseline = calibrationSamples.reduce(0, +) / Double(calibrationSamples.count)
                isCalibrating = false
            }
            return
        }

        let newDeviation = max(0, smoothed - baseline)
        let wasAlerting = deviation >= alertThreshold
        deviation = newDeviation

        if newDeviation >= alertThreshold && !wasAlerting {
            HapticManager.threat()
        }
    }
}
