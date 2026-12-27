import Foundation
import UIKit

#if canImport(MWDATCore) && canImport(MWDATCamera)
import MWDATCamera
import MWDATCore
#if canImport(MWDATMockDevice)
import MWDATMockDevice
#endif

@MainActor
final class DATGlassesBridge: GlassesBridging {
    private(set) var registrationState: GlassesRegistrationState = .unavailable
    private(set) var devices: [GlassesDeviceInfo] = []
    private(set) var streamState: GlassesStreamState = .stopped
    private(set) var previewImage: UIImage?
    private(set) var statusMessage: String = "Meta DAT is klaar om te configureren."
    private(set) var isMockEnabled = false

    private var session: DeviceSession?
    private var camera: Camera?
    private var wearablesTokens: [any AnyListenerToken] = []
    private var sessionTokens: [any AnyListenerToken] = []
    private var streamTokens: [any AnyListenerToken] = []
    private var observers: [() -> Void] = []
    private var photoContinuation: CheckedContinuation<UIImage, Error>?
    private var photoCaptureGeneration = 0
    private var latestFrame: UIImage?
    #if canImport(MWDATMockDevice)
    private var mockGlasses: (any MockGlasses)?
    #endif

    func configure() throws {
        try Wearables.configure()
        registrationState = mapRegistration(Wearables.shared.registrationState)
        observeWearables()
        statusMessage = "Meta Wearables Device Access Toolkit 1.0 is geconfigureerd."
        notify()
    }

    func handleOpenURL(_ url: URL) async {
        guard
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            components.queryItems?.contains(where: { $0.name == "metaWearablesAction" }) == true
        else { return }
        do {
            _ = try await Wearables.shared.handleUrl(url)
            registrationState = mapRegistration(Wearables.shared.registrationState)
            statusMessage = "Meta AI heeft de terugkeer naar PreDos afgehandeld."
        } catch {
            statusMessage = error.localizedDescription
        }
        notify()
    }

    func startRegistration() async throws {
        try await Wearables.shared.startRegistration()
        statusMessage = "Volg de registratie in de Meta AI-app."
        notify()
    }

    func startUnregistration() async throws {
        try await Wearables.shared.startUnregistration()
        notify()
    }

    func refreshCameraPermission() async throws -> Bool {
        try await Wearables.shared.checkPermissionStatus(.camera) == .granted
    }

    func requestCameraPermission() async throws -> Bool {
        try await Wearables.shared.requestPermission(.camera) == .granted
    }

    func startSession(preferredDeviceId: String?) async throws {
        stopSession()
        let wearables = Wearables.shared
        let selector: any DeviceSelector
        if let preferredDeviceId, !preferredDeviceId.isEmpty {
            selector = SpecificDeviceSelector(device: preferredDeviceId)
        } else {
            selector = AutoDeviceSelector(wearables: wearables)
        }
        let created = try wearables.createSession(deviceSelector: selector)
        session = created
        observeSession(created)
        let states = created.stateStream()
        try created.start()
        for await state in states {
            if state == .started { break }
            if state == .stopped {
                throw NSError(domain: "PreDosGlasses", code: 2, userInfo: [NSLocalizedDescriptionKey: "De brilsessie stopte voordat ze klaar was."])
            }
        }
        if let device = created.device {
            observeDevice(device)
        }
        statusMessage = "DeviceSession is gestart."
        notify()
    }

    func startStream(resolution: StreamResolutionOption, frameRate: StreamFrameRateOption) async throws {
        guard let session else {
            throw NSError(domain: "PreDosGlasses", code: 3, userInfo: [NSLocalizedDescriptionKey: "Start eerst de DeviceSession."])
        }
        if try await Wearables.shared.checkPermissionStatus(.camera) != .granted {
            throw NSError(domain: "PreDosGlasses", code: 4, userInfo: [NSLocalizedDescriptionKey: "Cameratoegang voor de bril is nog niet gegeven."])
        }
        let attempts: [(StreamResolutionOption, StreamFrameRateOption)] = [
            (resolution, frameRate),
            (resolution == .high ? .medium : .low, frameRate == .fps30 ? .fps24 : .fps15),
            (.low, .fps15),
        ]
        var lastError: Error?
        for attempt in attempts {
            do {
                try attachAndStart(session: session, resolution: attempt.0, frameRate: attempt.1)
                statusMessage = "Live stream op \(attempt.0.label), \(attempt.1.label)."
                notify()
                return
            } catch {
                lastError = error
                camera?.stop()
                camera = nil
            }
        }
        throw lastError ?? NSError(domain: "PreDosGlasses", code: 5, userInfo: [NSLocalizedDescriptionKey: "De brilstream kon niet starten."])
    }

