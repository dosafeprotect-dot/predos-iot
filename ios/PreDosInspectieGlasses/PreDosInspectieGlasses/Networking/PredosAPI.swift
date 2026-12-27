import Foundation

enum PredosAPIError: LocalizedError {
    case message(String)
    case unauthorized(String)

    var errorDescription: String? {
        switch self {
        case .message(let text), .unauthorized(let text): return text
        }
    }

    var isUnauthorized: Bool {
        if case .unauthorized = self { return true }
        return false
    }
}

final class PredosAPI {
    var baseURL: URL
    var token: String?

    init(baseURL: URL, token: String? = nil) {
        self.baseURL = baseURL
        self.token = token
    }

    func exchange(code: String, deviceName: String) async throws -> PairExchangeResponse {
        try await post("/api/inspectie/glasses/pair/exchange", body: [
            "code": code,
            "deviceName": deviceName,
        ], authorized: false)
    }

    func inspections() async throws -> (inspections: [InspectieSummary], sites: [InspectieSite]) {
        struct Payload: Decodable {
            let inspections: [InspectieSummary]
            let sites: [InspectieSite]
        }
        let payload: Payload = try await get("/api/inspectie/glasses/inspections")
        return (payload.inspections, payload.sites)
    }

    func startInspection(siteId: String, title: String) async throws -> String {
        struct Payload: Decodable { let id: String }
        let payload: Payload = try await post("/api/inspectie/glasses/inspections", body: [
            "siteId": siteId,
            "title": title,
            "mode": "STANDAARD",
        ])
        return payload.id
    }

    func inspection(id: String) async throws -> InspectieDetail {
        struct Payload: Decodable { let inspection: InspectieDetail }
        let payload: Payload = try await get("/api/inspectie/glasses/inspections/\(id)")
        return payload.inspection
    }

    func turn(inspectionId: String, transcript: String, currentItemId: String?, imageDataUrl: String?) async throws -> InspectieTurnResponse {
        var body: [String: Any] = ["transcript": transcript]
        if let currentItemId { body["currentItemId"] = currentItemId }
        if let imageDataUrl { body["imageDataUrl"] = imageDataUrl }
        return try await post("/api/inspectie/glasses/inspections/\(inspectionId)/turn", body: body)
    }

    func complete(inspectionId: String) async throws -> String {
        struct Payload: Decodable { let message: String }
        let payload: Payload = try await post("/api/inspectie/glasses/inspections/\(inspectionId)/complete", body: [:])
        return payload.message
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try await send(path: path, method: "GET", body: nil, authorized: true)
    }

    private func post<T: Decodable>(_ path: String, body: [String: Any], authorized: Bool = true) async throws -> T {
        try await send(path: path, method: "POST", body: body, authorized: authorized)
    }

    private func send<T: Decodable>(path: String, method: String, body: [String: Any]?, authorized: Bool) async throws -> T {
        guard let url = URL(string: path, relativeTo: baseURL) else {
            throw PredosAPIError.message("De PreDos-URL is ongeldig.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if authorized, let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 {
            let decoded = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw PredosAPIError.unauthorized(decoded?.error ?? "De brilkoppeling is verlopen of ingetrokken.")
        }
        if status >= 400 {
            let decoded = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw PredosAPIError.message(decoded?.error ?? "PreDos gaf een fout (\(status)).")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
