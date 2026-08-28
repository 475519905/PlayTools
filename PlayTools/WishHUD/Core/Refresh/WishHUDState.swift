import Foundation

public struct WishHUDCounts: Equatable, Sendable {
    public let character: WishCounterResult
    public let weapon: WishCounterResult

    public init(character: WishCounterResult, weapon: WishCounterResult) {
        self.character = character
        self.weapon = weapon
    }
}

public enum WishHUDStatus: Equatable, Sendable {
    case idle
    case loading
    case success
    case needsWishHistory
    case offline
    case failed(String)
}

public struct WishHUDState: Equatable, Sendable {
    public let counts: WishHUDCounts?
    public let status: WishHUDStatus

    public init(counts: WishHUDCounts?, status: WishHUDStatus) {
        self.counts = counts
        self.status = status
    }
}

public protocol WishAuthLocating: Sendable {
    func locate() async throws -> WishAuth
}

public protocol WishSyncing: Sendable {
    func fetch(auth: WishAuth, existingIDs: Set<String>) async throws -> WishSyncBatch
}

public protocol WishHistoryStoring: Sendable {
    func load() async throws -> WishArchive
    func merge(records: [WishRecord], region: String) async throws
    func snapshot() async throws -> WishArchive
    func consumeRecoveryWarning() async -> Bool
}

public struct ClosureWishAuthLocator: WishAuthLocating {
    private let operation: @Sendable () async throws -> WishAuth

    public init(operation: @escaping @Sendable () async throws -> WishAuth) {
        self.operation = operation
    }

    public func locate() async throws -> WishAuth {
        try await operation()
    }
}

extension WishAPIClient: WishSyncing {}
extension WishHistoryStore: WishHistoryStoring {}

