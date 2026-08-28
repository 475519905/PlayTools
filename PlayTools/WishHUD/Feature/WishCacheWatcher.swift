import Darwin
import Foundation

enum WishWatcherError: Error {
    case noWatchableDirectory
    case openFailed
}

final class WishCacheWatcher {
    private let queue = DispatchQueue(label: "io.playcover.wishhud.cache-watcher")
    private var source: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private var desiredRootURL: URL?
    private var onChange: (@Sendable () -> Void)?

    func start(rootURL: URL, onChange: @escaping @Sendable () -> Void) throws {
        stop()
        desiredRootURL = rootURL
        self.onChange = onChange
        try armSource()
    }

    func stop() {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        source?.cancel()
        source = nil
    }

    deinit {
        stop()
    }

    private func armSource() throws {
        guard let desiredRootURL,
              let watchURL = watchableURL(for: desiredRootURL) else {
            throw WishWatcherError.noWatchableDirectory
        }
        let descriptor = open(watchURL.path, O_EVTONLY)
        guard descriptor >= 0 else {
            throw WishWatcherError.openFailed
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self else { return }
            debounceWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.onChange?()
                if self.source?.data.contains(.rename) == true ||
                    self.source?.data.contains(.delete) == true {
                    self.source?.cancel()
                    self.source = nil
                    try? self.armSource()
                }
            }
            debounceWorkItem = item
            queue.asyncAfter(deadline: .now() + 1.5, execute: item)
        }
        source.setCancelHandler {
            close(descriptor)
        }
        source.resume()
        self.source = source
    }

    private func watchableURL(for rootURL: URL) -> URL? {
        let fileManager = FileManager.default
        if let enumerator = fileManager.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            let recordsDirectories = enumerator.compactMap { item -> URL? in
                guard let url = item as? URL,
                      url.lastPathComponent == "Records",
                      (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                    return nil
                }
                return url
            }
            if let records = recordsDirectories.sorted(by: { $0.path > $1.path }).first {
                return records
            }
        }

        var candidate = rootURL
        while candidate.path != "/" {
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: candidate.path, isDirectory: &isDirectory),
               isDirectory.boolValue {
                return candidate
            }
            candidate.deleteLastPathComponent()
        }
        return nil
    }
}
