import Peripheral

class PlainDeviceStorage: DeviceStorage {
    let storage: FileStorage = .init()

    var path: Path { "devices.json" }
    // used by the versions with a single flipper
    var legacyPath: Path { "device.txt" }

    private var lastWrite: Task<Void, Never>?

    var devices: PairedDevices {
        get {
            SyncTask { [self] in
                await read()
            }.get()
        }
        set {
            // NOTE: preserve the order, the last value should win
            lastWrite = Task { [storage, path, lastWrite] in
                await lastWrite?.value
                do {
                    try await storage.write(newValue, at: path)
                } catch {
                    logger.critical("saving devices: \(error)")
                }
            }
        }
    }

    private func read() async -> PairedDevices {
        if let devices: PairedDevices = try? await storage.read(path) {
            return devices
        }
        return await migrate()
    }

    private func migrate() async -> PairedDevices {
        var devices = PairedDevices()

        if let flipper: Flipper = try? await storage.read(legacyPath) {
            devices.pair(flipper)
        } else {
            // NOTE: we don't know which flipper the keys were synced with,
            // so forget it to prevent the next one from deleting them
            try? await storage.delete(SyncedManifest.path(in: .defaultArchive))
            try? await storage.delete(SyncedFavorites.path(in: .defaultArchive))
        }

        do {
            try await storage.write(devices, at: path)
            try await storage.delete(legacyPath)
        } catch {
            logger.critical("migrating device: \(error)")
        }
        return devices
    }
}
