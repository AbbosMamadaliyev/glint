//
//  IRDetectionEngine.swift
//  Glint
//
//  Owns the AVCaptureSession and runs a lightweight per-frame infrared
//  reflection analysis: bright-blob detection on a downsampled luminance
//  grid, size/shape filtering, and temporal persistence before a candidate
//  is promoted to a confirmed hit. Torch control included.
//
//  The analysis is intentionally coarse-grid for real-time performance on
//  device; it favors few false positives over raw sensitivity.
//

import AVFoundation
import Combine
import CoreVideo
import UIKit

@MainActor
final class IRDetectionEngine: NSObject, ObservableObject {

    enum Sensitivity: String, CaseIterable {
        case conservative, balanced, aggressive
        var title: String { rawValue.capitalized }
        /// Luminance cutoff (0–255) for a pixel to count as "bright".
        var brightness: Double {
            switch self {
            case .conservative: return 244
            case .balanced: return 232
            case .aggressive: return 216
            }
        }
        /// Consecutive frames a blob must persist to be confirmed.
        var persistence: Int {
            switch self {
            case .conservative: return 10
            case .balanced: return 7
            case .aggressive: return 5
            }
        }
    }

    @Published private(set) var hits: [DetectionHit] = []
    @Published private(set) var candidateCount = 0
    @Published private(set) var torchOn = false
    @Published private(set) var isAuthorized = false
    @Published var sensitivity: Sensitivity = .balanced {
        didSet { thresholdSnapshot = sensitivity.brightness }
    }

    /// Nonisolated snapshot read by the frame analyzer off the main actor.
    private nonisolated(unsafe) var thresholdSnapshot: Double = Sensitivity.balanced.brightness

    let session = AVCaptureSession()
    private let videoQueue = DispatchQueue(label: "glint.ir.video")
    private let output = AVCaptureVideoDataOutput()
    private var device: AVCaptureDevice?

    // Temporal tracking: grid-cell hit streaks.
    private var streaks: [Int: Int] = [:]
    private var frameCounter = 0

    // MARK: - Lifecycle

    func configureAndStart() {
        isAuthorized = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        guard isAuthorized else { return }
        buildSession()
        // Start the capture session off the main thread to avoid UI hangs.
        let session = self.session
        videoQueue.async { session.startRunning() }
    }

    func stop() {
        setTorch(false)
        let session = self.session
        videoQueue.async { if session.isRunning { session.stopRunning() } }
    }

    private func buildSession() {
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720

        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: cam) else {
            session.commitConfiguration()
            return
        }
        device = cam
        if session.canAddInput(input) { session.addInput(input) }

        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(output) { session.addOutput(output) }

