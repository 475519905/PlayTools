import Foundation
@testable import WishHUDCore

func makeTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

extension WishRecord {
    static func fixture(
        id: String,
        rank: Int,
        pool: WishPool = .limitedCharacter,
        uid: String = "100000001"
    ) -> WishRecord {
        WishRecord(
            id: id,
            uid: uid,
            pool: pool,
            sourceGachaType: pool == .weapon ? "302" : "301",
            name: "Test Item",
            itemType: rank == 5 ? "角色" : "武器",
            rank: rank,
            time: "2026-08-28 12:00:00",
            language: "zh-cn"
        )
    }
}

