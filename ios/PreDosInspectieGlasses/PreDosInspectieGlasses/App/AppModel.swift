import Foundation
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published var baseURLString: String
    @Published var pairingCode = ""
    @Published var token: String?
    @Published var userName = ""
    @Published var organizationName = ""
    @Published var inspections: [InspectieSummary] = []
    @Published var sites: [InspectieSite] = []
    @Published var selectedInspectionId: String?
    @Published var selectedSiteId: String?
    @Published var selectedDeviceId: String?
    @Published var resolution: StreamResolutionOption = .medium
    @Published var frameRate: StreamFrameRateOption = .fps24
    @Published var errorMessage = ""
    @Published var infoMessage = ""
    @Published var preview: UIImage?
    @Published var streamLabel = GlassesStreamState.stopped.label
    @Published var registrationLabel = GlassesRegistrationState.available.label
    @Published var glassesStatus = ""
    @Published var devices: [GlassesDeviceInfo] = []
    @Published var caption = ""
    @Published var heard = ""
    @Published var items: [InspectieItem] = []
    @Published var currentItemId: String?
    @Published var mockEnabled = false

    let glasses: GlassesBridging
    let speech = SpeechCoach()
    private var api: PredosAPI
    private var loop: InspectionLoop?

    init() {
        let stored = UserDefaults.standard.string(forKey: "predos.baseURL") ?? "https://predos-app.vercel.app"
        baseURLString = stored
        token = UserDefaults.standard.string(forKey: "predos.glassesToken")
        glasses = GlassesBridgeFactory.make()
        api = PredosAPI(baseURL: URL(string: stored) ?? URL(string: "https://predos-app.vercel.app")!, token: token)
        glasses.observe { [weak self] in
            Task { @MainActor in
                self?.syncGlasses()
            }
        }
        do {
            try glasses.configure()
        } catch {
            errorMessage = error.localizedDescription
        }
        syncGlasses()
    }

    func persistSettings() {
        UserDefaults.standard.set(baseURLString, forKey: "predos.baseURL")
        if let url = URL(string: baseURLString) {
            api.baseURL = url
        }
        if let token {
            UserDefaults.standard.set(token, forKey: "predos.glassesToken")
        } else {
            UserDefaults.standard.removeObject(forKey: "predos.glassesToken")
        }
        api.token = token
    }

    func handleOpenURL(_ url: URL) async {
        await glasses.handleOpenURL(url)
        syncGlasses()
    }

    func pair() async {
        errorMessage = ""
        persistSettings()
        do {
            let result = try await api.exchange(code: pairingCode, deviceName: UIDevice.current.name)
            token = result.token
            userName = result.user.name
            organizationName = result.organization.name
            persistSettings()
            try await refreshInspections()
            infoMessage = "De iOS-bril-app is gekoppeld aan \(organizationName)."
        } catch {
            handleAPIError(error)
        }
    }

    func refreshInspections() async throws {
        let payload = try await api.inspections()
        inspections = payload.inspections
        sites = payload.sites
        if selectedSiteId == nil {
            selectedSiteId = payload.sites.first?.id
        }
    }

    func signOut(reason: String = "Je bent uitgelogd. Koppel de iOS-bril-app opnieuw met een nieuwe code.") {
        speech.stopListening()
        loop = nil
        token = nil
        userName = ""
        organizationName = ""
        inspections = []
        sites = []
        selectedInspectionId = nil
        selectedSiteId = nil
        pairingCode = ""
        persistSettings()
        infoMessage = reason
        errorMessage = ""
    }

    func handleAPIError(_ error: Error) {
        if let apiError = error as? PredosAPIError, apiError.isUnauthorized {
            signOut(reason: apiError.localizedDescription)
            return
        }
        errorMessage = error.localizedDescription
    }

    func startNewInspection() async {
        guard let siteId = selectedSiteId ?? sites.first?.id else {
            errorMessage = "Kies eerst een vestiging."
            return
        }
        do {
            let id = try await api.startInspection(siteId: siteId, title: "Werkplekinspectie Ray-Ban Meta")
            selectedInspectionId = id
            try await refreshInspections()
        } catch {
            handleAPIError(error)
        }
    }

    func registerGlasses() async {
        do {
            try await glasses.startRegistration()
            syncGlasses()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func prepareCamera() async {
        do {
            let granted = try await glasses.refreshCameraPermission()
            if !granted {
                infoMessage = "PreDos opent Meta AI om cameratoegang voor de bril te vragen."
                let allowed = try await glasses.requestCameraPermission()
                if !allowed {
                    errorMessage = "Cameratoegang voor de Ray-Ban Meta is geweigerd."
                    return
                }
            }
            try await glasses.startSession(preferredDeviceId: selectedDeviceId)
            try await glasses.startStream(resolution: resolution, frameRate: frameRate)
            syncGlasses()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func startLoop() async {
        guard let id = selectedInspectionId else {
            errorMessage = "Kies of start eerst een inspectie."
            return
        }
        let allowed = await speech.requestPermissions()
        if !allowed {
            errorMessage = "Microfoon- of spraakherkenning is geweigerd."
            return
        }
        do {
            try GlassesAudioSession.activateHandsFree()
            let loop = InspectionLoop(api: api, glasses: glasses, speech: speech)
            loop.onChange = { [weak self] in
                Task { @MainActor in
                    self?.caption = loop.caption
                    self?.heard = loop.heard
                    self?.items = loop.inspection?.items ?? []
                    self?.currentItemId = loop.currentItemId
                }
            }
            loop.onUnauthorized = { [weak self] in
                self?.signOut(reason: "De brilkoppeling is verlopen of ingetrokken. Koppel opnieuw.")
            }
            self.loop = loop
            try await loop.load(id: id)
            items = loop.inspection?.items ?? []
            currentItemId = loop.currentItemId
            await loop.startHandsFree()
        } catch {
            handleAPIError(error)
        }
    }

    func sendManual(_ text: String) async {
        await loop?.handleTranscript(text)
    }

    func enableMock() {
        do {
            try glasses.enableMockDeviceKit()
            mockEnabled = true
            syncGlasses()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func syncGlasses() {
        preview = glasses.previewImage
        streamLabel = glasses.streamState.label
        registrationLabel = glasses.registrationState.label
        glassesStatus = glasses.statusMessage
        devices = glasses.devices
        mockEnabled = glasses.isMockEnabled
    }
}
