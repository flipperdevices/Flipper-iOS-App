import Combine
import Foundation

import Peripheral

@MainActor
public class ArchiveModel: ObservableObject {
    let synchronization: Synchronization

    private let library: ArchiveLibrary
    private var archive: Archive { library.current }
    private var cancellables: [AnyCancellable] = .init()

    @Published public private(set) var items: [ArchiveItem] = []
    @Published public private(set) var deleted: [ArchiveItem] = []

    // sent when another flipper's archive is opened
    public let switched = PassthroughSubject<Void, Never>()

    public let added = PassthroughSubject<(ArchiveItem, Bool), Never>()

    init(library: ArchiveLibrary, synchronization: Synchronization) {
        self.library = library
        self.synchronization = synchronization
        subscribeToPublishers()
    }

    func subscribeToPublishers() {
        library.publisher
            .map { $0.items }
            .switchToLatest()
            .receive(on: DispatchQueue.main)
            .assign(to: \.items, on: self)
            .store(in: &cancellables)

        library.publisher
            .map { $0.deletedItems }
            .switchToLatest()
            .receive(on: DispatchQueue.main)
            .assign(to: \.deleted, on: self)
            .store(in: &cancellables)

        library.publisher
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.switched.send() }
            .store(in: &cancellables)
    }

    public func save(
        _ item: ArchiveItem,
        as newItem: ArchiveItem
    ) async throws {
        do {
            if item.name != newItem.name {
                try await archive.rename(item.id, to: newItem.name)
            }
            try await archive.upsert(newItem)
            recordEdit()
            synchronization.start()
        } catch {
            logger.error("saving changes: \(error)")
            throw error
        }
    }

    public func delete(_ item: ArchiveItem) async throws {
        do {
            try await archive.delete(item.id)
            synchronization.start()
        } catch {
            logger.error("deleting item: \(error)")
            throw error
        }
    }

    public func restore(_ item: ArchiveItem) async throws {
        do {
            try await archive.restore(item)
            synchronization.start()
        } catch {
            logger.error("restore item: \(error)")
            throw error
        }
    }

    public func wipe(_ item: ArchiveItem) async throws {
        do {
            try await archive.wipe(item)
        } catch {
            logger.error("wipe item: \(error)")
            throw error
        }
    }

    public func onIsFavoriteToggle(_ item: ArchiveItem) async throws {
        do {
            try await archive.onIsFavoriteToggle(item.path)
        } catch {
            logger.error("toggling favorite: \(error)")
            throw error
        }
    }

    public func isExist(_ item: ArchiveItem) -> Bool {
        archive.isExist(item)
    }

    public func add(_ item: ArchiveItem, open: Bool = false) async throws {
        do {
            try await archive.addKey(item)
            logger.info("added: \(item.filename)")
            added.send((item, open))
            synchronization.start()
        } catch {
            logger.error("add: \(error)")
            throw error
        }
    }

    public func loadItem(url: URL) async throws -> ArchiveItem {
        let item = try await Sharing.importKey(from: url)
        return try await archive.copyIfExists(item)
    }

    public func restoreAll() {
        Task {
            do {
                try await archive.restoreAll()
                synchronization.start()
            } catch {
                logger.error("restore all: \(error)")
            }
        }
    }

    public func deleteAll() {
        Task {
            do {
                try await archive.wipeAll()
            } catch {
                logger.error("delete all: \(error)")
            }
        }
    }

    public func backupKeys() async -> URL? {
        await archive.backupKeys()
    }

    // MARK: Analytics

    func recordEdit() {
        analytics.appOpen(target: .keyEdit)
    }
}
