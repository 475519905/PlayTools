import Foundation
import UIKit

@MainActor
final class WishHUDCoordinator {
    static let shared = WishHUDCoordinator()

    private let supportedBundleID = "com.miHoYo.Yuanshen"
    private let overlay = WishHUDView()
    private let watcher = WishCacheWatcher()
    private var refreshService: WishRefreshService?
    private var settingsStore: WishHUDSettingsStore?
    private var cacheRootURL: URL?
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

        let cacheRoot = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WebKit/NetworkCache", isDirectory: true)
        let storeRoot = URL(fileURLWithPath: userHomeDirectoryPath, isDirectory: true)
            .appendingPathComponent(
                "Library/Containers/io.playcover.PlayCover.WishHUD/WishHUD",
                isDirectory: true
            )
        cacheRootURL = cacheRoot

        let historyStore = WishHistoryStore(rootURL: storeRoot)
        let settingsStore = WishHUDSettingsStore(rootURL: storeRoot)
        self.settingsStore = settingsStore
        let authLocator = ClosureWishAuthLocator {
            try WishAuthKeyLocator().locate(in: cacheRoot, modifiedAfter: .distantPast)
        }
        let service = WishRefreshService(
            authLocator: authLocator,
            api: WishAPIClient(),
            store: historyStore,
            publish: { state in
                await MainActor.run {
                    WishHUDCoordinator.shared.render(state)
                }
            }
        )
        refreshService = service

        installObservers()
        attachToCurrentWindow()
        Task { [weak self] in
            guard let self else { return }
            let settings = try? await settingsStore.load()
            self.isVisible = settings?.isVisible ?? true
            self.overlay.isHidden = !self.isVisible
            await service.loadPersisted()
            self.startWatcher()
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
                self?.attach(to: window)
            }
        })
        observers.append(center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.attachToCurrentWindow()
                self?.startWatcher()
            }
        })
        observers.append(center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.watcher.stop()
        })
    }

    private func attachToCurrentWindow() {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        if let window = windows.first(where: { $0.isKeyWindow }) ?? windows.first {
            attach(to: window)
        }
    }

    private func attach(to window: UIWindow) {
        guard let rootView = window.rootViewController?.view,
              String(describing: type(of: window.rootViewController)) != "EditorViewController",
              overlay.superview !== rootView else {
            return
        }
        overlay.removeFromSuperview()
        overlay.translatesAutoresizingMaskIntoConstraints = false
        rootView.addSubview(overlay)
        rootView.bringSubviewToFront(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: rootView.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: rootView.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: rootView.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: rootView.bottomAnchor)
        ])
        overlay.isHidden = !isVisible
    }

    private func startWatcher() {
        guard let cacheRootURL else { return }
        do {
            try watcher.start(rootURL: cacheRootURL) { [weak self] in
                Task { @MainActor in
                    self?.requestRefresh()
                }
            }
        } catch {
            // Manual refresh remains available; foregrounding retries the watcher.
        }
    }
}
