import Foundation

public struct WishAccountArchive: Codable, Equatable, Sendable {
    public let uid: String
    public var region: String
    public var records: [WishRecord]

    public init(uid: String, region: String, records: [WishRecord]) {
        self.uid = uid
        self.region = region
        self.records = records
    }

    public func records(for pool: WishPool) -> [WishRecord] {
        records
            .filter { $0.pool == pool }
            .sorted(by: WishRecord.newestFirst)
    }
}

public struct WishArchive: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var activeUID: String?
    public var accounts: [String: WishAccountArchive]

    public init(
        schemaVersion: Int = Self.currentSchemaVersion,
        activeUID: String? = nil,
        accounts: [String: WishAccountArchive] = [:]
    ) {
        self.schemaVersion = schemaVersion
        self.activeUID = activeUID
        self.accounts = accounts
    }
}

extension WishRecord {
    static func newestFirst(_ lhs: WishRecord, _ rhs: WishRecord) -> Bool {
        if let left = UInt64(lhs.id), let right = UInt64(rhs.id) {
            return left > right
        }
        if lhs.time != rhs.time {
            return lhs.time > rhs.time
        }
        return lhs.id > rhs.id
    }
}

