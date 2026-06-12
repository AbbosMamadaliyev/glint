//
//  DetectionResult.swift
//  Glint
//

import CoreGraphics
import Foundation

/// Threat level used for color + copy across the app.
enum ThreatLevel {
    case clear
    case caution
    case threat
}

/// A single candidate flagged by a detection engine.
struct DetectionHit: Identifiable, Equatable {
    let id = UUID()
    /// 0...1 confidence.
    var confidence: Double
    /// Normalized bounding box in the camera feed (0...1 coordinate space).
    var boundingBox: CGRect
    var detectedAt: Date = Date()

    var level: ThreatLevel {
        switch confidence {
        case ..<0.5: return .clear
        case ..<0.8: return .caution
        default: return .threat
        }
    }
}

/// Result of a finished scan session, shown on the results / summary surfaces.
struct ScanSummary: Identifiable {
    let id = UUID()
    var mode: ScanMode
    var startedAt: Date
    var duration: TimeInterval
    var hitCount: Int

    var level: ThreatLevel {
        hitCount == 0 ? .clear : (hitCount < 2 ? .caution : .threat)
    }
}
