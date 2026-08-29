import Foundation
import XCTest
@testable import WishHUDCore

final class WishAuthKeyLocatorTests: XCTestCase {
    func testDistantPastScanKeepsCandidatesWhenSandboxHidesMetadata() {
        XCTAssertTrue(WishAuthKeyLocator.shouldIncludeCandidate(
            path: "/tmp/NetworkCache/Version 17/Records/hash/record",
            isRegularFile: nil,
            modificationDate: nil,
            modifiedAfter: .distantPast
        ))
    }

    func testExtractsChineseWishAuthFromBinaryCache() throws {
        let url = "https://webstatic.mihoyo.com/hk4e/event/e20190909gacha-v3/index.html" +
            "?authkey_ver=1&sign_type=2&auth_appid=webview_gacha" +
            "&gacha_id=test-gacha&timestamp=1786492325&device_type=mobile" +
            "&game_version=CNRELiOS7.0.0_TEST&plat_type=ios&win_mode=fullscreen" +
            "&lang=zh-cn&region=cn_gf01&authkey=secret-value&game_biz=hk4e_cn"
        var data = Data([0, 255, 1, 2])
        data.append(Data(url.utf8))
        data.append(Data([0, 0, 4]))

        let auth = try WishAuthKeyLocator.extract(from: data)

        XCTAssertEqual(auth.region, "cn_gf01")
        XCTAssertEqual(auth.language, "zh-cn")
        XCTAssertEqual(auth.authKey, "secret-value")
        XCTAssertEqual(auth.sourceQueryItems["gacha_id"], "test-gacha")
        XCTAssertEqual(auth.sourceQueryItems["game_version"], "CNRELiOS7.0.0_TEST")
        XCTAssertEqual(auth.sourceQueryItems["plat_type"], "ios")
        XCTAssertFalse(String(describing: auth).contains("secret-value"))
    }

    func testNormalizesHTMLEscapedQuerySeparators() throws {
        let url = "https://webstatic.mihoyo.com/gacha/index.html" +
            "?authkey=secret&amp;region=cn_qd01&amp;lang=zh-cn&amp;game_biz=hk4e_cn"

        let auth = try WishAuthKeyLocator.extract(from: Data(url.utf8))

        XCTAssertEqual(auth.authKey, "secret")
        XCTAssertEqual(auth.region, "cn_qd01")
    }

    func testRejectsInternationalGameBiz() {
        let data = Data(
            "https://example.hoyoverse.com/?authkey=x&region=os_usa&game_biz=hk4e_global".utf8
        )

        XCTAssertThrowsError(try WishAuthKeyLocator.extract(from: data))
    }

    func testLocatorUsesNewestValidCandidate() throws {
        let root = try makeTemporaryDirectory()
        let records = root.appendingPathComponent("Version 17/Records", isDirectory: true)
        try FileManager.default.createDirectory(at: records, withIntermediateDirectories: true)
        let old = records.appendingPathComponent("old")
        let newest = records.appendingPathComponent("new")
        try Data(validWishURL(authKey: "old-secret").utf8).write(to: old)
        try Data(validWishURL(authKey: "new-secret").utf8).write(to: newest)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 100)],
            ofItemAtPath: old.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 200)],
            ofItemAtPath: newest.path
        )

        let auth = try WishAuthKeyLocator().locate(in: root, modifiedAfter: .distantPast)

        XCTAssertEqual(auth.authKey, "new-secret")
    }
}

private func validWishURL(authKey: String) -> String {
    "https://webstatic.mihoyo.com/gacha/index.html" +
        "?authkey=\(authKey)&region=cn_gf01&lang=zh-cn&game_biz=hk4e_cn"
}
