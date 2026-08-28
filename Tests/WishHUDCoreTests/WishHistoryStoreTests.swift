import Foundation
import XCTest
@testable import WishHUDCore

final class WishHistoryStoreTests: XCTestCase {
    func testPersistsSeparateUIDsAndReloads() async throws {
        let root = try makeTemporaryDirectory()
        let store = WishHistoryStore(rootURL: root)
        try await store.merge(
            records: [.fixture(id: "1", rank: 3, uid: "100000001")],
            region: "cn_gf01"
        )
        try await store.merge(
            records: [.fixture(id: "2", rank: 4, uid: "100000002")],
            region: "cn_qd01"
        )

        let archive = try await WishHistoryStore(rootURL: root).load()

        XCTAssertEqual(Set(archive.accounts.keys), ["100000001", "100000002"])
        XCTAssertEqual(archive.activeUID, "100000002")
    }

    func testCorruptPrimaryFallsBackToBackup() async throws {
        let root = try makeTemporaryDirectory()
        let store = WishHistoryStore(rootURL: root)
        try await store.merge(records: [.fixture(id: "1", rank: 3)], region: "cn_gf01")
        try await store.merge(records: [.fixture(id: "2", rank: 4)], region: "cn_gf01")
        try Data("broken".utf8).write(to: root.appendingPathComponent("history-v1.json"))

        let archive = try await WishHistoryStore(rootURL: root).load()

        XCTAssertFalse(archive.accounts.isEmpty)
    }

    func testCorruptPrimaryAndBackupStartEmptyWithWarning() async throws {
        let root = try makeTemporaryDirectory()
        try Data("broken-primary".utf8).write(to: root.appendingPathComponent("history-v1.json"))
        try Data("broken-backup".utf8).write(to: root.appendingPathComponent("history-v1.backup.json"))
        let store = WishHistoryStore(rootURL: root)

        let archive = try await store.load()
        let firstWarning = await store.consumeRecoveryWarning()
        let secondWarning = await store.consumeRecoveryWarning()

        XCTAssertTrue(archive.accounts.isEmpty)
        XCTAssertTrue(firstWarning)
        XCTAssertFalse(secondWarning)
    }
}
