import Peripheral

class MobileFavorites: FavoritesStorage {
    let storage: FileStorage = .init()
    let path: Path

    init(directory: String = .defaultArchive) {
        self.path = Self.path(in: directory)
    }

    static func path(in directory: String) -> Path {
        .init(string: directory).appending("mobile_favorites.txt")
    }

    func read() async throws -> Favorites {
        await storage.isExists(path)
            ? try storage.read(path)
            : .init()
    }

    func write(_ favorites: Favorites) async throws {
        try await storage.write(favorites, at: path)
    }
}
