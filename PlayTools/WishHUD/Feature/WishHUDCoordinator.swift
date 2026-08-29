import Foundation
import UIKit

@MainActor
final class WishHUDCoordinator {
    static let shared = WishHUDCoordinator()

    private let supportedBundleID = "com.miHoYo.Yuanshen"
    private let overlay = WishHUDView()
    private var hudWindow: WishHUDOverlayWindow?
    private var refreshService: WishRefreshService?
    private var settingsStore: WishHUDSettingsStore?
    private var observers: [NSObjectProtocol] = []
    private var started = false
    private var isVisible = true

    private init() {
        overlay.onRefresh = { [weak self] in
            self?.requestRefresh()
        }
    }

    func start(userHomeDirectoryPath: String) {
        guard !started,
              Bundle.main.bundleIdentifier == supportedBundleID else {
            return
        }
        started = true

        let paths = WishHUDPaths(userHomeDirectoryPath: userHomeDirectoryPath)
        let storeRoot = paths.storeRootURL
        let logger = WishDiagnosticLogger(userHomeDirectoryPath: userHomeDirectoryPath)
        logger.log("coordinator:start")

        let historyStore = WishHistoryStore(rootURL: storeRoot)
        let settingsStore = WishHUDSettingsStore(rootURL: storeRoot)
        self.settingsStore = settingsStore
        let authBroker = WishAuthBroker()
        let service = WishRefreshService(
            authLocator: authBroker,
            api: DiagnosticWishSyncer(client: WishAPIClient(), logger: logger),
            store: historyStore,
            publish: { state in
                logger.log("state:\(state.status.diagnosticName)")
                await MainActor.run {
                    WishHUDCoordinator.shared.render(state)
                }
            }
        )
        refreshService = service
        WishWebViewInterceptor.shared.install { auth in
            logger.log("webview:capture source-fields=\(auth.sourceQueryItems.count)")
            self.ensureHUDWindow()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                self.ensureHUDWindow()
            }
            Task {
                await authBroker.update(auth)
                await service.refresh()
            }
        }

        installObservers()
        ensureHUDWindow()
        Task { [weak self] in
            guard let self else { return }
            let settings = try? await settingsStore.load()
            self.isVisible = settings?.isVisible ?? true
            self.overlay.isHidden = !self.isVisible
            await service.loadPersisted()
        }
    }

    func requestRefresh() {
        guard let refreshService else { return }
        Task {
            await refreshService.refresh()
        }
    }

    func toggleVisibility() {
        isVisible.toggle()
        overlay.isHidden = !isVisible
        hudWindow?.isHidden = !isVisible
        guard let settingsStore else { return }
        let settings = WishHUDSettings(isVisible: isVisible)
        Task {
            try? await settingsStore.save(settings)
        }
    }

    private func render(_ state: WishHUDState) {
        overlay.render(state)
    }

    private func installObservers() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: UIWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let window = notification.object as? UIWindow else { return }
            Task { @MainActor in
                guard window !== self?.hudWindow else { return }
                self?.ensureHUDWindow(preferredScene: window.windowScene)
            }
        })
        observers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.ensureHUDWindow()
            }
        })
    }

    private func ensureHUDWindow(preferredScene: UIWindowScene? = nil) {
        let scene = preferredScene ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
        guard let scene else {
            return
        }
        if let hudWindow, hudWindow.windowScene === scene {
            hudWindow.windowLevel = .alert + 100
            hudWindow.isHidden = !isVisible
            return
        }

        let window = WishHUDOverlayWindow(windowScene: scene)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.windowLevel = .alert + 100
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        window.rootViewController = controller

        overlay.removeFromSuperview()
        overlay.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: controller.view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor)
        ])
        overlay.isHidden = !isVisible
        window.isHidden = !isVisible
        hudWindow = window
    }

}

private final class WishHUDOverlayWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if hit === rootViewController?.view {
            return nil
        }
        return hit
    }
}
