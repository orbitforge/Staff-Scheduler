#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct FileWorkspaceStateStoreTests {
    @Test
    func loadReturnsNilWhenFileDoesNotExist() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let store = FileWorkspaceStateStore(fileURL: directoryURL.appendingPathComponent("workspace-state.json"))

        #expect(try store.load() == nil)
    }

    @Test
    func saveAndLoadRoundTripWorkspaceState() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        let state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-01"),
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-08"),
                savedAt: SchedulingTestFixtures.date("2026-04-10")
            )
        )

        try store.save(state)
        let loaded = try store.load()

        #expect(loaded == state)
    }

    @Test
    func clearRemovesPersistedWorkspaceState() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        try store.save(WorkspaceState(generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01"))))
        try store.clear()

        #expect(try store.load() == nil)
    }

    private func makeTemporaryDirectory() -> URL {
        let baseURL = FileManager.default.temporaryDirectory
        let directoryURL = baseURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL
    }

    private func makeSchedule(startISO: String) -> ScheduleBlock {
        ScheduleBlock(
            startDate: SchedulingTestFixtures.date(startISO),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date(startISO),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
    }
}
#endif
