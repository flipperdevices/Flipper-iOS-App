import Peripheral

import Combine

import struct Foundation.UUID

public protocol SessionProvider {
    var session: Session { get }
}

public protocol PairedDevice: SessionProvider {
    // selected flipper or the one being paired
    var flipper: AnyPublisher<Flipper?, Never> { get }
    var flippers: AnyPublisher<[Flipper], Never> { get }
    var selectedID: UUID? { get }

    var currentArchiveDirectory: String { get }
    var archiveDirectory: AnyPublisher<String, Never> { get }
    func session(forArchiveAt directory: String) -> Session

    func connect()
    func disconnect()
    func restartSession()

    func startPairing()
    func pair(with id: UUID)
    func cancelPairing()

    func select(_ id: UUID)
    func forget(_ id: UUID)
}

// Gives access to the flipper only while its archive is the current one,
// so unfinished sync is unable to write the keys to another flipper

struct ArchiveSessionProvider: SessionProvider {
    let pairedDevice: PairedDevice
    let directory: String

    var session: Session {
        pairedDevice.session(forArchiveAt: directory)
    }
}
