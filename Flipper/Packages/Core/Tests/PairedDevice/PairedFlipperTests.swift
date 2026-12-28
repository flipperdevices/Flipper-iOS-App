@testable import Core
@testable import Peripheral

import Combine
import XCTest

class PairedFlipperTests: XCTestCase {
    let first = PeripheralStub(name: "First")
    let second = PeripheralStub(name: "Second")

    var central: CentralStub!
    var storage: StorageStub!
    var paired: PairedFlipper!

    var flipper: Flipper?
    var cancellables: [AnyCancellable] = []

    override func setUp() {
        central = .init(peripherals: [first, second])
        storage = .init()
        paired = .init(central: central, storage: storage)
        paired.flipper
            .sink { [weak self] in self?.flipper = $0 }
            .store(in: &cancellables)
    }

    func pair(_ peripheral: PeripheralStub) {
        paired.startPairing()
        paired.pair(with: peripheral.id)
        central.connect(to: peripheral.id)
        peripheral.update(.connected)
    }

    func testPair() {
        pair(first)
        XCTAssertEqual(flipper?.id, first.id)
        XCTAssertEqual(flipper?.state, .connected)
        XCTAssertEqual(storage.devices.selectedID, first.id)
        XCTAssertTrue(paired.session is FlipperSession)
    }

    func testAddSecond() {
        pair(first)
        let session = paired.session
        pair(second)
        XCTAssertEqual(storage.devices.flippers.count, 2)
        XCTAssertEqual(flipper?.id, second.id)
        XCTAssertEqual(central.connectedIDs, [second.id])
        XCTAssertFalse(paired.session === session)
    }

    func testFailedPairingIsNotSaved() {
        pair(first)
        paired.startPairing()
        XCTAssertEqual(flipper?.state, .disconnected)

        paired.pair(with: second.id)
        central.connect(to: second.id)
        second.update(.pairingFailed)
        XCTAssertEqual(flipper?.id, second.id)
        XCTAssertEqual(flipper?.state, .pairingFailed)

        paired.cancelPairing()
        XCTAssertEqual(flipper?.id, first.id)
        XCTAssertEqual(storage.devices.flippers.map(\.id), [first.id])
        XCTAssertEqual(central.connectedIDs, [])

        paired.connect()
        XCTAssertEqual(central.connectedIDs, [first.id])
    }

    func testDoesNotConnectWhileSearching() {
        pair(first)
        paired.startPairing()
        paired.connect()
        XCTAssertEqual(central.connectedIDs, [])
    }

    func testSelect() {
        pair(first)
        pair(second)
        paired.select(first.id)
        XCTAssertEqual(flipper?.id, first.id)
        XCTAssertEqual(flipper?.state, .disconnected)
        XCTAssertTrue(paired.session is ClosedSession)

        paired.connect()
        first.update(.connected)
        XCTAssertEqual(flipper?.state, .connected)
        XCTAssertEqual(central.connectedIDs, [first.id])
    }

    func testLateDisconnectOfPreviousFlipper() {
        pair(first)
        pair(second)
        central.delaysDisconnect = true
        paired.select(first.id)
        paired.connect()
        first.update(.connected)
        let session = paired.session

        // both are connected until the system reports it
        XCTAssertEqual(Set(central.connectedIDs), [first.id, second.id])
        central.finishDisconnect()
        XCTAssertEqual(flipper?.id, first.id)
        XCTAssertEqual(flipper?.state, .connected)
        XCTAssertTrue(paired.session === session)
    }

    func testReconnectStartsNewSession() {
        pair(first)
        let session = paired.session
        central.disconnect(from: first.id)
        XCTAssertEqual(flipper?.state, .disconnected)
        XCTAssertTrue(paired.session is ClosedSession)
        paired.connect()
        first.update(.connected)
        XCTAssertFalse(paired.session === session)
        XCTAssertTrue(paired.session is FlipperSession)
    }

