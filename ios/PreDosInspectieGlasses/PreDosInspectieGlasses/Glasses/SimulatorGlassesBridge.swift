import Foundation
import UIKit

@MainActor
final class SimulatorGlassesBridge: GlassesBridging {
    private(set) var registrationState: GlassesRegistrationState = .available
    private(set) var devices: [GlassesDeviceInfo] = [
        GlassesDeviceInfo(id: "mock-rayban-gen2", name: "Ray-Ban Meta (simulator)"),
    ]
    private(set) var streamState: GlassesStreamState = .stopped
    private(set) var previewImage: UIImage?
    private(set) var statusMessage: String = "Simulator-modus: de inspectieflow werkt zonder fysieke bril."
    private(set) var isMockEnabled = true

    private var observers: [() -> Void] = []
    private var timer: Timer?
    private var tick = 0

    func configure() throws {
        statusMessage = "Simulator-modus is actief. Koppel Meta DAT in Xcode voor een echte Ray-Ban Meta."
        notify()
    }

    func handleOpenURL(_ url: URL) async {}

    func startRegistration() async throws {
        registrationState = .registered
        statusMessage = "Simulator-registratie is voltooid."
        notify()
    }

    func startUnregistration() async throws {
        registrationState = .available
        notify()
    }

    func refreshCameraPermission() async throws -> Bool { true }

    func requestCameraPermission() async throws -> Bool { true }

    func startSession(preferredDeviceId: String?) async throws {
        statusMessage = preferredDeviceId == nil ? "Automatische brilkeuze in de simulator." : "Gekozen simulatorbril is verbonden."
        notify()
    }

    func startStream(resolution: StreamResolutionOption, frameRate: StreamFrameRateOption) async throws {
        streamState = .waitingForDevice
        notify()
        streamState = .starting
        notify()
        streamState = .streaming
        statusMessage = "Simulatorstream \(resolution.label), \(frameRate.label)."
        startPreviewTimer()
        notify()
    }

    func stopStream() {
        timer?.invalidate()
        timer = nil
        streamState = .stopped
        notify()
    }

    func stopSession() {
        stopStream()
        statusMessage = "Simulatorsessie gestopt."
        notify()
    }

    func capturePhoto() async throws -> UIImage {
        currentFrame() ?? placeholderImage()
    }

    func currentFrame() -> UIImage? {
        previewImage ?? placeholderImage()
    }

    func enableMockDeviceKit() throws {
        isMockEnabled = true
        registrationState = .registered
        statusMessage = "Mock/simulator-modus staat aan."
        notify()
    }

    func disableMockDeviceKit() {
        isMockEnabled = false
        notify()
    }

    func simulateTap() {
        streamState = streamState == .paused ? .streaming : .paused
        statusMessage = streamState == .paused ? "Tik op de bril: stream gepauzeerd." : "Tweede tik: stream hervat."
        notify()
    }

    func simulateDoff() {
        streamState = .paused
        statusMessage = "Bril afgezet. Inspectie gepauzeerd."
        notify()
    }

    func simulateFold() {
        stopStream()
        statusMessage = "Pootjes gesloten. Stream gestopt."
        notify()
    }

    func simulateDon() {
        statusMessage = "Bril opnieuw opgezet. Start de stream opnieuw."
        notify()
    }

    func observe(_ handler: @escaping () -> Void) {
        observers.append(handler)
    }

    private func startPreviewTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick += 1
                self?.previewImage = self?.placeholderImage()
                self?.notify()
            }
        }
    }

    private func placeholderImage() -> UIImage {
        let size = CGSize(width: 504, height: 896)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            UIColor(white: 0.12, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let text = "Ray-Ban Meta simulator\nframe \(tick)"
            let attrs: [NSAttributedString.Key: Any] = [
                .foregroundColor: UIColor.white,
                .font: UIFont.systemFont(ofSize: 28, weight: .semibold),
            ]
            text.draw(in: CGRect(x: 32, y: 380, width: 440, height: 120), withAttributes: attrs)
        }
    }

    private func notify() {
        observers.forEach { $0() }
    }
}

enum GlassesBridgeFactory {
    @MainActor
    static func make() -> GlassesBridging {
        #if canImport(MWDATCore) && canImport(MWDATCamera)
        return DATGlassesBridge()
        #else
        return SimulatorGlassesBridge()
        #endif
    }
}
