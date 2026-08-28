import Foundation

public enum WishStoreError: Error, Equatable {
    case mixedOrMissingUID
    case unsupportedSchema(Int)
}

public actor WishHistoryStore {
    private let fileManager: FileManager
    private let rootURL: URL
    private let primaryURL: URL
    private let backupURL: URL
    private var archive = WishArchive()
    private var loaded = false
    private var hasRecoveryWarning = false

    public init(rootURL: URL, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.rootURL = rootURL
        self.primaryURL = rootURL.appendingPathComponent("history-v1.json")
        self.backupURL = rootURL.appendingPathComponent("history-v1.backup.json")
    }

    @discardableResult
    public func load() throws -> WishArchive {
        if loaded {
            return archive
        }

        try prepareDirectory()
        let primaryExists = fileManager.fileExists(atPath: primaryURL.path)
        let backupExists = fileManager.fileExists(atPath: backupURL.path)

        if primaryExists {
            do {
                archive = try decode(primaryURL)
                loaded = true
                return archive
            } catch let error as WishStoreError {
                if case .unsupportedSchema = error { throw error }
            } catch {}
        }

        if backupExists {
            do {
                archive = try decode(backupURL)
                loaded = true
                return archive
            } catch let error as WishStoreError {
                if case .unsupportedSchema = error { throw error }
            } catch {}
        }

        if primaryExists || backupExists {
            quarantine(primaryURL)
            quarantine(backupURL)
            hasRecoveryWarning = true
        }

        archive = WishArchive()
        loaded = true
        return archive
    }

    public func merge(records: [WishRecord], region: String) throws {
        _ = try load()
        guard let uid = records.first?.uid,
              !uid.isEmpty,
              records.allSatisfy({ $0.uid == uid }) else {
            throw WishStoreError.mixedOrMissingUID
        }

        let existing = archive.accounts[uid]?.records ?? []
        archive.accounts[uid] = WishAccountArchive(
            uid: uid,
            region: region,
            records: WishHistoryMerger.merge(existing: existing, incoming: records)
        )
        archive.activeUID = uid
        try persist()
    }

    public func snapshot() throws -> WishArchive {
        try load()
    }

    public func consumeRecoveryWarning() -> Bool {
        defer { hasRecoveryWarning = false }
        return hasRecoveryWarning
    }

    private func prepareDirectory() throws {
        try fileManager.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
    }

    private func decode(_ url: URL) throws -> WishArchive {
        let decoded = try JSONDecoder().decode(WishArchive.self, from: Data(contentsOf: url))
        guard decoded.schemaVersion == WishArchive.currentSchemaVersion else {
            throw WishStoreError.unsupportedSchema(decoded.schemaVersion)
        }
        return decoded
    }

    private func persist() throws {
        try prepareDirectory()
        if fileManager.fileExists(atPath: primaryURL.path),
           (try? decode(primaryURL)) != nil {
            if fileManager.fileExists(atPath: backupURL.path) {
                try fileManager.removeItem(at: backupURL)
            }
            try fileManager.copyItem(at: primaryURL, to: backupURL)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backupURL.path)
        }

        let temporaryURL = rootURL.appendingPathComponent("history-v1.json.tmp")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(archive).write(to: temporaryURL)
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporaryURL.path)

        if fileManager.fileExists(atPath: primaryURL.path) {
            _ = try fileManager.replaceItemAt(primaryURL, withItemAt: temporaryURL)
        } else {
            try fileManager.moveItem(at: temporaryURL, to: primaryURL)
        }
    }

    private func quarantine(_ url: URL) {
        guard fileManager.fileExists(atPath: url.path) else { return }
        let timestamp = Int(Date().timeIntervalSince1970)
        let target = URL(fileURLWithPath: url.path + ".corrupt-\(timestamp)")
        try? fileManager.moveItem(at: url, to: target)
    }
}