    func testForgetSelectsNext() {
        pair(first)
        pair(second)
        paired.forget(second.id)
        XCTAssertEqual(flipper?.id, first.id)
        XCTAssertEqual(central.connectedIDs, [])
        paired.forget(first.id)
        XCTAssertNil(flipper)
    }

    func testForgetNotSelected() {
        pair(first)
        pair(second)
        paired.forget(first.id)
        XCTAssertEqual(flipper?.id, second.id)
        XCTAssertEqual(central.connectedIDs, [second.id])
    }

    // unfinished sync must not write to another flipper
    func testSessionIsLimitedToArchive() {
        pair(first)
        let archive = paired.currentArchiveDirectory
        let provider = ArchiveSessionProvider(
            pairedDevice: paired,
            directory: archive)
        XCTAssertTrue(provider.session is FlipperSession)

        paired.startPairing()
        paired.pair(with: second.id)
        central.connect(to: second.id)
        XCTAssertTrue(provider.session is ClosedSession)

        second.update(.connected)
        XCTAssertNotEqual(paired.currentArchiveDirectory, archive)
        XCTAssertTrue(paired.session is FlipperSession)
        XCTAssertTrue(provider.session is ClosedSession)

        paired.select(first.id)
        paired.connect()
        first.update(.connected)
        XCTAssertTrue(provider.session is FlipperSession)
    }
}

// MARK: Stubs

class StorageStub: DeviceStorage {
    var devices: PairedDevices = .init()
}

class CentralStub: BluetoothCentral {
    let peripherals: [PeripheralStub]
    var delaysDisconnect = false
    private var disconnecting: [UUID] = []

    private let _connected = CurrentValueSubject<[BluetoothPeripheral], Never>(
        [])

    var connectedIDs: [UUID] { _connected.value.map(\.id) }

    var status: AnyPublisher<BluetoothStatus, Never> {
        Just(.poweredOn).eraseToAnyPublisher()
    }
    var discovered: AnyPublisher<[BluetoothPeripheral], Never> {
        Just([]).eraseToAnyPublisher()
    }
    var connected: AnyPublisher<[BluetoothPeripheral], Never> {
        _connected.eraseToAnyPublisher()
    }

    init(peripherals: [PeripheralStub]) {
        self.peripherals = peripherals
    }

    func startScanForPeripherals() {}
    func stopScanForPeripherals() {}

    func connect(to uuid: UUID) {
        let peripheral = peripherals.first { $0.id == uuid }
        guard let peripheral else { return }
        peripheral.onConnecting()
        _connected.value.append(peripheral)
    }

    func disconnect(from uuid: UUID) {
        disconnecting.append(uuid)
        if !delaysDisconnect {
            finishDisconnect()
        }
    }

    func finishDisconnect() {
        for id in disconnecting {
            peripherals.first { $0.id == id }?.onDisconnect()
            _connected.value.removeAll { $0.id == id }
        }
        disconnecting.removeAll()
    }
}

class PeripheralStub: BluetoothPeripheral {
    let id: UUID = .init()
    let name: String
    let color: FlipperColor = .white
    private(set) var state: FlipperState = .disconnected
    var services: [FlipperService] = []
    var maximumWriteValueLength: Int { 0 }

    private let infoSubject = PassthroughSubject<Void, Never>()

    var info: AnyPublisher<Void, Never> {
        infoSubject.eraseToAnyPublisher()
    }
    var canWrite: AnyPublisher<Void, Never> {
        Empty().eraseToAnyPublisher()
    }
    var received: AnyPublisher<Data, Never> {
        Empty().eraseToAnyPublisher()
    }

    init(name: String) {
        self.name = name
    }

    func update(_ state: FlipperState) {
        self.state = state
        infoSubject.send(())
    }

    func onConnecting() { update(.connecting) }
    func onConnect() {}
    func onDisconnect() { update(.disconnected) }
    func onError(_ error: Swift.Error) {}
    func send(_ data: Data) {}
    func restartSession() {}
}