        session.commitConfiguration()
    }

    // MARK: - Torch

    func toggleTorch() { setTorch(!torchOn) }

    func setTorch(_ on: Bool) {
        guard let device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
        device.torchMode = on ? .on : .off
        if on { try? device.setTorchModeOn(level: 1.0) }
        device.unlockForConfiguration()
        torchOn = on
    }

    // MARK: - Analysis (called on videoQueue)

    private nonisolated func analyze(_ pixelBuffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        // Coarse grid (cols x rows) of bright/dark cells.
        let cols = 48
        let rows = 64
        let stepX = max(1, width / cols)
        let stepY = max(1, height / rows)

        // Snapshot sensitivity off the main actor.
        let threshold = thresholdSnapshot
        var bright = [Bool](repeating: false, count: cols * rows)

        for gy in 0..<rows {
            let y = gy * stepY
            let rowPtr = ptr + y * bytesPerRow
            for gx in 0..<cols {
                let x = gx * stepX
                let px = rowPtr + x * 4 // BGRA
                let b = Double(px[0]); let g = Double(px[1]); let r = Double(px[2])
                // Rec.601 luma.
                let luma = 0.299 * r + 0.587 * g + 0.114 * b
                if luma >= threshold { bright[gy * cols + gx] = true }
            }
        }

        let blobs = connectedBlobs(bright: bright, cols: cols, rows: rows)
        promote(blobs: blobs, cols: cols, rows: rows)
    }

    /// Flood-fill connected bright cells into blobs, keeping only small, roughly
    /// round clusters (lens-sized), discarding lamps/windows (too large/oblong).
    private nonisolated func connectedBlobs(bright: [Bool], cols: Int, rows: Int) -> [Blob] {
        var visited = [Bool](repeating: false, count: cols * rows)
        var blobs: [Blob] = []

        for start in 0..<bright.count where bright[start] && !visited[start] {
            var stack = [start]
            var cells: [Int] = []
            visited[start] = true
            while let idx = stack.popLast() {
                cells.append(idx)
                let cx = idx % cols, cy = idx / cols
                for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                    let nx = cx + dx, ny = cy + dy
                    guard nx >= 0, nx < cols, ny >= 0, ny < rows else { continue }
                    let nIdx = ny * cols + nx
                    if bright[nIdx] && !visited[nIdx] {
                        visited[nIdx] = true
                        stack.append(nIdx)
                    }
                }
            }

            let xs = cells.map { $0 % cols }, ys = cells.map { $0 / cols }
            let minX = xs.min()!, maxX = xs.max()!, minY = ys.min()!, maxY = ys.max()!
            let w = maxX - minX + 1, h = maxY - minY + 1
            let fill = Double(cells.count) / Double(w * h)
            let aspect = Double(max(w, h)) / Double(min(w, h))

            // Lens-like: small, well-filled, near-square.
            let area = cells.count
            guard area >= 2, area <= 60, fill >= 0.55, aspect <= 1.8 else { continue }

            blobs.append(Blob(
                centerX: Double(minX + maxX) / 2 / Double(cols),
                centerY: Double(minY + maxY) / 2 / Double(rows),
                width: Double(w) / Double(cols),
                height: Double(h) / Double(rows),
                fill: fill,
                key: (minY + maxY) / 2 / 4 * cols + (minX + maxX) / 2 / 4 // coarse spatial bucket
            ))
        }
        return blobs
    }

    private nonisolated func promote(blobs: [Blob], cols: Int, rows: Int) {
        Task { @MainActor in
            self.frameCounter &+= 1
            let needed = self.sensitivity.persistence

            // Increment streaks for buckets seen this frame; decay others.
            var seen = Set<Int>()
            for blob in blobs { seen.insert(blob.key) }
            for key in Set(self.streaks.keys).union(seen) {
                if seen.contains(key) {
                    self.streaks[key, default: 0] = min(needed + 4, self.streaks[key, default: 0] + 1)
                } else {
                    let v = (self.streaks[key] ?? 0) - 2
                    if v <= 0 { self.streaks[key] = nil } else { self.streaks[key] = v }
                }
            }

            self.candidateCount = blobs.count

            // Confirmed hits: blobs whose bucket streak passed the threshold.
            var confirmed: [DetectionHit] = []
            for blob in blobs {
                let streak = self.streaks[blob.key] ?? 0
                guard streak >= needed else { continue }
                let confidence = min(1, 0.7 + Double(streak - needed) * 0.06 + (blob.fill - 0.55) * 0.4)
                confirmed.append(DetectionHit(
                    confidence: confidence,
                    boundingBox: CGRect(
                        x: blob.centerX - blob.width / 2,
                        y: blob.centerY - blob.height / 2,
                        width: max(0.06, blob.width),
                        height: max(0.06, blob.height)
                    )
                ))
            }

            let hadHits = !self.hits.isEmpty
            self.hits = confirmed
            if !confirmed.isEmpty && !hadHits { HapticManager.warning() }
        }
    }

    func reset() {
        streaks.removeAll()
        hits.removeAll()
        candidateCount = 0
    }

    private struct Blob {
        var centerX, centerY, width, height, fill: Double
        var key: Int
    }
}

// MARK: - Sample buffer delegate

extension IRDetectionEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput,
                                   didOutput sampleBuffer: CMSampleBuffer,
                                   from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        analyze(pixelBuffer)
    }
}
