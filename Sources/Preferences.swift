import Foundation

/// Preserve unrecognized settings and refuse to overwrite concurrent changes.
struct PreferenceStore {
    let url: URL
    private var lastRead: Data?
    private var loaded = false
    private var needsBackup = false

    init(url: URL) { self.url = url }

    private func read() throws -> Data? {
        do { return try Data(contentsOf: url) } catch let error as CocoaError
            where error.code == .fileReadNoSuchFile
        { return nil }
    }

    mutating func load() throws -> Prefs {
        loaded = false
        lastRead = try read()
        loaded = true
        needsBackup = false
        guard let data = lastRead else { return Prefs() }
        guard let preferences = try? JSONDecoder().decode(Prefs.self, from: data), preferences.valid else {
            needsBackup = true
            throw Problem.unrecognized
        }
        return preferences
    }

    enum Problem: LocalizedError {
        case unrecognized, unavailable, changed, invalid

        var errorDescription: String? {
            switch self {
            case .unrecognized:
                return
                    "Your layouts couldn’t be read. Glidepad is paused. Your original settings will be backed up beside Layouts.json if you save changes."
            case .unavailable:
                return
                    "Glidepad couldn’t read your settings. Check file permissions and reopen the app before saving."
            case .changed:
                return
                    "Another process changed your layouts. Reopen Glidepad before saving to avoid overwriting them."
            case .invalid:
                return "Check the layout before saving. Your previous settings are still on disk."
            }
        }
    }

    mutating func write(_ preferences: Prefs) throws {
        guard loaded else { throw Problem.unavailable }
        guard preferences.valid else { throw Problem.invalid }
        guard try read() == lastRead else { throw Problem.changed }
        let data = try JSONEncoder().encode(preferences)
        let directory = url.deletingLastPathComponent()
        let fm = FileManager.default
        try fm.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        if needsBackup, let original = lastRead {
            let backup = directory.appendingPathComponent("Layouts-recovery-\(UUID().uuidString).json")
            try original.write(to: backup, options: .withoutOverwriting)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
            needsBackup = false
        }
        try data.write(to: url, options: .atomic)
        lastRead = data
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
