import XCTest
@testable import WishHUDCore

final class WishHUDPresentationTests: XCTestCase {
    func testFormatsExactAndLowerBoundCounts() {
        let state = WishHUDState(
            counts: WishHUDCounts(character: .exact(42), weapon: .lowerBound(17)),
            status: .idle
        )

        let presentation = WishHUDPresentation(state: state)

        XCTAssertEqual(presentation.characterText, "角色 42 / 90")
        XCTAssertEqual(presentation.weaponText, "武器 ≥17")
        XCTAssertEqual(presentation.symbolName, "arrow.clockwise")
        XCTAssertNil(presentation.message)
    }

    func testMapsErrorsToFixedChineseMessages() {
        XCTAssertEqual(
            WishHUDPresentation(state: WishHUDState(counts: nil, status: .needsWishHistory)).message,
            "请打开祈愿历史后刷新"
        )
        XCTAssertEqual(
            WishHUDPresentation(state: WishHUDState(counts: nil, status: .offline)).message,
            "网络不可用"
        )
        XCTAssertEqual(
            WishHUDPresentation(state: WishHUDState(counts: nil, status: .failed("raw secret"))).message,
            "刷新失败"
        )
    }

    func testLoadingUsesActivityIndicatorAndDisablesRefresh() {
        let presentation = WishHUDPresentation(
            state: WishHUDState(counts: nil, status: .loading)
        )

        XCTAssertTrue(presentation.isLoading)
        XCTAssertFalse(presentation.isRefreshEnabled)
        XCTAssertNil(presentation.symbolName)
    }
}
