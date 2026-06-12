//
//  PermissionsManager.swift
//  Glint
//
//  Requests only what Phase 1 actually uses: the Camera (for IR lens
//  detection). The magnetometer reads via CMMagnetometer require no user
//  permission. Bluetooth and Local Network are requested lazily by their
//  own engines in Phase 2 — we never prompt for capabilities the user
//  can't yet use, which also keeps App Store review clean.
//

import AVFoundation
import Combine
import SwiftUI

@MainActor
final class PermissionsManager: ObservableObject {
    @Published var cameraGranted = false

    func refresh() {
        cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    }

    func requestCamera() async {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status == .notDetermined else {
            cameraGranted = (status == .authorized)
            return
        }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        cameraGranted = granted
    }
}
