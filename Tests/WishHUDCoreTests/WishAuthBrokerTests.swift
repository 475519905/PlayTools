import XCTest
@testable import WishHUDCore

final class WishAuthBrokerTests: XCTestCase {
    func testRequiresCapturedWebViewRequestBeforeRefresh() async {
        let broker = WishAuthBroker()

        do {
            _ = try await broker.locate()
            XCTFail("Expected missing WebView authentication")
        } catch {
            XCTAssertEqual(error as? WishAuthError, .notFound)
        }
    }

    func testReturnsMostRecentlyCapturedWebViewAuthentication() async throws {
        let broker = WishAuthBroker()
        let first = WishAuth(authKey: "first", region: "cn_gf01", language: "zh-cn")
        let newest = WishAuth(authKey: "newest", region: "cn_gf01", language: "zh-cn")

        await broker.update(first)
        await broker.update(newest)
        let located = try await broker.locate()

        XCTAssertEqual(located, newest)
    }
}
