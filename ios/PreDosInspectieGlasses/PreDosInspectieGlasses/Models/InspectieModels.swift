import Foundation
import UIKit

enum StreamResolutionOption: String, CaseIterable, Identifiable {
    case low
    case medium
    case high

    var id: String { rawValue }

    var label: String {
        switch self {
        case .low: return "Laag (360×640)"
        case .medium: return "Middel (504×896)"
        case .high: return "Hoog (720×1280)"
        }
    }
}

enum StreamFrameRateOption: UInt, CaseIterable, Identifiable {
    case fps15 = 15
    case fps24 = 24
    case fps30 = 30

    var id: UInt { rawValue }
    var label: String { "\(rawValue) fps" }
}

enum GlassesStreamState: String {
    case waitingForDevice
    case starting
    case streaming
    case paused
    case stopping
    case stopped

    var label: String {
        switch self {
        case .waitingForDevice: return "Wacht op de bril"
        case .starting: return "Stream start"
        case .streaming: return "Live brilcamera"
        case .paused: return "Stream gepauzeerd"
        case .stopping: return "Stream stopt"
        case .stopped: return "Stream gestopt"
        }
    }
}

enum GlassesRegistrationState: String {
    case unavailable
    case available
    case registering
    case registered

    var label: String {
        switch self {
        case .unavailable: return "Registratie niet beschikbaar"
        case .available: return "Klaar om te registreren"
        case .registering: return "Registratie bezig"
        case .registered: return "Geregistreerd bij Meta AI"
        }
    }
}

struct GlassesDeviceInfo: Identifiable, Hashable {
    let id: String
    let name: String
}

struct InspectieSummary: Identifiable, Decodable, Hashable {
    let id: String
    let title: String
    let location: String
    let status: String
    let siteName: String
}

struct InspectieSite: Identifiable, Decodable, Hashable {
    let id: String
    let name: String
}

struct InspectieItem: Identifiable, Decodable, Hashable {
    let id: String
    let title: String
    let prompt: String
    let templateKey: String
    let assessment: String
    let findingText: String
    let visual: Bool?
    let question: String?
}

struct InspectieDetail: Decodable {
    let id: String
    let title: String
    let location: String
    let status: String
    let siteName: String
    let inspectorName: String
    let items: [InspectieItem]
}

struct InspectieTurnResponse: Decodable {
    let spoken: String
    let reply: String
    let action: String
    let currentItemId: String
    let filledItemId: String?
}

struct PairExchangeResponse: Decodable {
    let token: String
    let user: PairUser
    let organization: PairOrg
}

struct PairUser: Decodable {
    let id: String
    let name: String
    let role: String
}

struct PairOrg: Decodable {
    let id: String
    let name: String
}

struct APIErrorBody: Decodable {
    let error: String?
}

extension UIImage {
    func jpegDataURL(quality: CGFloat = 0.72) -> String? {
        guard let data = jpegData(compressionQuality: quality) else { return nil }
        return "data:image/jpeg;base64,\(data.base64EncodedString())"
    }
}
