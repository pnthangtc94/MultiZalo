import AVFoundation
import Foundation
import Observation
import Photos
import UIKit
import WebKit

/// Keeps the app and its `WKWebView` networking alive for a short window (60s)
/// using a silent `.mixWithOthers` background audio session so the user can
/// switch to the official Zalo app on the same iPhone to scan a saved QR screenshot
/// without iOS suspending the `id.zalo.me` QR polling session.
@MainActor
@Observable
final class QRBackgroundKeepAliveManager {
    private(set) var isActive: Bool = false
    private(set) var remainingSeconds: Int = 0
    private(set) var statusMessage: String?

    @ObservationIgnored private var audioEngine: AVAudioEngine?
    @ObservationIgnored private var playerNode: AVAudioPlayerNode?
    @ObservationIgnored private var countdownTask: Task<Void, Never>?

    enum QRCaptureError: Error, LocalizedError {
        case photoPermissionDenied
        case snapshotFailed

        var errorDescription: String? {
            switch self {
            case .photoPermissionDenied:
                return "Chưa cấp quyền lưu ảnh vào Thư viện ảnh. Vui lòng bật trong Cài đặt iPhone."
            case .snapshotFailed:
                return "Không thể chụp ảnh màn hình mã QR."
            }
        }
    }

    /// Starts a 60-second silent background audio session to prevent iOS from suspending WKWebView.
    func startKeepAlive(durationSeconds: Int = 60) {
        stopKeepAlive()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100) else {
                return
            }
            buffer.frameLength = 44_100

            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0.0
            try engine.start()

            node.scheduleBuffer(buffer, at: nil, options: .loops)
            node.play()

            self.audioEngine = engine
            self.playerNode = node
            self.isActive = true
            self.remainingSeconds = durationSeconds

            self.countdownTask = Task { [weak self] in
                guard let self else { return }
                while self.remainingSeconds > 0 && !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { break }
                    self.remainingSeconds -= 1
                }
                if !Task.isCancelled {
                    self.stopKeepAlive()
                }
            }
        } catch {
            statusMessage = "Không thể bật giữ nền: \(error.localizedDescription)"
            stopKeepAlive()
        }
    }

    /// Stops the silent background audio session and releases AVFoundation resources.
    func stopKeepAlive() {
        countdownTask?.cancel()
        countdownTask = nil

        playerNode?.stop()
        audioEngine?.stop()
        playerNode = nil
        audioEngine = nil

        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        isActive = false
        remainingSeconds = 0
    }

    /// Captures the current WKWebView (QR code screen) and saves it to the iPhone Photo Library.
    func captureAndSaveQRToPhotos(from webView: WKWebView) async throws {
        let authStatus = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard authStatus == .authorized || authStatus == .limited else {
            throw QRCaptureError.photoPermissionDenied
        }

        let snapshot: UIImage
        do {
            snapshot = try await webView.takeSnapshot(configuration: nil)
        } catch {
            throw QRCaptureError.snapshotFailed
        }

        guard let pngData = snapshot.pngData() else {
            throw QRCaptureError.snapshotFailed
        }

        try await Self.saveImageDataToPhotos(pngData)
        statusMessage = "Đã lưu ảnh QR vào Ảnh. Mở app Zalo → Quét QR → Chọn ảnh mới nhất ngay!"
    }

    nonisolated private static func saveImageDataToPhotos(_ imageData: Data) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: imageData, options: nil)
        }
    }

    func clearStatusMessage() {
        statusMessage = nil
    }
}
