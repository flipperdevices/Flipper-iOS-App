import Peripheral

import Combine

import struct Foundation.UUID

class PairedFlipper: PairedDevice, ObservableObject {
    private var storage: DeviceStorage
    private var central: BluetoothCentral
    private var cancellables: [AnyCancellable] = .init()

    private(set) var session: Session = ClosedSession()

    // MARK: Paired devices

    private var devices: PairedDevices {
        didSet {
            guard devices != oldValue else { return }
            storage.devices = devices
            _archiveDirectory.value = devices.archiveDirectory
            _flippers.value = devices.flippers
        }
    }

    var selectedID: UUID? { devices.selectedID }

    var flippers: AnyPublisher<[Flipper], Never> {
        _flippers.eraseToAnyPublisher()
    }
    private let _flippers: CurrentValueSubject<[Flipper], Never> = {
        .init([])
    }()

    var currentArchiveDirectory: String { devices.archiveDirectory }

    var archiveDirectory: AnyPublisher<String, Never> {
        _archiveDirectory.eraseToAnyPublisher()
    }
    private let _archiveDirectory: CurrentValueSubject<String, Never> = {
        .init(.defaultArchive)
    }()

    // MARK: Current device

    var flipper: AnyPublisher<Flipper?, Never> {
        _flipper.eraseToAnyPublisher()
    }
    private let _flipper: CurrentValueSubject<Flipper?, Never> = {
        .init(nil)
    }()

    private var pairing: Pairing = .none

    private enum Pairing: Equatable {
        case none
        case started
        case candidate(UUID)
    }

    // the only device we are interested in
    private var targetID: UUID? {
        switch pairing {
        case .none: return devices.selectedID
        case .started: return nil
        case .candidate(let id): return id
        }
    }

    private var infoBag: AnyCancellable?
    private var bluetoothPeripheral: BluetoothPeripheral?

    init(central: BluetoothCentral, storage: DeviceStorage) {
        self.central = central
        self.storage = storage
        self.devices = storage.devices
        _archiveDirectory.value = devices.archiveDirectory
        _flippers.value = devices.flippers
        _flipper.value = devices.selected
        subscribeToPublishers()
    }

    func subscribeToPublishers() {
        central.connected
            .sink { [weak self] peripherals in
                guard let self else { return }
                let targetID = self.targetID
                self.setPeripheral(peripherals.first { $0.id == targetID })
            }
            .store(in: &cancellables)
    }

    private func setPeripheral(_ peripheral: BluetoothPeripheral?) {
        if peripheral !== bluetoothPeripheral {
            infoBag = nil
            closeSession()
            bluetoothPeripheral = peripheral
            if let peripheral {
                session = FlipperSession(peripheral: peripheral)
            }
        }
        if peripheral != nil {
            peripheralDidUpdate()
            subscribeToUpdates()
        }
    }

    private func closeSession() {
        let session = session
        Task { await session.close() }
        self.session = ClosedSession()
    }

    private func peripheralDidUpdate() {
        guard let peripheral = bluetoothPeripheral else { return }
        let flipper = _init(peripheral)

        if
            pairing == .candidate(flipper.id),
            flipper.state == .connected
        {
            devices.pair(flipper)
            pairing = .none
        } else if pairing == .none {
            devices.update(flipper)
        }

        _flipper.value = flipper
    }

    private func subscribeToUpdates() {
        infoBag = bluetoothPeripheral?.info
            .sink { [weak self] in
                self?.peripheralDidUpdate()
            }
    }

    // MARK: Connection

    func connect() {
        if let targetID {
            central.connect(to: targetID)
        }
    }

    func disconnect() {
        if let peripheral = bluetoothPeripheral {
            central.disconnect(from: peripheral.id)
        }
    }

    func restartSession() {
        bluetoothPeripheral?.restartSession()
    }

    func session(forArchiveAt directory: String) -> Session {
        guard pairing == .none, devices.archiveDirectory == directory else {
            return ClosedSession()
        }
        return session
    }

    // MARK: Pairing

    func startPairing() {
        dropPeripheral()
        pairing = .started
        _flipper.value = devices.selected
    }

    func pair(with id: UUID) {
        if bluetoothPeripheral?.id != id {
            dropPeripheral()
        }
        pairing = .candidate(id)
    }

    func cancelPairing() {
        guard pairing != .none else { return }
        dropPeripheral()
        pairing = .none
        _flipper.value = devices.selected
    }

    // MARK: Management

    func select(_ id: UUID) {
        guard
            id != devices.selectedID || pairing != .none,
            devices.flipper(id: id) != nil
        else {
            return
        }
        dropPeripheral()
        pairing = .none
        devices.select(id)
        _flipper.value = devices.selected
    }

    func forget(_ id: UUID) {
        guard id == devices.selectedID else {
            devices.forget(id)
            return
        }
        dropPeripheral()
        devices.forget(id)
        _flipper.value = devices.selected
    }

    private func dropPeripheral() {
        guard let peripheral = bluetoothPeripheral else { return }
        setPeripheral(nil)
        central.disconnect(from: peripheral.id)
    }
}

fileprivate extension PairedFlipper {
    // TODO: Move to factory, store all discovered services
    func _init(_ bluetoothPeripheral: BluetoothPeripheral) -> Flipper {
        // we don't have color on connect
        // so we have to copy initial value
        var flipper = Flipper(bluetoothPeripheral)
        if
            flipper.color == .unknown,
            let paired = devices.flipper(id: flipper.id)
        {
            flipper.color = paired.color
        }
        return flipper
    }
}
