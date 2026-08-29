import Foundation

public struct WishHUDPaths: Equatable, Sendable {
    public let cacheRootURL: URL
    public let storeRootURL: URL

    public init(userHomeDirectoryPath: String) {
        let home = URL(fileURLWithPath: userHomeDirectoryPath, isDirectory: true)
        cacheRootURL = home.appendingPathComponent(
            "Library/Containers/com.miHoYo.Yuanshen/Data/Library/Caches/WebKit/NetworkCache",
            isDirectory: true
        )
        storeRootURL = home.appendingPathComponent(
            "Library/Containers/io.playcover.PlayCover.WishHUD/WishHUD",
            isDirectory: true
        )
    }
}
