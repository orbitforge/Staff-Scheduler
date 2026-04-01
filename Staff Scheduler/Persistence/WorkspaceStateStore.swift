import Foundation

protocol WorkspaceStateStore {
    func load() throws -> WorkspaceState?
    func save(_ state: WorkspaceState) throws
    func clear() throws
}

struct FileWorkspaceStateStore: WorkspaceStateStore {
    let fileURL: URL
    let fileManager: FileManager
    let encoder: JSONEncoder
    let decoder: JSONDecoder

    init(
        fileURL: URL,
        fileManager: FileManager = .default,
        encoder: JSONEncoder = JSONEncoder(),
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.fileURL = fileURL
        self.fileManager = fileManager
        self.encoder = encoder
        self.decoder = decoder
    }

    func load() throws -> WorkspaceState? {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(WorkspaceState.self, from: data)
    }

    func save(_ state: WorkspaceState) throws {
        try ensureParentDirectoryExists()
        let data = try encoder.encode(state)
        try data.write(to: fileURL, options: .atomic)
    }

    func clear() throws {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return
        }

        try fileManager.removeItem(at: fileURL)
    }

    static func defaultStore(fileManager: FileManager = .default) -> FileWorkspaceStateStore {
        FileWorkspaceStateStore(
            fileURL: defaultFileURL(fileManager: fileManager),
            fileManager: fileManager
        )
    }

    private static func defaultFileURL(fileManager: FileManager) -> URL {
        let supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory

        return supportURL
            .appendingPathComponent("StaffScheduler", isDirectory: true)
            .appendingPathComponent("workspace-state.json", isDirectory: false)
    }

    private func ensureParentDirectoryExists() throws {
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }
}
