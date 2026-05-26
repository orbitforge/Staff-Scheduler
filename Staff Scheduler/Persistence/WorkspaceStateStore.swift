import Foundation

protocol WorkspaceStateStore {
    func load() throws -> WorkspaceState?
    func save(_ state: WorkspaceState) throws
    func clear() throws
}

enum WorkspaceStateStoreLoadError: LocalizedError, Equatable, Sendable {
    case malformedPayload(String)
    case unsupportedSchemaVersion(Int)

    var errorDescription: String? {
        switch self {
        case .malformedPayload(let detail):
            return "Workspace state file is malformed: \(detail)"
        case .unsupportedSchemaVersion(let version):
            return "Workspace state file uses unsupported schema version \(version)."
        }
    }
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
        do {
            return try decoder.decode(WorkspaceState.self, from: data)
        } catch WorkspaceSchemaError.unsupportedVersion(let version) {
            throw WorkspaceStateStoreLoadError.unsupportedSchemaVersion(version)
        } catch let error as DecodingError {
            throw WorkspaceStateStoreLoadError.malformedPayload(String(describing: error))
        }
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
