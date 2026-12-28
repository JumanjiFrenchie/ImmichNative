import Foundation

struct ImmichAsset: Codable, Identifiable, Hashable {
    let id: String
    let type: String
    let originalFileName: String?
    let originalPath: String?
    let duration: String?
    let exifInfo: ExifInfo?
    let thumbhash: String?

    struct ExifInfo: Codable, Hashable {
        let dateTimeOriginal: String?
        let city: String?
        let country: String?
        let make: String?
        let model: String?

        private enum CodingKeys: String, CodingKey { case dateTimeOriginal, city, country, make, model }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            dateTimeOriginal = try? c.decodeIfPresent(String.self, forKey: .dateTimeOriginal)
            city = try? c.decodeIfPresent(String.self, forKey: .city)
            country = try? c.decodeIfPresent(String.self, forKey: .country)
            make = try? c.decodeIfPresent(String.self, forKey: .make)
            model = try? c.decodeIfPresent(String.self, forKey: .model)
        }
    }

    private enum CodingKeys: String, CodingKey { case id, type, originalFileName, originalPath, duration, exifInfo, thumbhash }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        type = (try? c.decodeIfPresent(String.self, forKey: .type)) ?? "IMAGE"
        originalFileName = try? c.decodeIfPresent(String.self, forKey: .originalFileName)
        originalPath = try? c.decodeIfPresent(String.self, forKey: .originalPath)
        duration = try? c.decodeIfPresent(String.self, forKey: .duration)
        exifInfo = try? c.decodeIfPresent(ExifInfo.self, forKey: .exifInfo)
        thumbhash = try? c.decodeIfPresent(String.self, forKey: .thumbhash)
    }

    var isVideo: Bool { type.uppercased() == "VIDEO" }
    var date: Date? {
        guard let value = exifInfo?.dateTimeOriginal else { return nil }
        return ISO8601DateFormatter().date(from: value)
            ?? DateFormatter.immichDate.date(from: value)
    }
}

enum MediaQuality: String, CaseIterable, Identifiable {
    case original, high, balanced, dataSaver
    var id: String { rawValue }
    var label: String {
        switch self { case .original: "Original"; case .high: "High"; case .balanced: "Balanced"; case .dataSaver: "Data saver" }
    }
    var thumbnailSize: String { self == .dataSaver ? "thumbnail" : "preview" }
}

private struct AssetPage: Decodable {
    let assets: [ImmichAsset]

    private enum CodingKeys: String, CodingKey { case assets }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let legacy = try? container.decode([ImmichAsset].self, forKey: .assets) {
            assets = legacy
        } else {
            let current = try container.decode(AssetPageContainer.self, forKey: .assets)
            assets = current.items
        }
    }
}

private struct AssetPageContainer: Decodable {
    let items: [ImmichAsset]
}
private struct LoginRequest: Codable { let email: String; let password: String }
private struct LoginResponse: Codable { let accessToken: String }

@MainActor
final class ImmichClient: ObservableObject {
    @Published var serverURL: String
    @Published private(set) var accessToken = UserDefaults.standard.string(forKey: "accessToken")
    @Published var apiKey = UserDefaults.standard.string(forKey: "apiKey") ?? ""
    @Published var mediaQuality: MediaQuality {
        didSet { UserDefaults.standard.set(mediaQuality.rawValue, forKey: "mediaQuality") }
    }

    var hasCredentials: Bool { !apiKey.isEmpty || accessToken != nil }

    init() {
        let saved = UserDefaults.standard.string(forKey: "serverURL") ?? "http://jonasbrothers.local:2283"
        serverURL = Self.withImmichPort(saved)
        mediaQuality = MediaQuality(rawValue: UserDefaults.standard.string(forKey: "mediaQuality") ?? "original") ?? .original
    }

    private static func withImmichPort(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let host = url.host, host.hasSuffix(".local"), url.port == nil else { return trimmed }
        return "\(url.scheme ?? "http")://\(host):2283\(url.path)"
    }

    func login(email: String, password: String) async throws {
        let response: LoginResponse = try await request("/api/auth/login", method: "POST", body: LoginRequest(email: email, password: password), authenticated: false)
        accessToken = response.accessToken
        UserDefaults.standard.set(response.accessToken, forKey: "accessToken")
    }

    func assets(page: Int = 1, size: Int = 200) async throws -> [ImmichAsset] {
        let body = ["page": page, "size": size, "withExif": true, "withPeople": false, "withStacked": true] as [String : Any]
        let data = try JSONSerialization.data(withJSONObject: body)
        let page: AssetPage = try await requestData("/api/search/metadata", method: "POST", bodyData: data)
        return page.assets
    }

    func mediaURL(for asset: ImmichAsset, video: Bool = false) -> URL? {
        let suffix = video ? "/api/assets/\(asset.id)/video/playback" : "/api/assets/\(asset.id)/thumbnail?size=preview&format=WEBP"
        return URL(string: serverURL.trimmingCharacters(in: .init(charactersIn: "/")) + suffix)
    }

    func thumbnailURL(for asset: ImmichAsset) -> URL? {
        let suffix = "/api/assets/\(asset.id)/thumbnail?size=\(mediaQuality.thumbnailSize)&format=WEBP"
        return URL(string: serverURL.trimmingCharacters(in: .init(charactersIn: "/")) + suffix)
    }

    func detailURL(for asset: ImmichAsset) -> URL? {
        if mediaQuality == .original { return originalURL(for: asset) }
        return asset.isVideo ? mediaURL(for: asset, video: true) : thumbnailURL(for: asset)
    }

    func originalURL(for asset: ImmichAsset) -> URL? {
        URL(string: serverURL.trimmingCharacters(in: .init(charactersIn: "/")) + "/api/assets/\(asset.id)/original")
    }

    func headers() -> [String: String] {
        if !apiKey.isEmpty { return ["x-api-key": apiKey] }
        if let accessToken { return ["Authorization": "Bearer \(accessToken)"] }
        return [:]
    }

    private func request<T: Decodable, B: Encodable>(_ path: String, method: String, body: B, authenticated: Bool = true) async throws -> T {
        let data = try JSONEncoder().encode(body)
        return try await requestData(path, method: method, bodyData: data, authenticated: authenticated)
    }

    private func requestData<T: Decodable>(_ path: String, method: String, bodyData: Data? = nil, authenticated: Bool = true) async throws -> T {
        guard let url = URL(string: serverURL.trimmingCharacters(in: .init(charactersIn: "/")) + path) else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = bodyData
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if authenticated { headers().forEach { request.setValue($1, forHTTPHeaderField: $0) } }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else { throw ImmichError.http((response as? HTTPURLResponse)?.statusCode ?? 0, String(data: data, encoding: .utf8) ?? "") }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

enum ImmichError: LocalizedError {
    case http(Int, String)
    var errorDescription: String? { if case let .http(code, message) = self { return "Immich returned HTTP \(code): \(message)" }; return nil }
}

extension DateFormatter {
    static let immichDate: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; return f }()
}
