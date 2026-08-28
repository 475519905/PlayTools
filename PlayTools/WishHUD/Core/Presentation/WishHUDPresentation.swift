public struct WishHUDPresentation: Equatable, Sendable {
    public let characterText: String
    public let weaponText: String
    public let message: String?
    public let symbolName: String?
    public let isLoading: Bool
    public let isRefreshEnabled: Bool

    public init(state: WishHUDState) {
        characterText = "角色 " + Self.format(state.counts?.character, limit: 90)
        weaponText = "武器 " + Self.format(state.counts?.weapon, limit: 80)

        switch state.status {
        case .idle:
            message = nil
            symbolName = "arrow.clockwise"
            isLoading = false
            isRefreshEnabled = true
        case .loading:
            message = nil
            symbolName = nil
            isLoading = true
            isRefreshEnabled = false
        case .success:
            message = nil
            symbolName = "checkmark"
            isLoading = false
            isRefreshEnabled = true
        case .needsWishHistory:
            message = "请打开祈愿历史后刷新"
            symbolName = "exclamationmark.triangle"
            isLoading = false
            isRefreshEnabled = true
        case .offline:
            message = "网络不可用"
            symbolName = "wifi.slash"
            isLoading = false
            isRefreshEnabled = true
        case .failed:
            message = "刷新失败"
            symbolName = "exclamationmark.triangle"
            isLoading = false
            isRefreshEnabled = true
        }
    }

    private static func format(_ result: WishCounterResult?, limit: Int) -> String {
        switch result {
        case let .exact(value):
            return "\(value) / \(limit)"
        case let .lowerBound(value):
            return "≥\(value)"
        case nil:
            return "--"
        }
    }
}
