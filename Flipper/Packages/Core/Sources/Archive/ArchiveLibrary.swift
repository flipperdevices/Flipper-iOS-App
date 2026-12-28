import Combine

// Every flipper has its own archive

class ArchiveLibrary {
    private let makeArchive: (String) -> Archive
    // NOTE: never create two instances for the same directory
    private var archives: [String: Archive] = [:]
    private var cancellables: [AnyCancellable] = .init()

    private let subject: CurrentValueSubject<Archive, Never>

    var current: Archive { subject.value }

    var publisher: AnyPublisher<Archive, Never> {
        subject.eraseToAnyPublisher()
    }

    init(
        pairedDevice: PairedDevice,
        makeArchive: @escaping (String) -> Archive
    ) {
        let directory = pairedDevice.currentArchiveDirectory
        let archive = makeArchive(directory)
        self.makeArchive = makeArchive
        self.archives[directory] = archive
        self.subject = .init(archive)

        pairedDevice.archiveDirectory
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] directory in
                self?.open(directory)
            }
            .store(in: &cancellables)
    }

    private func open(_ directory: String) {
        let archive = archives[directory] ?? makeArchive(directory)
        archives[directory] = archive
        subject.value = archive
        archive.shareSyncedKeys()
    }
}
