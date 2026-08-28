import Foundation

public enum WishPool: String, Codable, Sendable {
    case limitedCharacter
    case weapon
}

public struct WishRecord: Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let uid: String
    public let pool: WishPool
    public let sourceGachaType: String
    public let name: String
    public let itemType: String
    public let rank: Int
    public let time: String
    public let language: String

    public init(
        id: String,
        uid: String,
        pool: WishPool,
        sourceGachaType: String,
        name: String,
        itemType: String,
        rank: Int,
        time: String,
        language: String
    ) {
        self.id = id
        self.uid = uid
        self.pool = pool
        self.sourceGachaType = sourceGachaType
        self.name = name
        self.itemType = itemType
        self.rank = rank
        self.time = time
        self.language = language
    }
}