    func stopStream() {
        camera?.stream.stop()
        camera?.stop()
        camera = nil
        streamTokens.removeAll()
        failPhotoWait(NSError(domain: "PreDosGlasses", code: 11, userInfo: [NSLocalizedDescriptionKey: "De brilstream is gestopt."]))
        streamState = .stopped
        notify()
    }

    func stopSession() {
        stopStream()
        session?.stop()
        session = nil
        sessionTokens.removeAll()
        notify()
    }

    func capturePhoto() async throws -> UIImage {
        guard let stream = camera?.stream else {
            if let frame = currentFrame() { return frame }
            throw NSError(domain: "PreDosGlasses", code: 6, userInfo: [NSLocalizedDescriptionKey: "Er is geen actieve brilstream."])
        }
        return try await withCheckedThrowingContinuation { continuation in
            photoContinuation = continuation
            let started = stream.capturePhoto(format: .jpeg)
            if !started {
                photoContinuation = nil
                if let frame = currentFrame() {
                    continuation.resume(returning: frame)
                } else {
                    continuation.resume(throwing: NSError(domain: "PreDosGlasses", code: 7, userInfo: [NSLocalizedDescriptionKey: "De foto-opname startte niet."]))
                }
                return
            }
            photoCaptureGeneration += 1
            let generation = photoCaptureGeneration
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                guard generation == self.photoCaptureGeneration else { return }
                self.failPhotoWait(NSError(domain: "PreDosGlasses", code: 12, userInfo: [NSLocalizedDescriptionKey: "De brilfoto kwam niet binnen."]))
            }
        }
    }

    func currentFrame() -> UIImage? {
        latestFrame ?? previewImage
    }

    func enableMockDeviceKit() throws {
        #if canImport(MWDATMockDevice)
        MockDeviceKit.shared.enable()
        let glasses = try MockDeviceKit.shared.pairGlasses(model: .rayBanMeta)
        glasses.powerOn()
        glasses.unfold()
        glasses.don()
        glasses.services.camera.setCameraFeed(cameraFacing: .back)
        mockGlasses = glasses
        isMockEnabled = true
        statusMessage = "Mock Device Kit is actief met een gesimuleerde Ray-Ban Meta."
        notify()
        #else
        throw NSError(domain: "PreDosGlasses", code: 8, userInfo: [NSLocalizedDescriptionKey: "MWDATMockDevice is niet beschikbaar."])
        #endif
    }

    func disableMockDeviceKit() {
        #if canImport(MWDATMockDevice)
        MockDeviceKit.shared.disable()
        mockGlasses = nil
        #endif
        isMockEnabled = false
        notify()
    }

    func simulateTap() {
        #if canImport(MWDATMockDevice)
        mockGlasses?.services.captouch.tap()
        #endif
    }

    func simulateDoff() {
        #if canImport(MWDATMockDevice)
        mockGlasses?.doff()
        #endif
    }

    func simulateFold() {
        #if canImport(MWDATMockDevice)
        mockGlasses?.fold()
        #endif
    }

    func simulateDon() {
        #if canImport(MWDATMockDevice)
        mockGlasses?.unfold()
        mockGlasses?.don()
        #endif
    }

    func observe(_ handler: @escaping () -> Void) {
        observers.append(handler)
    }

    private func attachAndStart(session: DeviceSession, resolution: StreamResolutionOption, frameRate: StreamFrameRateOption) throws {
        camera?.stop()
        let config = StreamConfiguration(
            videoCodec: .raw,
            resolution: mapResolution(resolution),
            frameRate: frameRate.rawValue
        )
        guard let attached = try session.addCamera(config: config) else {
            throw NSError(domain: "PreDosGlasses", code: 9, userInfo: [NSLocalizedDescriptionKey: "De camera kon niet aan de sessie worden gekoppeld."])
        }
        camera = attached
        let stream = attached.stream
        streamTokens.append(stream.statePublisher.listen { [weak self] state in
            Task { @MainActor in
                self?.streamState = self?.mapStream(state) ?? .stopped
                self?.handleStreamState(state)
                self?.notify()
            }
        })
        streamTokens.append(stream.videoFramePublisher.listen { [weak self] frame in
            guard let image = frame.makeUIImage() else { return }
            Task { @MainActor in
                self?.latestFrame = image
                self?.previewImage = image
                self?.notify()
            }
        })
        streamTokens.append(stream.photoDataPublisher.listen { [weak self] photo in
            Task { @MainActor in
                self?.finishPhoto(photo.data)
            }
        })
        streamTokens.append(stream.errorPublisher.listen { [weak self] error in
            Task { @MainActor in
                self?.statusMessage = error.localizedDescription
                self?.failPhotoWait(error)
                self?.notify()
            }
        })
        stream.start()
    }

    private func finishPhoto(_ data: Data) {
        guard let continuation = photoContinuation else { return }
        photoContinuation = nil
        photoCaptureGeneration += 1
        if let image = UIImage(data: data) {
            continuation.resume(returning: image)
        } else if let frame = currentFrame() {
            continuation.resume(returning: frame)
        } else {
            continuation.resume(throwing: NSError(domain: "PreDosGlasses", code: 10, userInfo: [NSLocalizedDescriptionKey: "De brilfoto kon niet worden gelezen."]))
        }
    }

    private func failPhotoWait(_ error: Error) {
        guard let continuation = photoContinuation else { return }
        photoContinuation = nil
        if let frame = currentFrame() {
            continuation.resume(returning: frame)
        } else {
            continuation.resume(throwing: error)
        }
    }

    private func observeWearables() {
        wearablesTokens.append(Wearables.shared.addRegistrationStateListener { [weak self] state in
            Task { @MainActor in
                self?.registrationState = self?.mapRegistration(state) ?? .unavailable
                self?.notify()
            }
        })
        wearablesTokens.append(Wearables.shared.addDevicesListener { [weak self] ids in
            Task { @MainActor in
                self?.devices = ids.map { id in
                    let device = Wearables.shared.deviceForIdentifier(id)
                    return GlassesDeviceInfo(id: id, name: device?.nameOrId() ?? id)
                }
                self?.notify()
            }
        })
    }

    private func observeSession(_ session: DeviceSession) {
        sessionTokens.append(session.statePublisher.listen { [weak self] state in
            Task { @MainActor in
                switch state {
                case .paused:
                    self?.statusMessage = "De bril pauzeerde de sessie, bijvoorbeeld na een tik."
                    self?.streamState = .paused
                case .started:
                    self?.statusMessage = "De brilsessie is actief."
                case .stopped:
                    self?.statusMessage = "De brilsessie is gestopt. Open de pootjes en start opnieuw."
                    self?.streamState = .stopped
                default:
                    break
                }
                self?.notify()
            }
        })
        sessionTokens.append(session.errorPublisher.listen { [weak self] error in
            Task { @MainActor in
                self?.statusMessage = error.localizedDescription
                self?.notify()
            }
        })
    }

    private func observeDevice(_ device: Device) {
        sessionTokens.append(device.addDeviceStateListener { [weak self] state in
            Task { @MainActor in
                if state.hingeState == .closed {
                    self?.statusMessage = "De pootjes zijn gesloten. De stream stopt tot je de bril opnieuw openvouwt."
                } else if state.donState == .doffed {
                    self?.statusMessage = "De bril is afgezet. Dosy pauzeert tot je hem opnieuw opzet."
                } else if state.donState == .donned {
                    self?.statusMessage = "De bril wordt gedragen."
                }
                self?.notify()
            }
        })
    }

    private func handleStreamState(_ state: StreamState) {
        switch state {
        case .paused:
            statusMessage = "Tik op de bril of zeg hervat om de stream verder te zetten."
        case .waitingForDevice:
            statusMessage = "Wacht tot de Ray-Ban Meta beschikbaar is."
        case .streaming:
            statusMessage = "Live brilcamera is actief."
        default:
            break
        }
    }

    private func mapRegistration(_ state: RegistrationState) -> GlassesRegistrationState {
        switch state {
        case .unavailable: return .unavailable
        case .available: return .available
        case .registering: return .registering
        case .registered: return .registered
        @unknown default: return .unavailable
        }
    }

    private func mapStream(_ state: StreamState) -> GlassesStreamState {
        switch state {
        case .waitingForDevice: return .waitingForDevice
        case .starting: return .starting
        case .streaming: return .streaming
        case .paused: return .paused
        case .stopping: return .stopping
        case .stopped: return .stopped
        @unknown default: return .stopped
        }
    }

    private func mapResolution(_ value: StreamResolutionOption) -> StreamingResolution {
        switch value {
        case .low: return .low
        case .medium: return .medium
        case .high: return .high
        }
    }

    private func notify() {
        observers.forEach { $0() }
    }
}
#endif
