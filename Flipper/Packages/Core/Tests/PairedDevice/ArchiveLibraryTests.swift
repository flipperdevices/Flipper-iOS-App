@testable import Core
@testable import Peripheral

import Combine
import XCTest

class ArchiveLibraryTests: XCTestCase {
    let first = PeripheralStub(name: "First")
    let second = PeripheralStub(name: "Second")
    let path: Path = "/ext/nfc/key.nfc"

    var central: CentralStub!
    var paired: PairedFlipper!

    // content of the flippers
    var flipperArchives: [String: InMemoryArchive] = [:]

    override func setUp() {
        central = .init(peripherals: [first, second])
        paired = .init(central: central, storage: StorageStub())
    }

    func pair(_ peripheral: PeripheralStub) {
        paired.startPairing()
        paired.pair(with: peripheral.id)
        central.connect(to: peripheral.id)
        peripheral.update(.connected)
    }

    func makeLibrary() -> ArchiveLibrary {
        .init(pairedDevice: paired) { directory in
            let flipperArchive = InMemoryArchive()
            self.flipperArchives[directory] = flipperArchive
            let mobileArchive = CompressableArchive()
            let mobileFavorites = InMemoryFavorites()
            let syncedManifest = InMemoryManifest()

            return .init(
                archiveSync: ArchiveSync(
                    flipperArchive: flipperArchive,
                    mobileArchive: mobileArchive,
                    syncedManifest: syncedManifest),
                favoritesSync: FavoritesSync(
                    mobileFavorites: mobileFavorites,
                    flipperFavorites: InMemoryFavorites(),
                    syncedFavorites: InMemoryFavorites()),
                mobileFavorites: mobileFavorites,
                mobileArchive: mobileArchive,
                mobileNotes: InMemoryArchive(),
                deletedArchive: InMemoryArchive(),
                syncedManifest: syncedManifest)
        }
    }

    func testEmptyFlipperKeepsKeysOfAnother() async throws {
        let library = makeLibrary()

        pair(first)
        let archive = library.current
        try await archive.mobileArchive.upsert("content", at: path)
        _ = try await archive.synchronize { _ in }

        pair(second)
        XCTAssertFalse(library.current === archive)
        _ = try await library.current.synchronize { _ in }

        // nothing is copied to the second flipper
        let secondDirectory = paired.currentArchiveDirectory
        let copied = try await flipperArchives[secondDirectory]?.getManifest()
        XCTAssertEqual(copied?.items, [:])

        // nothing is deleted from the first one
        paired.select(first.id)
        XCTAssertTrue(library.current === archive)
        _ = try await archive.synchronize { _ in }
        let content = try await archive.mobileArchive.read(path)
        XCTAssertEqual(content, "content")
    }

    func testPublishesArchiveOfSelectedFlipper() {
        let library = makeLibrary()
        var archives: [Archive] = []
        let subscription = library.publisher.sink { archives.append($0) }
        defer { subscription.cancel() }

        pair(first)
        XCTAssertEqual(archives.count, 1)
        pair(second)
        paired.select(first.id)

        XCTAssertEqual(archives.count, 3)
        XCTAssertTrue(archives[0] === archives[2])
        XCTAssertFalse(archives[0] === archives[1])
    }
}

private class CompressableArchive: InMemoryArchive, Compressable {
    func compress() async -> URL? { nil }
}

private class InMemoryFavorites: FavoritesStorage {
    var favorites: Favorites = .init()

    func read() async throws -> Favorites { favorites }

    func write(_ favorites: Favorites) async throws {
        self.favorites = favorites
    }
}
