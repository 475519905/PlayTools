import Foundation

public protocol WishHTTPSession: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionWishHTTPSession: WishHTTPSession {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}

public actor WishAPIClient {
    private let session: any WishHTTPSession
    private let pageDelayNanoseconds: UInt64
    private let retryDelaysNanoseconds: [UInt64]

    public init(
        session: any WishHTTPSession = URLSessionWishHTTPSession(),
        pageDelayNanoseconds: UInt64 = 150_000_000,
        retryDelaysNanoseconds: [UInt64] = [250_000_000, 500_000_000]
    ) {
        self.session = session
        self.pageDelayNanoseconds = pageDelayNanoseconds
        self.retryDelaysNanoseconds = retryDelaysNanoseconds
    }

    public func fetch(auth: WishAuth, existingIDs: Set<String>) async throws -> WishSyncBatch {
        var records: [WishRecord] = []
        for type in ["301", "400", "302"] {
            records.append(contentsOf: try await fetchPool(
                type: type,
                auth: auth,
                existingIDs: existingIDs
            ))
        }
        return WishSyncBatch(
            records: WishHistoryMerger.merge(existing: [], incoming: records),
            region: auth.region
        )
    }

    private func fetchPool(
        type: String,
        auth: WishAuth,
        existingIDs: Set<String>
    ) async throws -> [WishRecord] {
        var records: [WishRecord] = []
        var endID = "0"
        var seenEndIDs: Set<String> = []

        while true {
            guard seenEndIDs.insert(endID).inserted else {
                throw WishAPIError.invalidResponse
            }
            let request = try makeRequest(type: type, auth: auth, endID: endID)
            let envelope = try await loadEnvelope(request)
            guard envelope.retcode == 0 else {
                throw WishAPIError.authentication
            }
            guard let page = envelope.data else {
                throw WishAPIError.invalidResponse
            }
            if page.list.isEmpty {
                break
            }

            var reachedExistingRecord = false
            for item in page.list {
                if existingIDs.contains(item.id) {
                    reachedExistingRecord = true
                    break
                }
                records.append(try map(item, requestedType: type))
            }
            if reachedExistingRecord {
                break
            }

            guard let nextEndID = page.list.last?.id, !nextEndID.isEmpty else {
                throw WishAPIError.invalidResponse
            }
            endID = nextEndID
            if pageDelayNanoseconds > 0 {
                try await Task.sleep(nanoseconds: pageDelayNanoseconds)
            }
        }
        return records
    }

    private func makeRequest(type: String, auth: WishAuth, endID: String) throws -> URLRequest {
        guard var components = URLComponents(url: WishAuth.endpoint, resolvingAgainstBaseURL: false) else {
            throw WishAPIError.invalidResponse
        }
        components.queryItems = [
            URLQueryItem(name: "authkey_ver", value: "1"),
            URLQueryItem(name: "sign_type", value: "2"),
            URLQueryItem(name: "auth_appid", value: "webview_gacha"),
            URLQueryItem(name: "init_type", value: type),
            URLQueryItem(name: "gacha_type", value: type),
            URLQueryItem(name: "lang", value: auth.language),
            URLQueryItem(name: "region", value: auth.region),
            URLQueryItem(name: "game_biz", value: "hk4e_cn"),
            URLQueryItem(name: "authkey", value: auth.authKey),
            URLQueryItem(name: "size", value: "20"),
            URLQueryItem(name: "end_id", value: endID)
        ]
        guard let url = components.url,
              url.scheme == "https",
              url.host == "public-operation-hk4e.mihoyo.com" else {
            throw WishAPIError.invalidResponse
        }
        return URLRequest(url: url)
    }

    private func loadEnvelope(_ request: URLRequest) async throws -> WishAPIEnvelope {
        var lastError: Error?
        for attempt in 0...retryDelaysNanoseconds.count {
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw WishAPIError.invalidResponse
                }
                if http.statusCode == 429 {
                    throw WishAPIError.rateLimited
                }
                if (500...599).contains(http.statusCode) {
                    throw WishAPIError.server(http.statusCode)
                }
                guard http.statusCode == 200 else {
                    throw WishAPIError.invalidResponse
                }
                return try JSONDecoder().decode(WishAPIEnvelope.self, from: data)
            } catch {
                lastError = error
                guard attempt < retryDelaysNanoseconds.count,
                      shouldRetry(error) else {
                    throw error
                }
                let delay = retryDelaysNanoseconds[attempt]
                if delay > 0 {
                    try await Task.sleep(nanoseconds: delay)
                }
            }
        }
        throw lastError ?? WishAPIError.invalidResponse
    }

    private func shouldRetry(_ error: Error) -> Bool {
        if error is URLError { return true }
        if let apiError = error as? WishAPIError {
            switch apiError {
            case .rateLimited, .server:
                return true
            case .authentication, .invalidResponse:
                return false
            }
        }
        return false
    }

    private func map(_ item: WishAPIRecord, requestedType: String) throws -> WishRecord {
        guard !item.uid.isEmpty,
              !item.id.isEmpty,
              item.count == "1",
              let rank = Int(item.rankType),
              (3...5).contains(rank) else {
            throw WishAPIError.invalidResponse
        }
        let pool: WishPool
        switch item.gachaType {
        case "301", "400":
            pool = .limitedCharacter
        case "302":
            pool = .weapon
        default:
            pool = requestedType == "302" ? .weapon : .limitedCharacter
        }
        return WishRecord(
            id: item.id,
            uid: item.uid,
            pool: pool,
            sourceGachaType: item.gachaType,
            name: item.name,
            itemType: item.itemType,
            rank: rank,
            time: item.time,
            language: item.lang
        )
    }
}
