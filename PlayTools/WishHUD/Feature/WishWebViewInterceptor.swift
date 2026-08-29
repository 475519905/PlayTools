import Foundation
import ObjectiveC.runtime
import WebKit

@MainActor
final class WishWebViewInterceptor {
    static let shared = WishWebViewInterceptor()

    private var installed = false
    private var onCapture: ((WishAuth) -> Void)?

    private init() {}

    func install(onCapture: @escaping (WishAuth) -> Void) {
        self.onCapture = onCapture
        guard !installed,
              let original = class_getInstanceMethod(WKWebView.self, #selector(WKWebView.load(_:))),
              let replacement = class_getInstanceMethod(
                WKWebView.self,
                #selector(WKWebView.wishhud_load(_:))
              ) else {
            return
        }
        method_exchangeImplementations(original, replacement)
        installed = true
    }

    func capture(_ url: URL) {
        guard let data = url.absoluteString.data(using: .utf8),
              let auth = try? WishAuthKeyLocator.extract(from: data) else {
            return
        }
        onCapture?(auth)
    }
}

private extension WKWebView {
    @objc dynamic func wishhud_load(_ request: URLRequest) -> WKNavigation? {
        if let url = request.url {
            Task { @MainActor in
                WishWebViewInterceptor.shared.capture(url)
            }
        }
        return wishhud_load(request)
    }
}
