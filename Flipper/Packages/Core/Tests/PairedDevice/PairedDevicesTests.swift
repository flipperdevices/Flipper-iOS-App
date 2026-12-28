@testable import Core
@testable import Peripheral

import XCTest

class PairedDevicesTests: XCTestCase {
    let first = Flipper(id: UUID(), name: "First", color: .black)
    let second = Flipper(id: UUID(), name: "Second", color: .white)

    func testPair() {
        var devices = PairedDevices()
        XCTAssertNil(devices.selected)

        devices.pair(first)
        devices.pair(second)

        XCTAssertEqual(devices.flippers.map(\.id), [first.id, second.id])
        XCTAssertEqual(devices.selected?.id, second.id)
        XCTAssertEqual(devices.selected?.color, .white)
    }

    func testPairTwice() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(first)
        XCTAssertEqual(devices.flippers.count, 1)
    }

    func testFirstFlipperUsesDefaultArchive() {
        var devices = PairedDevices()
        XCTAssertEqual(devices.archiveDirectory, .defaultArchive)
        devices.pair(first)
        XCTAssertEqual(devices.archiveDirectory, .defaultArchive)
    }

    func testArchivesAreSeparate() {
        var devices = PairedDevices()
        devices.pair(first)
        let firstArchive = devices.archiveDirectory
        devices.pair(second)
        let secondArchive = devices.archiveDirectory
        XCTAssertNotEqual(firstArchive, secondArchive)

        devices.select(first.id)
        XCTAssertEqual(devices.archiveDirectory, firstArchive)
        devices.select(second.id)
        XCTAssertEqual(devices.archiveDirectory, secondArchive)
    }

    func testForgetSelected() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(second)

        devices.forget(second.id)
        XCTAssertEqual(devices.flippers.map(\.id), [first.id])
        XCTAssertEqual(devices.selected?.id, first.id)
        XCTAssertEqual(devices.archiveDirectory, .defaultArchive)
    }

    func testForgetNotSelected() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(second)
        let archive = devices.archiveDirectory

        devices.forget(first.id)
        XCTAssertEqual(devices.selected?.id, second.id)
        XCTAssertEqual(devices.archiveDirectory, archive)
    }

    func testForgetLastKeepsArchive() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(second)
        let archive = devices.archiveDirectory

        devices.forget(first.id)
        devices.forget(second.id)
        XCTAssertNil(devices.selected)
        XCTAssertEqual(devices.archiveDirectory, archive)
    }

    func testArchiveOfForgottenIsNotReused() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.forget(first.id)
        devices.pair(second)
        XCTAssertNotEqual(devices.archiveDirectory, .defaultArchive)

        devices.pair(first)
        XCTAssertEqual(devices.archiveDirectory, .defaultArchive)
    }

    func testForgottenIsRecognizedByName() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(second)
        let archive = devices.archiveDirectory
        devices.forget(second.id)

        let samePhysical = Flipper(id: UUID(), name: "Second", color: .white)
        devices.pair(samePhysical)
        XCTAssertEqual(devices.archiveDirectory, archive)
        XCTAssertEqual(devices.selectedID, samePhysical.id)
        XCTAssertEqual(devices.flippers.count, 2)
    }

    func testPairedIsNotReplacedByName() {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(.init(id: UUID(), name: "First", color: .white))
        XCTAssertEqual(devices.flippers.count, 2)
        XCTAssertNotEqual(devices.archiveDirectory, .defaultArchive)
    }

    func testCodable() throws {
        var devices = PairedDevices()
        devices.pair(first)
        devices.pair(second)
        devices.forget(first.id)

        let data = try JSONEncoder().encode(devices)
        let decoded = try JSONDecoder().decode(PairedDevices.self, from: data)
        XCTAssertEqual(decoded, devices)
    }
}
