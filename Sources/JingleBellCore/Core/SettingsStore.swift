import Foundation

public protocol JingleBellSettingsPersisting: Sendable {
    func load() -> JingleBellSettings
    func save(_ settings: JingleBellSettings) throws
    func reset() throws -> JingleBellSettings
}

public final class SettingsStore: JingleBellSettingsPersisting, @unchecked Sendable {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = appSupport
                .appendingPathComponent("JingleBell", isDirectory: true)
                .appendingPathComponent("jinglebell-settings.json")
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc
        self.decoder = JSONDecoder()
    }

    public func load() -> JingleBellSettings {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return JingleBellSettings()
        }
        do {
            let raw = try Data(contentsOf: fileURL)
            var decoded = try decoder.decode(JingleBellSettings.self, from: raw)
            decoded.sanitize()
            return decoded
        } catch {
            return JingleBellSettings()
        }
    }

    public func save(_ settings: JingleBellSettings) throws {
        var clean = settings
        clean.sanitize()
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let data = try encoder.encode(clean)
        try data.write(to: fileURL, options: [.atomic])
    }

    public func reset() throws -> JingleBellSettings {
        let fresh = JingleBellSettings()
        try save(fresh)
        return fresh
    }
}
