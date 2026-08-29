import Foundation

public struct WishAuth: Equatable, Sendable, CustomStringConvertible {
    public static let endpoint = URL(
        string: "https://public-operation-hk4e.mihoyo.com/gacha_info/api/getGachaLog"
    )!

    public let authKey: String
    public let region: String
    public let language: String
    public let sourceQueryItems: [String: String]

    public init(
        authKey: String,
        region: String,
        language: String,
        sourceQueryItems: [String: String] = [:]
    ) {
        self.authKey = authKey
        self.region = region
        self.language = language
        self.sourceQueryItems = sourceQueryItems
    }

    public var description: String {
        "WishAuth(region: \(region), language: \(language), authKey: <redacted>)"
    }
}

public enum WishAuthError: Error, Equatable, LocalizedError {
    case notFound
    case invalidCandidate
    case unsupportedRegion

    public var errorDescription: String? {
        switch self {
        case .notFound:
            return "No wish-history authentication was found"
        case .invalidCandidate:
            return "The wish-history authentication candidate was invalid"
        case .unsupportedRegion:
            return "Only the Chinese Genshin Impact region is supported"
        }
    }
}
