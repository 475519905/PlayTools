import Foundation
import XCTest
@testable import WishHUDCore

final class WishHUDPathsTests: XCTestCase {
    func testUsesPlayCoverGenshinContainerInsteadOfProcessCachesDirectory() {
        let paths = WishHUDPaths(userHomeDirectoryPath: "/Users/tester")

        XCTAssertEqual(
            paths.cacheRootURL.path,
            "/Users/tester/Library/Containers/com.miHoYo.Yuanshen/Data/Library/Caches/WebKit/NetworkCache"
        )
        XCTAssertEqual(
            paths.storeRootURL.path,
            "/Users/tester/Library/Containers/io.playcover.PlayCover.WishHUD/WishHUD"
        )
    }
}
