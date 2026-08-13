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
            schema: .current,
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 2, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-01"),
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-08"),
                savedAt: SchedulingTestFixtures.date("2026-04-10")
            ),
            isManualScheduleStale: true
        )

        try store.save(state)
        let loaded = try store.load()

        #expect(loaded == state)
    }

    @Test
    func saveAndLoadRoundTripEditedStaff() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        let original = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ]
        )
        var edited = original
        edited.staff = [
            SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
        ]

        try store.save(original)
        try store.save(edited)

        let loaded = try store.load()

        #expect(loaded?.staff == edited.staff)
        #expect(loaded?.settings == edited.settings)
    }

    @Test
    func saveAndLoadRoundTripEditedSettings() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        var state = WorkspaceState()
        state.settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
            generationWeekCount: 3,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 1),
                SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
            ]
        )

        try store.save(state)

        let loaded = try store.load()

        #expect(loaded?.settings == state.settings)
        #expect(loaded?.staff == state.staff)
    }

    @Test
    func saveAndLoadRoundTripEditedManualAssignment() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        var state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
            ],
            generatedSchedule: SavedSchedule(
                schedule: ScheduleBlock(
                    startDate: SchedulingTestFixtures.date("2026-04-01"),
                    weeks: 1,
                    days: [
                        DaySchedule(
                            date: SchedulingTestFixtures.date("2026-04-01"),
                            assignments: [
                                Assignment.unfilled(role: .rn, position: 0, hours: 12)
                            ]
                        )
                    ]
                ),
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        try state.assignStaff(
            withID: "rn-2",
            toActiveScheduleSlotOn: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        try store.save(state)

        let loaded = try store.load()

        #expect(loaded?.generatedSchedule == state.generatedSchedule)
        #expect(loaded?.manualSchedule == state.manualSchedule)
        #expect(loaded?.activeScheduleSource == .manual)
    }

    @Test
    func saveAndLoadRoundTripLockedManualAssignment() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: ScheduleBlock(
                    startDate: SchedulingTestFixtures.date("2026-04-01"),
                    weeks: 1,
                    days: [
                        DaySchedule(
                            date: SchedulingTestFixtures.date("2026-04-01"),
                            assignments: [
                                Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8)
                            ]
                        )
                    ]
                ),
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        try state.lockActiveScheduleSlot(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .pct,
            position: 0,
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        try store.save(state)

        let loaded = try store.load()

        #expect(loaded?.generatedSchedule == state.generatedSchedule)
        #expect(loaded?.manualSchedule == state.manualSchedule)
        #expect(loaded?.manualSchedule?.schedule.days[0].assignments[0].isLocked == true)
        #expect(loaded?.activeScheduleSource == .manual)
    }

    @Test
    func saveAndLoadRoundTripRegeneratedManualDay() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        try state.replaceActiveScheduleDay(
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-01"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                    Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        try store.save(state)

        let loaded = try store.load()

        #expect(loaded?.generatedSchedule == state.generatedSchedule)
        #expect(loaded?.manualSchedule == state.manualSchedule)
        #expect(loaded?.manualSchedule?.schedule.days[0].assignments == [
            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
            Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
        ])
        #expect(loaded?.activeScheduleSource == .manual)
    }

    @Test
    func saveAndLoadRoundTripRegeneratedManualWeek() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        let generated = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-9", staffName: "RN 9")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
        var state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generated,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        try state.replaceActiveScheduleDays(
            [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                    ]
                )
            ],
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        try store.save(state)

        let loaded = try store.load()

        #expect(loaded?.generatedSchedule == state.generatedSchedule)
        #expect(loaded?.manualSchedule == state.manualSchedule)
        #expect(loaded?.manualSchedule?.schedule.days == [
            generated.days[0],
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-05"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                    Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                ]
            ),
            DaySchedule(
                date: SchedulingTestFixtures.date("2026-04-06"),
                assignments: [
                    Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                ]
            )
        ])
        #expect(loaded?.activeScheduleSource == .manual)
    }

    @Test
    func loadDefaultsMissingSchemaToCurrentVersion() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)
        let legacy = LegacyWorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-legacy", name: "RN Legacy", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-19")),
            manualSchedule: nil
        )

        let data = try JSONEncoder().encode(legacy)
        try data.write(to: fileURL, options: .atomic)

        let loaded = try store.load()

        #expect(loaded?.schema == .current)
        #expect(loaded?.staff == legacy.staff)
        #expect(loaded?.settings == legacy.settings)
    }

    @Test
    func loadDefaultsMissingManualScheduleStaleMarkerToFalse() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)
        let legacy = LegacyWorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-legacy", name: "RN Legacy", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-19"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-19")),
            manualSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-26"))
        )

        let data = try JSONEncoder().encode(legacy)
        try data.write(to: fileURL, options: .atomic)

        let loaded = try #require(try store.load())

        #expect(loaded.manualSchedule == legacy.manualSchedule)
        #expect(loaded.isManualScheduleStale == false)
        #expect(loaded.hasStaleManualScheduleWarning == false)
    }

    @Test
    func loadThrowsMalformedPayloadErrorForInvalidJSON() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)

        try Data("{ not valid json".utf8).write(to: fileURL, options: .atomic)

        do {
            _ = try store.load()
            Issue.record("Expected malformed payload error.")
        } catch WorkspaceStateStoreLoadError.malformedPayload {
            #expect(true)
        }
    }

    @Test
    func loadThrowsMalformedPayloadErrorForInvalidISODate() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)
        let payload = """
        {
          "schema": { "version": 1 },
          "staff": [],
          "settings": {
            "generationStartDate": "not-an-iso-date",
            "generationWeekCount": 1,
            "dailyConstraints": []
          }
        }
        """

        try Data(payload.utf8).write(to: fileURL, options: .atomic)

        do {
            _ = try store.load()
            Issue.record("Expected malformed payload error for invalid ISO date.")
        } catch WorkspaceStateStoreLoadError.malformedPayload {
            #expect(true)
        }
    }

    @Test
    func loadThrowsUnsupportedSchemaVersionForFutureWorkspaceVersion() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)
        let payload = """
        {
          "schema": { "version": 999 },
          "staff": [],
          "settings": {
            "generationStartDate": "2026-04-19",
            "generationWeekCount": 1,
            "dailyConstraints": []
          }
        }
        """

        try Data(payload.utf8).write(to: fileURL, options: .atomic)

        do {
            _ = try store.load()
            Issue.record("Expected unsupported schema version error.")
        } catch WorkspaceStateStoreLoadError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
        }
    }

    @Test
    func loadDefaultsLegacyMissingNewlyAddedWorkspaceFields() throws {
        let directoryURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directoryURL) }

        let fileURL = directoryURL.appendingPathComponent("workspace-state.json")
        let store = FileWorkspaceStateStore(fileURL: fileURL)
        let payload = """
        {
          "staff": [
            {
              "id": "pct-legacy",
              "name": "PCT Legacy",
              "role": "PCT",
              "blockedDays": [1]
            }
          ],
          "settings": {
            "generationStartDate": "2026-04-19",
            "generationWeekCount": 2,
            "dailyConstraints": []
          },
          "generatedSchedule": {
            "schedule": {
              "startDate": "2026-04-19",
              "weeks": 1,
              "days": [
                {
                  "date": "2026-04-19",
                  "assignments": [
                    {
                      "role": "PCT",
                      "position": 0,
                      "staffId": "pct-legacy",
                      "staffName": "PCT Legacy"
                    }
                  ]
                }
              ]
            },
            "savedAt": "2026-04-20"
          }
        }
        """

        try Data(payload.utf8).write(to: fileURL, options: .atomic)

        let loaded = try #require(try store.load())

        #expect(loaded.schema == .current)
        #expect(loaded.staff.first?.canOpen == true)
        #expect(loaded.staff.first?.canClose == true)
        #expect(loaded.staff.first?.isFloat == false)
        #expect(loaded.staff.first?.floatDays == [])
        #expect(loaded.staff.first?.unavailableDates == [])
        #expect(loaded.staff.first?.requestedDaysOn == [])
        #expect(loaded.staff.first?.preferences == StaffPreferences())
        #expect(loaded.generatedSchedule?.schedule.days.first?.dayOfWeek == .sunday)
        #expect(loaded.generatedSchedule?.schedule.days.first?.isClosed == false)
        #expect(loaded.generatedSchedule?.schedule.days.first?.assignments.first?.slotType == .standard)
        #expect(loaded.generatedSchedule?.schedule.days.first?.assignments.first?.isLocked == false)
        #expect(loaded.generatedSchedule?.schedule.days.first?.assignments.first?.isAlert == false)
        #expect(loaded.generatedSchedule?.schedule.days.first?.assignments.first?.alertMessage == nil)
        #expect(loaded.isManualScheduleStale == false)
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

private struct LegacyWorkspaceState: Codable {
    var staff: [Staff]
    var settings: WorkspaceSettings
    var generatedSchedule: SavedSchedule?
    var manualSchedule: SavedSchedule?
}
#endif
