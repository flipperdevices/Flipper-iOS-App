import Peripheral

class NotesArchive: FileSystemArchive {
    init(
        storage: FileSystemArchiveAPI,
        directory: String = .defaultArchive
    ) {
        super.init(
            storage: storage,
            root: .init(string: directory).appending("notes"))
    }
}
