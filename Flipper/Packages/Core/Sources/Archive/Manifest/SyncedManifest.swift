import Peripheral
import Foundation

class SyncedManifest: ManifestStorage {
    private let storage: FileStorage = .init()
    private let manifestPath: Path

    init(directory: String = .defaultArchive) {
        self.manifestPath = Self.path(in: directory)
    }

    static func path(in directory: String) -> Path {
        .init(string: directory).appending("synced_manifest.txt")
    }

    func get() async throws -> Manifest {
        await storage.isExists(manifestPath)
            ? try storage.read(manifestPath)
            : .init()
    }

    func upsert(_ manifest: Manifest) async throws {
        try await storage.write(manifest, at: manifestPath)
        Self.share(manifest)
    }

    // NOTE: used by App Intents
    static func share(_ manifest: Manifest) {
        UserDefaults
            .group
            .set(manifest.items.keys.map(\.string), forKey: "synced_manifest")
    }

    func delete() async throws {
        try await storage.delete(manifestPath)
    }
}
