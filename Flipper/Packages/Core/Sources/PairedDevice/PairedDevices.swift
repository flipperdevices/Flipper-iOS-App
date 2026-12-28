import Peripheral

import struct Foundation.UUID

// List of the flippers known to the app and where their archives are stored

struct PairedDevices: Codable, Equatable {
    private(set) var records: [Record] = []
    private(set) var selectedID: UUID?

    // NOTE: outlives the selection to keep the archive available
    // before the first pairing and after forgetting the last flipper
    private(set) var archiveDirectory: String = .defaultArchive

    struct Record: Codable, Equatable {
        var id: UUID
        var name: String
        var color: String
        var archiveDirectory: String
        // NOTE: we don't delete the keys of forgotten flippers,
        // so keep the record to find them if it's paired again
        var isForgotten: Bool = false
    }

    var flippers: [Flipper] {
        records.filter { !$0.isForgotten }.map(Flipper.init)
    }

    var selected: Flipper? {
        flippers.first { $0.id == selectedID }
    }

    func flipper(id: UUID) -> Flipper? {
        flippers.first { $0.id == id }
    }

    mutating func pair(_ flipper: Flipper) {
        if let index = index(for: flipper) {
            records[index].id = flipper.id
            records[index].isForgotten = false
        } else {
            records.append(.init(
                id: flipper.id,
                name: flipper.name,
                color: flipper.color.rawValue,
                archiveDirectory: newArchiveDirectory(for: flipper.id)))
        }
        update(flipper)
        select(flipper.id)
    }

    mutating func select(_ id: UUID) {
        guard let record = records.first(
            where: { $0.id == id && !$0.isForgotten }
        ) else {
            return
        }
        selectedID = record.id
        archiveDirectory = record.archiveDirectory
    }

    mutating func forget(_ id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else {
            return
        }
        records[index].isForgotten = true
        guard selectedID == id else { return }
        selectedID = nil
        if let next = flippers.first {
            select(next.id)
        }
    }

    mutating func update(_ flipper: Flipper) {
        guard let index = records.firstIndex(
            where: { $0.id == flipper.id }
        ) else {
            return
        }
        records[index].name = flipper.name
        if flipper.color != .unknown {
            records[index].color = flipper.color.rawValue
        }
    }

    private func index(for flipper: Flipper) -> Int? {
        // NOTE: the system assigns new identifiers on another phone,
        // so a forgotten flipper can only be recognized by its name
        records.firstIndex { $0.id == flipper.id } ??
        records.firstIndex { $0.isForgotten && $0.name == flipper.name }
    }

    // NOTE: the first flipper takes over the default archive
    // along with the keys added before pairing
    private func newArchiveDirectory(for id: UUID) -> String {
        records.contains { $0.archiveDirectory == .defaultArchive }
            ? "devices/\(id.uuidString)"
            : .defaultArchive
    }
}

extension String {
    // storage root, used by the versions with a single flipper
    static var defaultArchive: String { "" }
}

private extension Flipper {
    init(_ record: PairedDevices.Record) {
        self.init(
            id: record.id,
            name: record.name,
            color: .init(rawValue: record.color) ?? .unknown)
    }
}
