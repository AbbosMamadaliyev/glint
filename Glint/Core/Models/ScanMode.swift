//
//  ScanMode.swift
//  Glint
//
//  The detection modes surfaced on the dashboard.
//

import SwiftUI

enum ScanMode: String, CaseIterable, Identifiable {
    case infrared
    case magnetic
    case bluetooth
    case wifi
    case ai

    var id: String { rawValue }

    var title: String {
        switch self {
        case .infrared: return "IR Camera"
        case .magnetic: return "Magnetic"
        case .bluetooth: return "Bluetooth"
        case .wifi: return "Wi-Fi Network"
        case .ai: return "AI Lens"
        }
    }

    var subtitle: String {
        switch self {
        case .infrared: return "Spot lens reflections"
        case .magnetic: return "Sense hidden electronics"
        case .bluetooth: return "Find covert BLE devices"
        case .wifi: return "List network devices"
        case .ai: return "Recognize camera lenses"
        }
    }

    var icon: String {
        switch self {
        case .infrared: return "camera.viewfinder"
        case .magnetic: return "wave.3.right"
        case .bluetooth: return "antenna.radiowaves.left.and.right"
        case .wifi: return "wifi"
        case .ai: return "sparkles.tv"
        }
    }

    var accent: Color {
        switch self {
        case .infrared: return GlintColor.glintCyan
        case .magnetic: return GlintColor.glintIndigo
        case .bluetooth: return GlintColor.glintBlue
        case .wifi: return Color(hex: 0x22D3EE)
        case .ai: return Color(hex: 0xA78BFA)
        }
    }

    /// Whether this mode is shipping in Phase 1.
    var isAvailable: Bool {
        switch self {
        case .infrared, .magnetic: return true
        case .bluetooth, .wifi, .ai: return false
        }
    }
}
