import XCTest
@testable import WishHUDCore

final class WishHUDSettingsStoreTests: XCTestCase {
    func testPersistsVisibilitySetting() async throws {
        let root = try makeTemporaryDirectory()
        let store = WishHUDSettingsStore(rootURL: root)
        try await store.save(WishHUDSettings(isVisible: false))

        let reloaded = try await WishHUDSettingsStore(rootURL: root).load()

        XCTAssertEqual(reloaded, WishHUDSettings(isVisible: false))
    }
}

