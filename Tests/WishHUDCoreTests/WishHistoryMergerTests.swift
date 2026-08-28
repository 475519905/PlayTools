import XCTest
@testable import WishHUDCore

final class WishHistoryMergerTests: XCTestCase {
    func testMergesConcurrentCharacterBannersWithoutDuplicates() {
        let existing = [WishRecord.fixture(id: "100", rank: 3)]
        let incoming = [
            WishRecord.fixture(id: "110", rank: 4),
            WishRecord.fixture(id: "100", rank: 3)
        ]

        let merged = WishHistoryMerger.merge(existing: existing, incoming: incoming)

        XCTAssertEqual(merged.map(\.id), ["110", "100"])
    }

    func testAccountKeepsWeaponAndCharacterRecordsSeparate() {
        let records = [
            WishRecord.fixture(id: "20", rank: 3, pool: .weapon),
            WishRecord.fixture(id: "10", rank: 3, pool: .limitedCharacter)
        ]
        let account = WishAccountArchive(uid: "100000001", region: "cn_gf01", records: records)

        XCTAssertEqual(account.records(for: .weapon).map(\.id), ["20"])
        XCTAssertEqual(account.records(for: .limitedCharacter).map(\.id), ["10"])
    }
}

