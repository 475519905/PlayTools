import Foundation

public struct WishHUDSettings: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var isVisible: Bool

    public init(schemaVersion: Int = 1, isVisible: Bool = true) {
        self.schemaVersion = schemaVersion
        self.isVisible = isVisible
    }
}

public actor WishHUDSettingsStore {
    private let fileManager: FileManager
    private let rootURL: URL
    private let settingsURL: URL

    public init(rootURL: URL, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.rootURL = rootURL
        self.settingsURL = rootURL.appendingPathComponent("settings-v1.json")
    }

    public func load() throws -> WishHUDSettings {
        guard fileManager.fileExists(atPath: settingsURL.path) else {
            return WishHUDSettings()
        }
        let settings = try JSONDecoder().decode(
            WishHUDSettings.self,
            from: Data(contentsOf: settingsURL)
        )
        guard settings.schemaVersion == 1 else {
            throw WishStoreError.unsupportedSchema(settings.schemaVersion)
        }
        return settings
    }

    public func save(_ settings: WishHUDSettings) throws {
        guard settings.schemaVersion == 1 else {
            throw WishStoreError.unsupportedSchema(settings.schemaVersion)
        }
        try fileManager.createDirectory(
            at: rootURL,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let temporaryURL = rootURL.appendingPathComponent("settings-v1.json.tmp")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(settings).write(to: temporaryURL)
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temporaryURL.path)

        if fileManager.fileExists(atPath: settingsURL.path) {
            _ = try fileManager.replaceItemAt(settingsURL, withItemAt: temporaryURL)
        } else {
            try fileManager.moveItem(at: temporaryURL, to: settingsURL)
        }
    }
}

