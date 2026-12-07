import Foundation

enum APIError: LocalizedError {
    case badURL
    case server(Int)
    case noAudio

    var errorDescription: String? {
        switch self {
        case .badURL: return "The server address looks invalid."
        case .server(let code): return "The server answered with an error (\(code))."
        case .noAudio: return "No audio available for this track."
        }
    }
}

/// Thin client for the backend in /backend. The server address is editable in Library > Settings.
enum API {
    static let baseKey = "apiBase"
    static let defaultBase = "http://localhost:3000"

    static var base: URL {
        let raw = (UserDefaults.standard.string(forKey: baseKey) ?? defaultBase)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return URL(string: raw.isEmpty ? defaultBase : raw) ?? URL(string: defaultBase)!
    }

    /// `path` must already be percent-encoded.
    static func endpoint(_ path: String, query: [URLQueryItem] = []) throws -> URL {
        guard var comps = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw APIError.badURL }
        var prefix = comps.percentEncodedPath
        if prefix.hasSuffix("/") { prefix.removeLast() }
        comps.percentEncodedPath = prefix + path
        comps.queryItems = query.isEmpty ? nil : query
        guard let url = comps.url else { throw APIError.badURL }
        return url
    }

    private static func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        var request = URLRequest(url: try endpoint(path, query: query))
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.server(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func search(_ query: String) async throws -> [Track] {
        let response: SearchResponse = try await get("/api/search", query: [URLQueryItem(name: "q", value: query)])
        return response.tracks
    }

    static func home() async throws -> [HomeSection] {
        let response: HomeResponse = try await get("/api/home")
        return response.sections
    }

    static func health() async throws -> HealthResponse {
        try await get("/api/health")
    }

    /// Playable URL for a track: uses the track's own audioUrl, otherwise asks the backend to resolve it.
    static func audioURL(for track: Track) async throws -> URL {
        var raw = track.audioUrl
        if raw == nil {
            var allowed = CharacterSet.urlPathAllowed
            allowed.remove("/")
            let encodedID = track.id.addingPercentEncoding(withAllowedCharacters: allowed) ?? track.id
            let response: ResolveResponse = try await get("/api/track/" + encodedID)
            raw = response.audioUrl
        }
        guard let raw, let url = URL(string: raw, relativeTo: base)?.absoluteURL else { throw APIError.noAudio }
        return url
    }
}
