import Peripheral

class DeletedArchive: FileSystemArchive {
    init(
        storage: FileSystemArchiveAPI,
        directory: String = .defaultArchive
    ) {
        super.init(
            storage: storage,
            root: .init(string: directory).appending("deleted"))
    }
}
