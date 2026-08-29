import Foundation

struct WishAPIEnvelope: Decodable {
    let retcode: Int
    let message: String
    let data: WishAPIData?
}

struct WishAPIData: Decodable {
    let list: [WishAPIRecord]
    let region: String?
}

struct WishAPIRecord: Decodable {
    let uid: String
    let gachaType: String
    let count: String
    let time: String
    let name: String
    let lang: String
    let itemType: String
    let rankType: String
    let id: String

    enum CodingKeys: String, CodingKey {
        case uid, count, time, name, lang, id
        case gachaType = "gacha_type"
        case itemType = "item_type"
        case rankType = "rank_type"
    }
}

public struct WishSyncBatch: Equatable, Sendable {
    public let records: [WishRecord]
    public let region: String

    public init(records: [WishRecord], region: String) {
        self.records = records
        self.region = region
    }
}

public enum WishAPIError: Error, Equatable, LocalizedError {
    case invalidResponse
    case authentication(retcode: Int)
    case rateLimited
    case server(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "The wish-history service returned an invalid response"
        case let .authentication(retcode):
            return "Wish-history authentication failed with code \(retcode)"
        case .rateLimited:
            return "The wish-history service rate limited the request"
        case let .server(status):
            return "The wish-history service failed with status \(status)"
        }
    }
}
