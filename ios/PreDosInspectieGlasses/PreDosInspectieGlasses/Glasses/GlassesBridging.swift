import Foundation
import UIKit

protocol GlassesBridging: AnyObject {
    var registrationState: GlassesRegistrationState { get }
    var devices: [GlassesDeviceInfo] { get }
    var streamState: GlassesStreamState { get }
    var previewImage: UIImage? { get }
    var statusMessage: String { get }
    var isMockEnabled: Bool { get }

    func configure() throws
    func handleOpenURL(_ url: URL) async
    func startRegistration() async throws
    func startUnregistration() async throws
    func refreshCameraPermission() async throws -> Bool
    func requestCameraPermission() async throws -> Bool
    func startSession(preferredDeviceId: String?) async throws
    func startStream(resolution: StreamResolutionOption, frameRate: StreamFrameRateOption) async throws
    func stopStream()
    func stopSession()
    func capturePhoto() async throws -> UIImage
    func currentFrame() -> UIImage?
    func enableMockDeviceKit() throws
    func disableMockDeviceKit()
    func simulateTap()
    func simulateDoff()
    func simulateFold()
    func simulateDon()
    func observe(_ handler: @escaping () -> Void)
}
