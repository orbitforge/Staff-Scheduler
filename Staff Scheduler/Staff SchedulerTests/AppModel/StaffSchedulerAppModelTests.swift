#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

@MainActor
struct StaffSchedulerAppModelTests {
    @Test
    func hydrateLoadsWorkspaceFromCoordinatorRepository() throws {
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            ),
            manualSchedule: manualSchedule
        )
        let repository = InMemoryAppRepository(
            initialState: state
        )
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        #expect(model.hasSchedule == false)

        try model.hydrate()

        #expect(model.hasSchedule == true)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.manualSchedule == manualSchedule)
        #expect(model.workspaceState.staff == state.staff)
        #expect(model.workspaceState.settings == state.settings)
        #expect(DateMath.formatISODate(model.generationStartDate) == "2026-04-12")
        #expect(model.generationWeekCount == 2)
    }

    @Test
    func hydrateRestoresPersistedStaleManualScheduleWarning() throws {
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-12"),
                generationWeekCount: 2,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            manualSchedule: manualSchedule,
            isManualScheduleStale: true
        )
        let repository = InMemoryAppRepository(initialState: state)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository)
        )

        #expect(model.hasStaleManualScheduleWarning == false)

        try model.hydrate()

        #expect(model.workspaceState.isManualScheduleStale == true)
        #expect(model.hasStaleManualScheduleWarning == true)
    }

    @Test
    func hydratePublishesMalformedWorkspacePayloadErrorAndLeavesModelUnhydrated() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: [
                    SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
                ]
            ),
            loadError: WorkspaceStateStoreLoadError.malformedPayload("bad json")
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: initialState
            )
        )

        do {
            try model.hydrate()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.malformedPayload {
            #expect(model.hydrationError == .malformedPayload)
            #expect(model.isHydrated == false)
            #expect(model.workspaceState == initialState)
        }
    }

    @Test
    func hydratePublishesUnsupportedWorkspaceSchemaVersionErrorAndLeavesModelUnhydrated() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            loadError: WorkspaceStateStoreLoadError.unsupportedSchemaVersion(999)
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: initialState
            )
        )

        do {
            try model.hydrate()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
            #expect(model.hydrationError == .unsupportedSchemaVersion(999))
            #expect(model.isHydrated == false)
            #expect(model.workspaceState == initialState)
        }
    }

    @Test
    func hydrationFailureBlocksPersistenceMutationsUntilRecovery() throws {
        let repository = InMemoryAppRepository(
            loadError: WorkspaceStateStoreLoadError.malformedPayload("bad json")
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository)
        )

        do {
            try model.hydrate()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.malformedPayload {
            // Expected.
        }

        do {
            try model.updateGenerationWeekCount(2)
            Issue.record("Expected workspace mutation to require hydration.")
        } catch WorkspaceMutationError.hydrationRequired {
            // Expected.
        }

        do {
            try model.generateSchedule()
            Issue.record("Expected schedule generation to require hydration.")
        } catch WorkspaceMutationError.hydrationRequired {
            // Expected.
        }

        do {
            try model.clearSchedules()
            Issue.record("Expected schedule clearing to require hydration.")
        } catch WorkspaceMutationError.hydrationRequired {
            // Expected.
        }

        #expect(repository.workspaceSaveCallCount == 0)
        #expect(repository.generatedSaveCallCount == 0)
        #expect(repository.clearCallCount == 0)
        #expect(repository.clearWorkspaceStateCallCount == 0)
    }

    @Test
    func hydratedWorkspaceMutationStillPersists() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: initialState
            )
        )

        try model.hydrate()
        try model.updateGenerationWeekCount(2)

        #expect(model.isHydrated == true)
        #expect(model.hydrationError == nil)
        #expect(model.generationWeekCount == 2)
        #expect(repository.workspaceSaveCallCount == 1)
        #expect(repository.state == model.workspaceState)
    }

    @Test
    func importWorkspaceStateValidatesThenReplacesHydratedWorkspace() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let importedState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-imported", name: "PCT Imported", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-05-12"),
                generationWeekCount: 3,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )

        try model.hydrate()
        try model.importWorkspaceState(from: try JSONEncoder().encode(importedState))

        #expect(model.isHydrated == true)
        #expect(model.hydrationError == nil)
        #expect(model.workspaceState == importedState)
        #expect(repository.state == importedState)
        #expect(repository.workspaceSaveCallCount == 1)
    }

    @Test
    func preparedWorkspaceImportDoesNotMutateUntilCommitAndCommitPersistsOnce() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let importedState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-imported", name: "PCT Imported", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-05-12"),
                generationWeekCount: 3,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )
        try model.hydrate()

        let candidate = try model.prepareWorkspaceImport(
            from: JSONEncoder().encode(importedState)
        )

        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)

        try model.commitWorkspaceImport(candidate)

        #expect(model.workspaceState == importedState)
        #expect(repository.state == importedState)
        #expect(repository.workspaceSaveCallCount == 1)
    }

    @Test
    func preparedWorkspaceImportProducesValueOnlySummaryWithoutMutating() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let importedState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-imported", name: "RN Imported", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-imported", name: "PCT Imported", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-05-12"),
                generationWeekCount: 3,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-05-12", weeks: 3, days: []),
                savedAt: SchedulingTestFixtures.date("2026-05-12")
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-05-12", weeks: 3, days: []),
                savedAt: SchedulingTestFixtures.date("2026-05-13")
            )
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )
        try model.hydrate()

        let candidate = try model.prepareWorkspaceImport(
            from: JSONEncoder().encode(importedState)
        )

        #expect(candidate.summary.staffCount == 2)
        #expect(candidate.summary.generationWeekCount == 3)
        #expect(candidate.summary.hasGeneratedSchedule)
        #expect(candidate.summary.hasManualSchedule)
        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)
    }

    @Test
    func prepareWorkspaceImportMalformedPayloadPreservesHydratedWorkspace() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )
        try model.hydrate()

        do {
            _ = try model.prepareWorkspaceImport(from: Data("not json".utf8))
            Issue.record("Expected malformed workspace import preparation to fail.")
        } catch WorkspaceStateStoreLoadError.malformedPayload {
            // Expected.
        }

        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)
    }

    @Test
    func prepareWorkspaceImportUnsupportedSchemaPreservesHydratedWorkspace() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )
        try model.hydrate()
        let unsupportedState = WorkspaceState(schema: WorkspaceSchema(version: 999))

        do {
            _ = try model.prepareWorkspaceImport(from: try JSONEncoder().encode(unsupportedState))
            Issue.record("Expected unsupported schema import preparation to fail.")
        } catch WorkspaceStateStoreLoadError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
        }

        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)
    }

    @Test
    func exportWorkspaceStateIsHydrationGatedAndReadOnly() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(initialState: currentState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: currentState
            )
        )

        do {
            _ = try model.exportWorkspaceState()
            Issue.record("Expected workspace export to require hydration.")
        } catch WorkspaceMutationError.hydrationRequired {
            // Expected.
        }

        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)

        try model.hydrate()
        let data = try model.exportWorkspaceState()
        let exportedState = try WorkspaceStateStoreCodec.decodeCanonicalWorkspaceState(from: data)

        #expect(exportedState == currentState)
        #expect(model.workspaceState == currentState)
        #expect(repository.state == currentState)
        #expect(repository.workspaceSaveCallCount == 0)
    }

    @Test
    func hydrateClearsPreviousHydrationErrorAfterSuccessfulLoad() throws {
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: state,
            loadErrors: [
                WorkspaceStateStoreLoadError.malformedPayload("bad json")
            ]
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository)
        )

        do {
            try model.hydrate()
            Issue.record("Expected first hydrate to fail.")
        } catch WorkspaceHydrationError.malformedPayload {
            #expect(model.hydrationError == .malformedPayload)
        }

        try model.hydrate()

        #expect(model.hydrationError == nil)
        #expect(model.isHydrated == true)
        #expect(model.workspaceState == state)
    }

    @Test
    func discardPersistedWorkspaceAfterMalformedHydrationFailureClearsErrorAndStartsFresh() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: [
                    SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
                ]
            ),
            loadError: WorkspaceStateStoreLoadError.malformedPayload("bad json")
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: initialState
            )
        )

        do {
            try model.hydrate()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.malformedPayload {
            #expect(model.hydrationError == .malformedPayload)
        }

        try model.discardPersistedWorkspaceAfterHydrationFailure()

        #expect(repository.clearWorkspaceStateCallCount == 1)
        #expect(model.hydrationError == nil)
        #expect(model.isHydrated == true)
        #expect(model.workspaceState == .empty)
        #expect(model.hasSchedule == false)
        #expect(model.hasStaleManualScheduleWarning == false)

        try model.updateGenerationWeekCount(2)

        #expect(model.generationWeekCount == 2)
        #expect(repository.workspaceSaveCallCount == 1)
    }

    @Test
    func discardPersistedWorkspaceAfterUnsupportedSchemaHydrationFailureClearsErrorAndStartsFresh() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-current", name: "RN Current", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                staff: [
                    SchedulingTestFixtures.makeStaff(id: "rn-loaded", name: "RN Loaded", role: .rn)
                ]
            ),
            loadError: WorkspaceStateStoreLoadError.unsupportedSchemaVersion(999)
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: repository,
                workspaceState: initialState
            )
        )

        do {
            try model.hydrate()
            Issue.record("Expected workspace hydration error.")
        } catch WorkspaceHydrationError.unsupportedSchemaVersion(let version) {
            #expect(version == 999)
            #expect(model.hydrationError == .unsupportedSchemaVersion(999))
        }

        try model.discardPersistedWorkspaceAfterHydrationFailure()

        #expect(repository.clearWorkspaceStateCallCount == 1)
        #expect(model.hydrationError == nil)
        #expect(model.isHydrated == true)
        #expect(model.workspaceState == .empty)
        #expect(model.hasSchedule == false)
        #expect(model.hasStaleManualScheduleWarning == false)
    }

    @Test
    func generateSchedulePersistsGeneratedScheduleAndUpdatesWorkspace() throws {
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-05"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1)
                ]
            )
        )
        let repository = InMemoryAppRepository(initialState: state)
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository, workspaceState: state)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        try model.hydrate()
        try model.generateSchedule()

        #expect(repository.generatedSaveCallCount == 1)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.hasSchedule == true)
        #expect(model.activeScheduleSummary?.totalDays == 7)
        #expect(repository.state.staff == state.staff)
        #expect(repository.state.settings == state.settings)
    }

    @Test
    func moveStaffReordersWorkspaceAndPersistsTheNewOrder() throws {
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
            ]
        )
        let repository = InMemoryAppRepository(initialState: state)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: state)
        )

        try model.hydrate()
        try model.moveStaff(fromOffsets: IndexSet(integer: 0), toOffset: 2)

        #expect(model.workspaceState.staff.map(\.id) == ["pct-1", "rn-1", "rn-2"])
        #expect(repository.state.staff.map(\.id) == ["pct-1", "rn-1", "rn-2"])
    }

    @Test
    func activeScheduleAnalyticsProjectsCoverageFairnessAndAlerts() throws {
        let schedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        isClosed: false,
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                            .unfilled(role: .rn, position: 1),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-02"),
                        isClosed: false,
                        assignments: [
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-2",
                                staffName: "RN 2",
                                isAlert: true,
                                alertMessage: "Manual review"
                            ),
                            Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 1),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .thursday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: schedule
        )
        let repository = InMemoryAppRepository(initialState: state)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: state)
        )

        let analytics = try #require(model.activeScheduleAnalytics)

        #expect(analytics.totalOpenDays == 2)
        #expect(analytics.fullyStaffedOpenDays == 1)
        #expect(analytics.filledAssignments == 4)
        #expect(analytics.requiredAssignments == 5)
        #expect(analytics.shortageCount == 1)
        #expect(analytics.availabilityLimitedShortageCount == 0)
        #expect(analytics.assignmentGapCount == 1)
        #expect(analytics.attentionDayCount == 2)
        #expect(analytics.fairnessHighlights.first(where: { $0.role == .rn })?.assignmentSpread == 1)
        #expect(analytics.fairnessHighlights.first(where: { $0.role == .pct })?.assignmentSpread == 0)
        #expect(analytics.alerts.count == 2)
        #expect(analytics.alerts[0].title == "Wed 2026-04-01")
        #expect(analytics.alerts[0].labels.contains("1 unfilled"))
        #expect(analytics.alerts[1].title == "Thu 2026-04-02")
        #expect(analytics.alerts[1].labels.contains("1 alert"))
    }

    @Test
    func activeScheduleAnalyticsReturnsNilWhenNoActiveScheduleExists() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleAnalytics == nil)
        #expect(model.activeScheduleAttentionPanel == nil)
    }

    @Test
    func activeScheduleAnalyticsUsesManualScheduleWhenManualOverridesGenerated() throws {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-generated", staffName: "RN Generated")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let manualSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-08"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-08"),
                        assignments: [
                            Assignment.unfilled(role: .rn, position: 0)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-generated", name: "RN Generated", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-manual", name: "RN Manual", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-08"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0)
                ]
            ),
            generatedSchedule: generatedSchedule,
            manualSchedule: manualSchedule
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(initialState: state),
                workspaceState: state
            )
        )

        let analytics = try #require(model.activeScheduleAnalytics)

        #expect(model.activeScheduleSource == .manual)
        #expect(analytics.requiredAssignments == 1)
        #expect(analytics.filledAssignments == 0)
        #expect(analytics.shortageCount == 1)
        #expect(analytics.alerts.first?.title == "Wed 2026-04-08")
    }

    @Test
    func activeScheduleAttentionPanelProjectsPriorityMetricsAndOrderedAlerts() throws {
        let schedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [
                            Assignment.unfilled(role: .rn, position: 0),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-06"),
                        assignments: [
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-1",
                                staffName: "RN 1",
                                isAlert: true,
                                alertMessage: "Manual review"
                            ),
                            Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-07"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-08")
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-05"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 1, pctCount: 1),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 1),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .tuesday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: schedule
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(initialState: state),
                workspaceState: state
            )
        )

        let panel = try #require(model.activeScheduleAttentionPanel)

        #expect(panel.metrics.map(\.title) == ["Shortages", "Attention", "Coverage", "Availability-Limited", "Assignable Gap", "Fairness"])
        #expect(panel.metrics[0].value == "1 unfilled")
        #expect(panel.metrics[1].value == "2 attention days")
        #expect(panel.metrics[2].value == "5 of 6 required filled")
        #expect(panel.metrics[3].value == "0 availability-limited")
        #expect(panel.metrics[4].value == "1 assignable gap")
        #expect(panel.metrics[5].value.contains("RN spread"))
        #expect(panel.alerts.map(\.kind) == [.shortage, .attention, .fairness])
        #expect(panel.alerts[0].title == "Sun 2026-04-05")
        #expect(panel.alerts[0].labels.contains("1 unfilled"))
        #expect(panel.alerts[1].title == "Mon 2026-04-06")
        #expect(panel.alerts[1].labels.contains("1 alert"))
        #expect(panel.alerts[2].kind == .fairness)
        #expect(panel.alerts[2].labels.contains("Spread 2"))
    }

    @Test
    func updateGenerationInputsNormalizesAndPersistsWorkspaceSettings() throws {
        let repository = InMemoryAppRepository()
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository)
        )

        try model.hydrate()
        let midday = SchedulingTestFixtures.date("2026-04-12").addingTimeInterval(15 * 60 * 60)
        try model.updateGenerationStartDate(midday)
        try model.updateGenerationWeekCount(0)

        #expect(DateMath.formatISODate(model.generationStartDate) == "2026-04-12")
        #expect(model.generationWeekCount == 1)
        #expect(DateMath.formatISODate(model.workspaceState.settings.generationStartDate) == "2026-04-12")
        #expect(model.workspaceState.settings.generationWeekCount == 1)
        #expect(repository.workspaceSaveCallCount == 2)
    }

    @Test
    func staffEditingActionsPersistWorkspaceBackedState() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        try model.addStaff()
        let addedStaffID = try #require(model.workspaceState.staff.last?.id)

        try model.updateStaffName(id: addedStaffID, name: "Alex")
        try model.updateStaffRole(id: addedStaffID, role: .pct)
        try model.removeStaff(id: "rn-1")

        #expect(repository.workspaceSaveCallCount == 4)
        #expect(model.workspaceState.staff.count == 1)
        #expect(model.workspaceState.staff[0].id == addedStaffID)
        #expect(model.workspaceState.staff[0].name == "Alex")
        #expect(model.workspaceState.staff[0].role == .pct)
        #expect(repository.state.staff == model.workspaceState.staff)
        #expect(repository.state.settings == initialState.settings)
    }

    @Test
    func staffDetailEditingActionsPersistPTOAndPreferenceStateThroughWorkspacePath() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        let ptoDate = SchedulingTestFixtures.date("2026-04-17")
        let requestedDate = SchedulingTestFixtures.date("2026-04-18")

        try model.updateStaffName(id: "pct-1", name: "Casey")
        try model.updateStaffCanOpen(id: "pct-1", canOpen: false)
        try model.updateStaffCanClose(id: "pct-1", canClose: false)
        try model.updateStaffIsFloat(id: "pct-1", isFloat: true)
        try model.updateStaffPreferThreeDays(id: "pct-1", isEnabled: true)
        try model.updateStaffWantExtraShifts(id: "pct-1", isEnabled: true)
        try model.updateStaffPreferFourDaysInARow(id: "pct-1", isEnabled: true)
        try model.updateStaffMaxTwoConsecutive(id: "pct-1", isEnabled: true)
        try model.updateStaffMaximizeSaturdays(id: "pct-1", isEnabled: true)
        try model.updateStaffBlockedDay(id: "pct-1", weekday: .monday, isEnabled: true)
        try model.updateStaffFloatDay(id: "pct-1", weekday: .tuesday, isEnabled: true)
        try model.addStaffPTODate(id: "pct-1", date: ptoDate)
        try model.addStaffRequestedDay(id: "pct-1", date: requestedDate, shiftPreference: .any)
        try model.updateStaffRequestedDayPreference(
            id: "pct-1",
            date: requestedDate,
            shiftPreference: .close
        )
        try model.removeStaffRequestedDay(id: "pct-1", date: requestedDate)
        try model.removeStaffPTODate(id: "pct-1", date: ptoDate)

        let staff = try #require(model.workspaceState.staff.first(where: { $0.id == "pct-1" }))

        #expect(repository.workspaceSaveCallCount == 16)
        #expect(repository.state == model.workspaceState)
        #expect(staff.name == "Casey")
        #expect(staff.canOpen == false)
        #expect(staff.canClose == false)
        #expect(staff.isFloat == true)
        #expect(staff.preferences == StaffPreferences(
            preferThreeDays: true,
            wantExtraShifts: true,
            preferFourDaysInARow: true,
            maxTwoConsecutive: true,
            maximizeSaturdays: true
        ))
        #expect(staff.blockedDays == [.monday])
        #expect(staff.floatDays == [.tuesday])
        #expect(staff.unavailableDates.isEmpty)
        #expect(staff.requestedDaysOn.isEmpty)
    }

    @Test
    func settingsEditingActionsPersistGenerationInputsAndDailyConstraints() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        try model.updateGenerationStartDate(SchedulingTestFixtures.date("2026-04-13"))
        try model.updateGenerationWeekCount(3)
        try model.updateDailyConstraintCount(weekday: .monday, role: .rn, count: 2)
        try model.updateDailyConstraintCount(weekday: .monday, role: .pct, count: 0)

        let mondayConstraint = try #require(
            model.workspaceState.settings.dailyConstraints.first(where: { $0.weekday == .monday })
        )

        #expect(repository.workspaceSaveCallCount == 4)
        #expect(DateMath.formatISODate(model.workspaceState.settings.generationStartDate) == "2026-04-13")
        #expect(model.workspaceState.settings.generationWeekCount == 3)
        #expect(mondayConstraint.requirement(for: .rn) == 2)
        #expect(mondayConstraint.requirement(for: .pct) == 0)
        #expect(repository.state.settings == model.workspaceState.settings)
        #expect(repository.state.generatedSchedule == nil)
        #expect(repository.state.manualSchedule == nil)
    }

    @Test
    func materialSettingsEditMarksManualScheduleStaleAndPreservesManualSchedule() throws {
        let generatedSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule,
            manualSchedule: manualSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        #expect(model.hasStaleManualScheduleWarning == false)

        try model.updateGenerationWeekCount(2)

        #expect(model.hasStaleManualScheduleWarning == true)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.activeSchedule == manualSchedule)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule == manualSchedule)
        #expect(model.workspaceState.isManualScheduleStale == true)
        #expect(model.workspaceState.settings.generationWeekCount == 2)
        #expect(repository.state.isManualScheduleStale == true)
    }

    @Test
    func regenerateOrClearResolvesStaleManualScheduleWarning() throws {
        let staleState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-08"),
                savedAt: SchedulingTestFixtures.date("2026-04-09")
            )
        )
        let regenerateRepository = InMemoryAppRepository(initialState: staleState)
        let regenerateModel = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: regenerateRepository,
                workspaceState: staleState
            )
        )

        try regenerateModel.hydrate()
        try regenerateModel.updateGenerationWeekCount(2)
        #expect(regenerateModel.hasStaleManualScheduleWarning == true)

        try regenerateModel.regenerateSchedule()

        #expect(regenerateModel.hasStaleManualScheduleWarning == false)
        #expect(regenerateModel.activeScheduleSource == .manual)
        #expect(regenerateModel.workspaceState.isManualScheduleStale == false)
        #expect(regenerateRepository.state.isManualScheduleStale == false)

        let clearRepository = InMemoryAppRepository(initialState: staleState)
        let clearModel = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: clearRepository,
                workspaceState: staleState
            )
        )

        try clearModel.hydrate()
        try clearModel.updateDailyConstraintCount(weekday: .monday, role: .rn, count: 0)
        #expect(clearModel.hasStaleManualScheduleWarning == true)

        try clearModel.clearSchedules()

        #expect(clearModel.hasStaleManualScheduleWarning == false)
        #expect(clearModel.hasSchedule == false)
        #expect(clearModel.workspaceState.isManualScheduleStale == false)
        #expect(clearRepository.state.isManualScheduleStale == false)
    }

    @Test
    func staleWarningRegenerateReplacesManualOverrideWithFreshGeneratedSchedule() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-01"),
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-08"),
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        try model.updateGenerationWeekCount(2)
        #expect(model.hasStaleManualScheduleWarning == true)
        #expect(model.activeScheduleSource == .manual)

        try model.regenerateStaleManualSchedule()

        let generatedSchedule = try #require(model.workspaceState.generatedSchedule)

        #expect(model.hasStaleManualScheduleWarning == false)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.workspaceState.manualSchedule == nil)
        #expect(model.workspaceState.isManualScheduleStale == false)
        #expect(DateMath.formatISODate(generatedSchedule.schedule.startDate) == "2026-04-06")
        #expect(generatedSchedule.schedule.weeks == 2)
        #expect(repository.state.manualSchedule == nil)
        #expect(repository.state.isManualScheduleStale == false)
    }

    @Test
    func workspaceMutationControllerMarksManualScheduleStaleOnlyForMaterialInputs() throws {
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            manualSchedule: manualSchedule
        )
        let controller = WorkspaceMutationController()

        let materialEffect = try controller.prepareWorkspaceStateMutation(
            from: currentState,
            markManualScheduleStale: true
        ) { state in
            state.settings.generationWeekCount = 2
        }
        let nonMaterialEffect = try controller.prepareWorkspaceStateMutation(
            from: currentState,
            markManualScheduleStale: false
        ) { state in
            try state.updateStaff(id: "rn-1") { staff in
                staff.name = "RN Updated"
            }
        }

        #expect(materialEffect.shouldMarkManualScheduleStale == true)
        #expect(materialEffect.updatedState.manualSchedule == manualSchedule)
        #expect(materialEffect.updatedState.settings.generationWeekCount == 2)
        #expect(nonMaterialEffect.shouldMarkManualScheduleStale == false)
        #expect(nonMaterialEffect.updatedState.manualSchedule == manualSchedule)
        #expect(nonMaterialEffect.updatedState.staff[0].name == "RN Updated")
    }

    @Test
    func workspaceMutationControllerPreparesManualMutationClearBehavior() throws {
        let currentState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            manualSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-08"),
                savedAt: SchedulingTestFixtures.date("2026-04-09")
            )
        )
        let controller = WorkspaceMutationController()

        let effect = try #require(
            controller.prepareManualScheduleMutation(
                from: currentState,
                clearStaleManualScheduleWarning: true
            ) { state in
                state.applyManualSchedule(
                    makeSchedule(startISO: "2026-04-15"),
                    savedAt: SchedulingTestFixtures.date("2026-04-16")
                )
            }
        )

        #expect(effect.shouldClearStaleManualScheduleWarning == true)
        #expect(DateMath.formatISODate(effect.manualSchedule.schedule.startDate) == "2026-04-15")
        #expect(effect.manualSchedule.savedAt == SchedulingTestFixtures.date("2026-04-16"))
    }

    @Test
    func workspaceMutationControllerClearsStaleWarningWhenManualScheduleDisappears() {
        let controller = WorkspaceMutationController()
        let workspaceWithoutManualSchedule = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: makeSchedule(startISO: "2026-04-01"),
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            )
        )

        let reconciled = controller.reconciledStaleManualScheduleWarning(
            currentValue: true,
            workspaceState: workspaceWithoutManualSchedule
        )

        #expect(reconciled == false)
    }

    @Test
    func workspaceEditingPreservesManualSchedulePrecedence() throws {
        let generatedSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-09")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule,
            manualSchedule: manualSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.updateStaffName(id: "rn-1", name: "RN Updated")
        try model.updateDailyConstraintCount(weekday: .sunday, role: .rn, count: 2)

        #expect(model.activeScheduleSource == .manual)
        #expect(model.hasStaleManualScheduleWarning == true)
        #expect(model.workspaceState.activeSchedule == manualSchedule)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule == manualSchedule)
        #expect(repository.state.activeScheduleSource == .manual)
        #expect(repository.state.manualSchedule == manualSchedule)
    }

    @Test
    func assignStaffToActiveSchedulePersistsManualScheduleOverride() throws {
        let generatedSchedule = SavedSchedule(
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
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.assignStaff(
            withID: "rn-2",
            toAssignmentOn: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments[0] == Assignment(
            role: .rn,
            position: 0,
            staffId: "rn-2",
            staffName: "RN 2",
            hours: 12
        ))
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
        #expect(model.activeScheduleDays[0].assignments[0].staffDisplayName == "RN 2")
    }

    @Test
    func reassignAssignmentPersistsManualScheduleOverrideAndKeepsGeneratedScheduleUntouched() throws {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                            Assignment.unfilled(role: .rn, position: 1, hours: 8)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.reassignAssignment(
            from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
            to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 1)
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments == [
            Assignment.unfilled(role: .rn, position: 0, hours: 12),
            Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1", hours: 8)
        ])
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
        #expect(model.activeScheduleDays[0].assignments[1].staffDisplayName == "RN 1")
    }

    @Test
    func swapAssignmentsPersistsManualScheduleAndKeepsGeneratedScheduleUntouched() throws {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8),
                            Assignment(role: .pct, position: 1, staffId: "pct-2", staffName: "PCT 2", hours: 10)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.swapAssignments(
            ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
            with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 1)
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments == [
            Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2", hours: 8),
            Assignment(role: .pct, position: 1, staffId: "pct-1", staffName: "PCT 1", hours: 10)
        ])
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
        #expect(model.activeScheduleDays[0].assignments[0].staffDisplayName == "PCT 2")
    }

    @Test
    func swapAssignmentsRejectsCrossRoleOperationWithoutPersistingPartialMutation() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        do {
            try model.swapAssignments(
                ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
                with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0)
            )
            Issue.record("Expected cross-role swap to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentRoleMismatch(expected: .rn, actual: .pct))
        }

        #expect(repository.manualSaveCallCount == 0)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule == nil)
        #expect(repository.state.generatedSchedule == generatedSchedule)
    }

    @Test
    func reassignAssignmentRejectsCrossRoleOperationWithoutPersistingPartialMutation() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12),
                            Assignment.unfilled(role: .pct, position: 0, hours: 8)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        do {
            try model.reassignAssignment(
                from: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .rn, position: 0),
                to: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0)
            )
            Issue.record("Expected cross-role reassignment to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentRoleMismatch(expected: .rn, actual: .pct))
        }

        #expect(repository.manualSaveCallCount == 0)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule == nil)
        #expect(repository.state.generatedSchedule == generatedSchedule)
    }

    @Test
    func swapAssignmentsRejectLockedDestinationWithoutPersistingPartialMutation() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", hours: 8),
                            Assignment(role: .pct, position: 1, staffId: "pct-2", staffName: "PCT 2", hours: 10, isLocked: true)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        do {
            try model.swapAssignments(
                ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 0),
                with: ScheduleSlotReference(date: SchedulingTestFixtures.date("2026-04-01"), role: .pct, position: 1)
            )
            Issue.record("Expected locked-slot swap to fail")
        } catch {
            #expect(error as? WorkspaceStateEditError == .assignmentSlotLocked(
                dateISO: "2026-04-01",
                role: .pct,
                position: 1
            ))
        }

        #expect(repository.manualSaveCallCount == 0)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule == nil)
        #expect(repository.state.generatedSchedule == generatedSchedule)
    }

    @Test
    func clearAssignmentPersistsUnfilledManualScheduleAndKeepsManualPrecedence() throws {
        let generatedSchedule = SavedSchedule(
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
            savedAt: SchedulingTestFixtures.date("2026-04-01")
        )
        let manualSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2", hours: 8)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule,
            manualSchedule: manualSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.clearAssignment(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .pct,
            position: 0
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments[0] == Assignment.unfilled(
            role: .pct,
            position: 0,
            hours: 8
        ))
        #expect(model.activeScheduleDays[0].assignments[0].isUnfilled == true)
        #expect(model.activeScheduleDays[0].assignments[0].staffDisplayName == ScheduleConstants.unfilledLabel)
    }

    @Test
    func lockAndUnlockAssignmentPersistManualScheduleState() throws {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", hours: 12)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-02")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: WorkspaceState.defaultDailyConstraints
            ),
            generatedSchedule: generatedSchedule
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.lockAssignment(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments[0].isLocked == true)
        #expect(model.activeScheduleDays[0].assignments[0].statusLabels.contains("Locked") == true)

        try model.unlockAssignment(
            on: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 0
        )

        #expect(repository.manualSaveCallCount == 2)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule == generatedSchedule)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments[0].isLocked == false)
        #expect(model.activeScheduleDays[0].assignments[0].statusLabels.contains("Locked") == false)
    }

    @Test
    func regenerateDayPersistsManualScheduleAndKeepsGeneratedScheduleUntouched() throws {
        let generatedBlock = ScheduleBlock(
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
        let manualBlock = ScheduleBlock(
            startDate: generatedBlock.startDate,
            weeks: generatedBlock.weeks,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                )
            ]
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-03-29"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: generatedBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.regenerateDay(on: SchedulingTestFixtures.date("2026-04-01"))

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule?.schedule == generatedBlock)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments == [
            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
            Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
        ])
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
    }

    @Test
    func regenerateWeekPersistsManualScheduleAndLeavesOutsideDaysUntouched() throws {
        let generatedBlock = ScheduleBlock(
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
        let manualBlock = ScheduleBlock(
            startDate: generatedBlock.startDate,
            weeks: generatedBlock.weeks,
            days: [
                generatedBlock.days[0],
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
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
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-9", name: "RN 9", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-03-29"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 0),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: generatedBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.regenerateWeek(at: 1)

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule?.schedule == generatedBlock)
        #expect(model.workspaceState.manualSchedule?.schedule.days == [
            generatedBlock.days[0],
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
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
    }

    @Test
    func regenerateSchedulePersistsManualSchedulePreservesLockedAssignmentsAndKeepsGeneratedScheduleUntouched() throws {
        let generatedBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-generated-1", staffName: "Generated RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-generated-3", staffName: "Generated RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-30"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-generated-2", staffName: "Generated RN 2")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-generated-2", staffName: "Generated RN 2"),
                        Assignment(role: .rn, position: 1, staffId: "rn-generated-1", staffName: "Generated RN 1")
                    ]
                )
            ]
        )
        let manualBlock = ScheduleBlock(
            startDate: generatedBlock.startDate,
            weeks: generatedBlock.weeks,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-30"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-03-29"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .sunday, rnCount: 2, pctCount: 0),
                    SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 1, pctCount: 0)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: generatedBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        hydrateForMutation(model)
        try model.regenerateSchedule()

        let expectedManualBlock = ScheduleBlock(
            startDate: generatedBlock.startDate,
            weeks: generatedBlock.weeks,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-29"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-03-30"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )

        #expect(repository.manualSaveCallCount == 1)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.generatedSchedule?.schedule == generatedBlock)
        #expect(model.workspaceState.manualSchedule?.schedule == expectedManualBlock)
        #expect(model.workspaceState.activeSchedule?.schedule == expectedManualBlock)
        #expect(repository.state.generatedSchedule?.schedule == generatedBlock)
        #expect(repository.state.manualSchedule == model.workspaceState.manualSchedule)
    }

    @Test
    func regenerateScheduleAfterGenerateScheduleKeepsAssignmentsFilledForDefaultWorkspace() throws {
        let initialState = WorkspaceState(
            referenceDate: SchedulingTestFixtures.date("2026-04-05")
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        try model.generateSchedule()

        let generatedAssignments = model.activeScheduleDays.flatMap(\.assignments)
        #expect(generatedAssignments.isEmpty == false)
        #expect(generatedAssignments.allSatisfy { $0.isUnfilled == false })

        try model.regenerateSchedule()

        let regeneratedAssignments = model.activeScheduleDays.flatMap(\.assignments)
        #expect(model.activeScheduleSource == .manual)
        #expect(regeneratedAssignments.isEmpty == false)
        #expect(regeneratedAssignments.allSatisfy { $0.isUnfilled == false })
        #expect(model.workspaceState.generatedSchedule?.schedule.days.flatMap(\.assignments).allSatisfy { $0.isUnfilled == false } == true)
    }

    @Test
    func manualAssignmentEditingStillWorksAfterDayRegeneration() throws {
        let manualBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
                        Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
                    ]
                )
            ]
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-3", name: "RN 3", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-03-29"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 2, pctCount: 0)
                ]
            ),
            generatedSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-02")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            )
        )
        let repository = InMemoryAppRepository(initialState: initialState)
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        )

        try model.hydrate()
        try model.regenerateDay(on: SchedulingTestFixtures.date("2026-04-01"))
        try model.assignStaff(
            withID: "rn-3",
            toAssignmentOn: SchedulingTestFixtures.date("2026-04-01"),
            role: .rn,
            position: 1
        )

        #expect(repository.manualSaveCallCount == 2)
        #expect(model.workspaceState.manualSchedule?.schedule.days[0].assignments == [
            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1", isLocked: true),
            Assignment(role: .rn, position: 1, staffId: "rn-3", staffName: "RN 3")
        ])
        #expect(model.activeScheduleDays[0].assignments[1].staffDisplayName == "RN 3")
    }

    @Test
    func generateScheduleUsesUpdatedGenerationInputs() throws {
        let repository = InMemoryAppRepository()
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        try model.hydrate()
        try model.updateGenerationStartDate(SchedulingTestFixtures.date("2026-04-12"))
        try model.updateGenerationWeekCount(2)

        try model.generateSchedule()

        #expect(repository.generatedSaveCallCount == 1)
        #expect(model.activeScheduleSummary?.totalDays == 14)
        #expect(model.activeScheduleDays.first?.dateISO == "2026-04-12")
    }

    @Test
    func clearSchedulesRemovesActiveSchedule() throws {
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 2,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 1)
                ]
            ),
            generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01"))
        )
        let repository = InMemoryAppRepository(
            initialState: initialState
        )
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository, workspaceState: initialState)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        try model.hydrate()
        #expect(model.hasSchedule == true)

        try model.clearSchedules()

        #expect(repository.clearCallCount == 1)
        #expect(model.hasSchedule == false)
        #expect(model.activeScheduleSource == nil)
        #expect(model.workspaceState.staff == initialState.staff)
        #expect(model.workspaceState.settings == initialState.settings)
    }

    @Test
    func activeScheduleSummaryCountsClosedAndUnfilledAssignments() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment.unfilled(role: .pct, position: 0)
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    isClosed: true,
                    assignments: []
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let summary = model.activeScheduleSummary

        #expect(summary?.startDateISO == "2026-04-01")
        #expect(summary?.endDateISO == "2026-04-02")
        #expect(summary?.totalDays == 2)
        #expect(summary?.closedDays == 1)
        #expect(summary?.assignmentCount == 2)
        #expect(summary?.unfilledCount == 1)
    }

    @Test
    func activeScheduleDaysProjectsOrderedDaysWithOpenClosedAndAssignments() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    isClosed: true,
                    assignments: []
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    isClosed: false,
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment.unfilled(role: .pct, position: 0)
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let days = model.activeScheduleDays

        #expect(days.count == 2)
        #expect(days[0].dateISO == "2026-04-01")
        #expect(days[0].dayState == .open)
        #expect(days[0].filledAssignmentCount == 1)
        #expect(days[0].unfilledAssignmentCount == 1)
        #expect(days[0].inspectionSummary == "1 filled • 1 unfilled")
        #expect(days[0].hasCoverageGap == true)
        #expect(days[0].assignments.count == 2)
        #expect(days[0].assignments[0].slotLabel == "RN 1")
        #expect(days[0].assignments[0].staffDisplayName == "RN 1")
        #expect(days[0].assignments[0].statusLabels.isEmpty == true)
        #expect(days[0].assignments[1].label == "PCT • \(ScheduleConstants.unfilledLabel)")
        #expect(days[0].assignments[1].slotLabel == "PCT 1")
        #expect(days[0].assignments[1].staffDisplayName == ScheduleConstants.unfilledLabel)
        #expect(days[0].assignments[1].statusLabels == ["Unfilled"])
        #expect(days[0].assignments[1].isUnfilled == true)
        #expect(days[1].dateISO == "2026-04-02")
        #expect(days[1].dayState == .closed)
        #expect(days[1].filledAssignmentCount == 0)
        #expect(days[1].unfilledAssignmentCount == 0)
        #expect(days[1].inspectionSummary == "Closed")
        #expect(days[1].hasCoverageGap == false)
        #expect(days[1].assignments.isEmpty == true)
    }

    @Test
    func activeScheduleDaysProducesReadableInspectionSummaryForOpenDaysWithoutGaps() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    assignments: []
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let days = model.activeScheduleDays

        #expect(days[0].inspectionSummary == "2 filled • Fully staffed")
        #expect(days[0].hasCoverageGap == false)
        #expect(days[1].inspectionSummary == "No assignments")
        #expect(days[1].hasCoverageGap == false)
    }

    @Test
    func activeScheduleDaysSortAssignmentsWithRNsBeforePCTsInStablePositionOrder() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .pct, position: 1, staffId: "pct-2", staffName: "PCT 2"),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2"),
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let assignments = model.activeScheduleDays[0].assignments

        #expect(assignments.map(\.slotLabel) == ["RN 1", "RN 2", "PCT 1", "PCT 2"])
        #expect(assignments.map(\.role) == [.rn, .rn, .pct, .pct])
    }

    @Test
    func activeScheduleDaysProjectsReadableAssignmentRowMetadataForLockedAndAlertedAssignments() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(
                            role: .rn,
                            position: 1,
                            staffId: "rn-2",
                            staffName: "RN 2",
                            hours: 12,
                            isLocked: true
                        ),
                        Assignment(
                            role: .pct,
                            position: 0,
                            staffId: "pct-1",
                            staffName: "PCT 1",
                            isAlert: true,
                            alertMessage: "Watch overtime"
                        )
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let assignments = model.activeScheduleDays[0].assignments

        #expect(assignments[0].slotLabel == "RN 2")
        #expect(assignments[0].staffDisplayName == "RN 2")
        #expect(assignments[0].hoursText == "12h")
        #expect(assignments[0].alertText == nil)
        #expect(assignments[0].statusLabels == ["Locked"])
        #expect(assignments[1].slotLabel == "PCT 1")
        #expect(assignments[1].staffDisplayName == "PCT 1")
        #expect(assignments[1].hoursText == nil)
        #expect(assignments[1].alertText == "Watch overtime")
        #expect(assignments[1].statusLabels == ["Alert"])
    }

    @Test
    func activeScheduleDaysProjectsAssignmentHoursAndAlertTextSeparately() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(
                            role: .rn,
                            position: 0,
                            staffId: "rn-1",
                            staffName: "RN 1",
                            hours: 8.5,
                            isAlert: true,
                            alertMessage: "Watch turnover"
                        )
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let assignment = model.activeScheduleDays[0].assignments[0]

        #expect(assignment.hoursText == "8.5h")
        #expect(assignment.alertText == "Watch turnover")
        #expect(assignment.statusLabels == ["Alert"])
    }

    @Test
    func activeSchedulePersonGridProjectsDeterministicRowsAndCellStates() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN Alpha"),
                        Assignment(
                            role: .pct,
                            position: 0,
                            slotType: .opener,
                            staffId: "pct-a",
                            staffName: "PCT Alpha"
                        ),
                        Assignment(
                            role: .pct,
                            position: 2,
                            slotType: .closer,
                            staffId: "pct-b",
                            staffName: "PCT Beta"
                        )
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN Alpha")
                    ]
                )
            ]
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(
                    id: "pct-b",
                    name: "PCT Beta",
                    role: .pct
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "rn-b",
                    name: "RN Beta",
                    role: .rn,
                    requestedDaysOn: [
                        RequestedDayOn(
                            date: SchedulingTestFixtures.date("2026-04-01"),
                            shiftPreference: .open
                        )
                    ]
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "pct-a",
                    name: "PCT Alpha",
                    role: .pct
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "rn-a",
                    name: "RN Alpha",
                    role: .rn,
                    unavailableDates: [SchedulingTestFixtures.date("2026-04-02")]
                )
            ],
            generatedSchedule: SavedSchedule(schedule: schedule)
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(),
                workspaceState: state
            )
        )

        let grid = try #require(model.activeSchedulePersonGrid)

        #expect(grid.dates.map(\.dateISO) == ["2026-04-01", "2026-04-02"])
        #expect(grid.rows.map(\.staffID) == ["pct-b", "rn-b", "pct-a", "rn-a"])

        let rnAlphaRow = try #require(grid.rows.first(where: { $0.staffID == "rn-a" }))
        let rnBetaRow = try #require(grid.rows.first(where: { $0.staffID == "rn-b" }))
        let pctAlphaRow = try #require(grid.rows.first(where: { $0.staffID == "pct-a" }))
        let pctBetaRow = try #require(grid.rows.first(where: { $0.staffID == "pct-b" }))

        #expect(rnAlphaRow.cells[0].kind == .standard)
        #expect(rnAlphaRow.cells[0].primaryText == "RN 1")
        #expect(rnAlphaRow.cells[1].kind == .pto)
        #expect(rnAlphaRow.cells[1].primaryText == "RO")
        #expect(rnAlphaRow.cells[1].isBoldPrimaryText == true)

        #expect(rnBetaRow.cells[0].kind == .requested)
        #expect(rnBetaRow.cells[0].primaryText == "Req")
        #expect(rnBetaRow.cells[0].secondaryText == "Open")
        #expect(rnBetaRow.cells[0].isRequestedDay == true)

        #expect(pctAlphaRow.cells[0].kind == .opener)
        #expect(pctAlphaRow.cells[0].primaryText == "PCT 1")
        #expect(pctAlphaRow.cells[0].isBoldPrimaryText == true)

        #expect(pctBetaRow.cells[0].kind == .closer)
        #expect(pctBetaRow.cells[0].primaryText == "PCT 3")
        #expect(pctBetaRow.cells[0].isBoldPrimaryText == true)
    }

    @Test
    func activeScheduleQuickGlanceProjectsWeekSaturdayAndFridayCounts() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-03-29"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-03"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN Alpha")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-04"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-a", staffName: "RN Alpha")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-10"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN Beta")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-11"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-b", staffName: "RN Beta")
                    ]
                )
            ]
        )
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-a", name: "RN Alpha", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "rn-b", name: "RN Beta", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-a", name: "PCT Alpha", role: .pct)
            ],
            generatedSchedule: SavedSchedule(schedule: schedule)
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(),
                workspaceState: state
            )
        )

        let grid = try #require(model.activeScheduleQuickGlanceGrid)

        #expect(grid.weekColumns.map(\.title) == ["Week 1", "Week 2"])
        #expect(grid.rows.map(\.staffID) == ["rn-a", "rn-b", "pct-a"])

        let rnA = try #require(grid.rows.first(where: { $0.staffID == "rn-a" }))
        let rnB = try #require(grid.rows.first(where: { $0.staffID == "rn-b" }))
        let pctA = try #require(grid.rows.first(where: { $0.staffID == "pct-a" }))

        #expect(rnA.saturdayCount == 1)
        #expect(rnA.weekShiftCounts == [2, 0])
        #expect(rnA.fridayCount == 1)

        #expect(rnB.saturdayCount == 1)
        #expect(rnB.weekShiftCounts == [0, 2])
        #expect(rnB.fridayCount == 1)

        #expect(pctA.saturdayCount == 0)
        #expect(pctA.weekShiftCounts == [0, 0])
        #expect(pctA.fridayCount == 0)
    }

    @Test
    func activeScheduleDaysProjectsAttentionHighlightsForCoverageGapsAndAlerts() {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment.unfilled(role: .rn, position: 0),
                        Assignment(
                            role: .pct,
                            position: 0,
                            staffId: "pct-1",
                            staffName: "PCT 1",
                            isAlert: true,
                            alertMessage: "Check coverage"
                        )
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-02"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let days = model.activeScheduleDays

        #expect(days[0].hasAttentionItems == true)
        #expect(days[0].attentionLabels == ["1 unfilled", "1 alert"])
        #expect(days[0].alertAssignmentCount == 1)
        #expect(days[1].hasAttentionItems == false)
        #expect(days[1].attentionLabels.isEmpty == true)
        #expect(days[1].alertAssignmentCount == 0)
    }

    @Test
    func activeScheduleWeekSectionsProjectsOrderedWeeksWithStableWeekIndexing() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-12"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-2", staffName: "RN 2")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSections = model.activeScheduleWeekSections

        #expect(weekSections.count == 1)
        let firstWeek = try #require(weekSections.first)
        #expect(firstWeek.title == "Week 1")
        #expect(firstWeek.weekIndex == 0)
        #expect(firstWeek.days.map(\.dateISO) == ["2026-04-06"])
    }

    @Test
    func activeScheduleWeekSectionsReportsClosedAndUnfilledRollups() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment.unfilled(role: .pct, position: 0)
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    isClosed: true,
                    assignments: []
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-12"),
                    assignments: [
                        Assignment.unfilled(role: .rn, position: 0)
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSections = model.activeScheduleWeekSections

        #expect(weekSections.count == 1)
        let firstWeek = try #require(weekSections.first)
        #expect(firstWeek.openDayCount == 0)
        #expect(firstWeek.closedDayCount == 1)
        #expect(firstWeek.unfilledAssignmentCount == 0)
    }

    @Test
    func activeScheduleWeekSectionsReportsAttentionRollups() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 2,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [
                        Assignment.unfilled(role: .rn, position: 0),
                        Assignment(
                            role: .pct,
                            position: 0,
                            staffId: "pct-1",
                            staffName: "PCT 1",
                            isAlert: true,
                            alertMessage: "Late handoff"
                        )
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-12"),
                    assignments: [
                        Assignment(
                            role: .rn,
                            position: 0,
                            staffId: "rn-2",
                            staffName: "RN 2",
                            isAlert: true,
                            alertMessage: "Review sequence"
                        )
                    ]
                )
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSections = model.activeScheduleWeekSections

        #expect(weekSections.count == 1)
        let firstWeek = try #require(weekSections.first)
        #expect(firstWeek.attentionDayCount == 0)
        #expect(firstWeek.alertAssignmentCount == 0)
        #expect(firstWeek.attentionSummary == "0 attention days • 0 unfilled • 0 alerts")
    }

    @Test
    func activeScheduleWeekSectionsProducesExactlyOneSectionForSingleWeekSchedule() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 1,
            days: [
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-05")),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-09"))
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: SavedSchedule(schedule: schedule))
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSections = model.activeScheduleWeekSections

        #expect(weekSections.count == 1)
        let firstWeek = try #require(weekSections.first)
        #expect(firstWeek.title == "Week 1")
        #expect(firstWeek.days.count == 1)
    }

    @Test
    func activeScheduleWeekSectionsIsEmptyWhenNoActiveSchedule() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleWeekSections.isEmpty == true)
    }

    @Test
    func scheduleGridScaffoldBuildsCanonicalRowsFromConstraintsInStableRoleOrder() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-06"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2"),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-07"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN 3"),
                        Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT 2")
                    ]
                )
            ]
        )
        let settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
            generationWeekCount: 1,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 2, pctCount: 2),
                SchedulingTestFixtures.makeDayConstraint(weekday: .tuesday, rnCount: 2, pctCount: 2)
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(
                settings: settings,
                generatedSchedule: SavedSchedule(schedule: schedule)
            )
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSection = try #require(model.activeScheduleWeekSections.first)
        let scaffold = model.scheduleGridScaffold(for: weekSection)

        #expect(scaffold.rows.map(\.id) == ["rn-0", "rn-1", "separator-rn-pct", "pct-0", "pct-1"])
    }

    @Test
    func scheduleGridScaffoldKeepsPCTRowIdentityWhenRNSlotIsMissingOnADay() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-06"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment(role: .rn, position: 1, staffId: "rn-2", staffName: "RN 2"),
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT Monday")
                    ]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-07"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-3", staffName: "RN Tuesday"),
                        Assignment(role: .pct, position: 0, staffId: "pct-2", staffName: "PCT Tuesday")
                    ]
                )
            ]
        )
        let settings = WorkspaceSettings(
            generationStartDate: SchedulingTestFixtures.date("2026-04-06"),
            generationWeekCount: 1,
            dailyConstraints: [
                SchedulingTestFixtures.makeDayConstraint(weekday: .monday, rnCount: 2, pctCount: 1),
                SchedulingTestFixtures.makeDayConstraint(weekday: .tuesday, rnCount: 2, pctCount: 1)
            ]
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(
                settings: settings,
                generatedSchedule: SavedSchedule(schedule: schedule)
            )
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let weekSection = try #require(model.activeScheduleWeekSections.first)
        let scaffold = model.scheduleGridScaffold(for: weekSection)
        let tuesday = try #require(weekSection.days.first(where: { $0.dateISO == "2026-04-07" }))
        let rn2Row = try #require(scaffold.rows.first(where: { $0.id == "rn-1" }))
        let pct1Row = try #require(scaffold.rows.first(where: { $0.id == "pct-0" }))

        #expect(scaffold.assignment(for: tuesday, row: rn2Row) == nil)
        #expect(scaffold.assignment(for: tuesday, row: pct1Row)?.staffDisplayName == "PCT Tuesday")
    }

    @Test
    func activeScheduleDaysIsEmptyWhenNoActiveSchedule() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleDays.isEmpty == true)
    }

    @Test
    func activeScheduleMetadataUsesActiveSourceAndScheduleSpan() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 2,
                days: []
            )
        )
        let manualSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-08"),
                weeks: 1,
                days: []
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(
                generatedSchedule: generatedSchedule,
                manualSchedule: manualSchedule
            )
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let metadata = model.activeScheduleMetadata

        #expect(metadata?.source == .manual)
        #expect(metadata?.scheduleStartDateISO == "2026-04-08")
        #expect(metadata?.scheduleWeekCount == 1)
        #expect(metadata?.scheduleSpanDays == 7)
    }

    @Test
    func activeScheduleMetadataIsNilWhenNoActiveScheduleExists() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleMetadata == nil)
    }

    @Test
    func activeScheduleOverviewSummarizesTopLevelInspectionMetadataAndTotals() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 2,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-06"),
                        assignments: [
                            Assignment.unfilled(role: .rn, position: 0),
                            Assignment(
                                role: .pct,
                                position: 0,
                                staffId: "pct-2",
                                staffName: "PCT 2",
                                isAlert: true,
                                alertMessage: "Review handoff"
                            )
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-07"),
                        isClosed: true,
                        assignments: []
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-05")
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: generatedSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let overview = model.activeScheduleOverview

        #expect(overview?.sourceLabel == "Generated")
        #expect(overview?.dateRangeLabel == "2026-04-05 to 2026-04-07")
        #expect(overview?.savedStateLabel == "Generated schedule • Saved 2026-04-05")
        #expect(overview?.attentionWeekSummaryLabel == "1 of 2 weeks need attention")
        #expect(overview?.staffingProgressLabel == "1 of 2 open days fully staffed")
        #expect(overview?.assignmentFillProgressLabel == "3 of 4 assignments filled")
        #expect(overview?.scheduleSpanLabel == "2 week(s) • 14 day(s)")
        #expect(overview?.dayBreakdownLabel == "2 open • 1 closed • 1 fully staffed")
        #expect(overview?.attentionSummaryLabel == "1 attention day • 1 unfilled • 1 alert")
        #expect(overview?.assignmentSummaryLabel == "4 assignments • 3 filled")
        #expect(overview?.hasAttentionItems == true)
    }

    @Test
    func activeScheduleOverviewReportsWhenNoWeeksNeedAttention() {
        let manualSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-12"),
                weeks: 2,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-12"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-19"),
                        assignments: [
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-20")
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(manualSchedule: manualSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let overview = model.activeScheduleOverview

        #expect(overview?.savedStateLabel == "Manual schedule • Saved 2026-04-20")
        #expect(overview?.attentionWeekSummaryLabel == "All 2 weeks clear")
        #expect(overview?.staffingProgressLabel == "2 of 2 open days fully staffed")
        #expect(overview?.assignmentFillProgressLabel == "2 of 2 assignments filled")
        #expect(overview?.hasAttentionItems == false)
    }

    @Test
    func activeScheduleOverviewIsNilWhenNoActiveScheduleExists() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleOverview == nil)
    }

    @Test
    func activeScheduleAttentionItemsListOnlyProblemDaysInDateOrder() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-06"),
                        assignments: [
                            Assignment.unfilled(role: .rn, position: 0),
                            Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-07"),
                        assignments: [
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-2",
                                staffName: "RN 2",
                                isAlert: true,
                                alertMessage: "Review handoff"
                            )
                        ]
                    )
                ]
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: generatedSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let attentionItems = model.activeScheduleAttentionItems

        #expect(attentionItems.map(\.dateISO) == ["2026-04-06", "2026-04-07"])
        #expect(attentionItems[0].summaryLabel == "1 filled • 1 unfilled")
        #expect(attentionItems[0].attentionLabels == ["1 unfilled"])
        #expect(attentionItems[1].summaryLabel == "1 filled • Fully staffed")
        #expect(attentionItems[1].attentionLabels == ["1 alert"])
    }

    @Test
    func activeScheduleAttentionItemsAreEmptyWhenNoProblemDaysExist() {
        let manualSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-12"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-12"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                        ]
                    )
                ]
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(manualSchedule: manualSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        #expect(model.activeScheduleAttentionItems.isEmpty)
    }

    @Test
    func focusScheduleDaySelectsExistingDayWithoutPersistingScheduleMutation() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-06"),
                        assignments: [Assignment.unfilled(role: .pct, position: 0)]
                    )
                ]
            )
        )
        let repository = InMemoryAppRepository()
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: repository,
            workspaceState: WorkspaceState(generatedSchedule: generatedSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        let didFocus = model.focusScheduleDay(on: SchedulingTestFixtures.date("2026-04-06"))

        #expect(didFocus == true)
        #expect(model.focusedScheduleDayID == "2026-04-06")
        #expect(repository.workspaceSaveCallCount == 0)
        #expect(repository.generatedSaveCallCount == 0)
        #expect(repository.manualSaveCallCount == 0)
    }

    @Test
    func focusScheduleDayRejectsMissingDateAndKeepsCurrentFocus() {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")]
                    )
                ]
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(),
            workspaceState: WorkspaceState(generatedSchedule: generatedSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        #expect(model.focusScheduleDay(on: SchedulingTestFixtures.date("2026-04-05")) == true)
        let didFocusMissingDay = model.focusScheduleDay(on: SchedulingTestFixtures.date("2026-04-09"))

        #expect(didFocusMissingDay == false)
        #expect(model.focusedScheduleDayID == "2026-04-05")
    }

    @Test
    func focusScheduleDayClearsWhenSchedulesAreRemoved() throws {
        let generatedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-05"),
                        assignments: [Assignment.unfilled(role: .rn, position: 0)]
                    )
                ]
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(
            repository: InMemoryAppRepository(
                initialState: WorkspaceState(generatedSchedule: generatedSchedule)
            ),
            workspaceState: WorkspaceState(generatedSchedule: generatedSchedule)
        )
        let model = StaffSchedulerAppModel(coordinator: coordinator)
        try model.hydrate()
        #expect(model.focusScheduleDay(on: SchedulingTestFixtures.date("2026-04-05")) == true)

        try model.clearSchedules()

        #expect(model.focusedScheduleDayID == nil)
    }

    @Test
    func exportActiveScheduleUsesTheActiveManualScheduleAndSortsRowsDeterministically() throws {
        let generatedSchedule = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(
                startISO: "2026-04-08",
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-10"),
                        assignments: [
                            Assignment(
                                role: .pct,
                                position: 1,
                                staffId: "pct-2",
                                staffName: "PCT 2",
                                hours: 8.5
                            ),
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-2",
                                staffName: "RN 2",
                                hours: 12,
                                isLocked: true
                            )
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-08"),
                        isClosed: true
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-09"),
                        assignments: [
                            Assignment(
                                role: .pct,
                                position: 0,
                                staffId: "pct-1",
                                staffName: "PCT 1",
                                hours: 8
                            ),
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-1",
                                staffName: "RN 1",
                                hours: 12,
                                isAlert: true,
                                alertMessage: "Manual, review"
                            )
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-11")
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(),
                workspaceState: WorkspaceState(
                    generatedSchedule: generatedSchedule,
                    manualSchedule: manualSchedule
                )
            )
        )

        let payload = try model.exportActiveSchedule()

        #expect(model.activeScheduleSource == .manual)
        #expect(payload.fileName == "staff-schedule-manual-2026-04-08.csv")
        #expect(csvLines(payload.csvText) == [
            "schedule_source,saved_at_iso,schedule_start_date_iso,schedule_week_count,day_date_iso,day_weekday,day_state,day_assignment_count,day_unfilled_count,day_alert_count,day_has_coverage_gap,day_has_attention_items,assignment_role,assignment_position,assignment_slot_type,staff_id,staff_name,hours,is_locked,is_alert,alert_message",
            "Manual,2026-04-11,2026-04-08,1,2026-04-08,Wed,Closed,0,0,0,false,false,,,,,,,,,",
            "Manual,2026-04-11,2026-04-08,1,2026-04-09,Thu,Open,2,0,1,false,true,RN,1,standard,rn-1,RN 1,12,false,true,\"Manual, review\"",
            "Manual,2026-04-11,2026-04-08,1,2026-04-09,Thu,Open,2,0,1,false,true,PCT,1,standard,pct-1,PCT 1,8,false,false,",
            "Manual,2026-04-11,2026-04-08,1,2026-04-10,Fri,Open,2,0,0,false,false,RN,1,standard,rn-2,RN 2,12,true,false,",
            "Manual,2026-04-11,2026-04-08,1,2026-04-10,Fri,Open,2,0,0,false,false,PCT,2,standard,pct-2,PCT 2,8.5,false,false,"
        ])
    }

    @Test
    func exportActiveScheduleThrowsWhenNoActiveScheduleExists() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        do {
            _ = try model.exportActiveSchedule()
            #expect(Bool(false))
        } catch let error as ActiveScheduleExportError {
            #expect(error == .noActiveSchedule)
        } catch {
            #expect(Bool(false))
        }
    }

    @Test
    func exportHumanReadableActiveScheduleGroupsWeeksAndSortsDaysAndAssignments() throws {
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(
                startISO: "2026-04-01",
                weeks: 2,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-09"),
                        assignments: [
                            Assignment(
                                role: .pct,
                                position: 1,
                                staffId: "pct-2",
                                staffName: "PCT 2",
                                hours: 8.5
                            ),
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-2",
                                staffName: "RN 2",
                                hours: 12,
                                isLocked: true,
                                isAlert: true,
                                alertMessage: "Manual, review"
                            )
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-02")
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-08"),
                        isClosed: true
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(
                                role: .pct,
                                position: 0,
                                staffId: "pct-1",
                                staffName: "PCT 1",
                                hours: 8
                            ),
                            Assignment(
                                role: .rn,
                                position: 0,
                                staffId: "rn-1",
                                staffName: "RN 1",
                                hours: 12
                            )
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-11")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "RN 2", role: .rn),
                SchedulingTestFixtures.makeStaff(id: "pct-2", name: "PCT 2", role: .pct)
            ],
            manualSchedule: manualSchedule
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(initialState: initialState),
                workspaceState: initialState
            )
        )

        let payload = try model.exportHumanReadableActiveSchedule()

        #expect(model.activeScheduleSource == .manual)
        #expect(payload.fileName == "staff-schedule-manual-2026-04-01.txt")
        #expect(scheduleLines(payload.text) == [
            "Schedule Source|Manual",
            "Saved|2026-04-11",
            "Range|2026-04-01 to 2026-04-09",
            "Weeks|2",
            "",
            "Staff|2026-04-01|2026-04-02|2026-04-08|2026-04-09",
            "PCT 1|1|||",
            "PCT 2||||2",
            "RN 1|1|||",
            "RN 2||||1"
        ])
    }

    @Test
    func exportHumanReadableActiveScheduleUsesPeopleGridOrderingAndMarkersForExcelPaste() throws {
        let manualSchedule = SavedSchedule(
            schedule: makeSchedule(
                startISO: "2026-04-01",
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 1, staffId: "rn-a", staffName: "RN A"),
                            Assignment(role: .pct, position: 0, staffId: "pct-a", staffName: "PCT A"),
                            Assignment.unfilled(role: .pct, position: 1)
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-02"),
                        assignments: [
                            Assignment(role: .pct, position: 1, staffId: "pct-b", staffName: "PCT B")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-11")
        )
        let initialState = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(
                    id: "rn-a",
                    name: "RN A",
                    role: .rn,
                    unavailableDates: [SchedulingTestFixtures.date("2026-04-02")]
                ),
                SchedulingTestFixtures.makeStaff(id: "pct-a", name: "PCT A", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-b", name: "PCT B", role: .pct)
            ],
            manualSchedule: manualSchedule
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(initialState: initialState),
                workspaceState: initialState
            )
        )

        let payload = try model.exportHumanReadableActiveSchedule()

        #expect(scheduleLines(payload.text) == [
            "Schedule Source|Manual",
            "Saved|2026-04-11",
            "Range|2026-04-01 to 2026-04-02",
            "Weeks|1",
            "",
            "Staff|2026-04-01*|2026-04-02",
            "PCT A|1|",
            "PCT B||2",
            "RN A|2|RO"
        ])
    }

    @Test
    func exportHumanReadableActiveScheduleThrowsWhenNoActiveScheduleExists() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        do {
            _ = try model.exportHumanReadableActiveSchedule()
            #expect(Bool(false))
        } catch let error as ActiveScheduleExportError {
            #expect(error == .noActiveSchedule)
        } catch {
            #expect(Bool(false))
        }
    }

    private func hydrateForMutation(_ model: StaffSchedulerAppModel) {
        do {
            try model.hydrate()
        } catch {
            Issue.record("Expected workspace hydration to succeed before mutation: \(error)")
        }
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

    @Test
    func updateGenerationStartDatePreservesSelectedLocalCalendarDay() throws {
        let localCalendar = Calendar.autoupdatingCurrent
        let localSelection = try #require(
            localCalendar.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 0, minute: 30))
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        try model.hydrate()
        try model.updateGenerationStartDate(localSelection)

        #expect(DateMath.formatISODate(model.generationStartDate) == "2026-06-01")
        #expect(DateMath.formatISODate(model.workspaceState.settings.generationStartDate) == "2026-06-01")
    }

    @Test
    func activeSchedulePersonGridSuppressesSundayDateColumns() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 1,
            days: [
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-05"), assignments: []),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-06"), assignments: []),
                DaySchedule(date: SchedulingTestFixtures.date("2026-04-07"), assignments: [])
            ]
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(),
                workspaceState: WorkspaceState(
                    staff: [SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)],
                    generatedSchedule: SavedSchedule(schedule: schedule)
                )
            )
        )

        let grid = try #require(model.activeSchedulePersonGrid)
        #expect(grid.dates.map(\.dateISO) == ["2026-04-06", "2026-04-07"])
    }

    @Test
    func exportPayloadsSuppressSundayRowsAndColumns() throws {
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-05"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-05"),
                    assignments: [Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")]
                ),
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-06"),
                    assignments: [Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")]
                )
            ]
        )
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(
                repository: InMemoryAppRepository(),
                workspaceState: WorkspaceState(
                    staff: [SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)],
                    manualSchedule: SavedSchedule(schedule: schedule, savedAt: SchedulingTestFixtures.date("2026-04-06"))
                )
            )
        )

        let csvPayload = try model.exportActiveSchedule()
        let csvLines = csvLines(csvPayload.csvText)
        #expect(csvLines.contains(where: { $0.contains(",Sunday,") }) == false)
        #expect(csvPayload.csvText.contains("2026-04-06") == true)

        let humanReadable = try model.exportHumanReadableActiveSchedule()
        let humanReadableLines = scheduleLines(humanReadable.text)
        let gridHeader = try #require(humanReadableLines.first(where: { $0.hasPrefix("Staff|") }))
        #expect(gridHeader.contains("2026-04-05") == false)
        #expect(humanReadable.text.contains("2026-04-06") == true)
    }

    private func makeSchedule(startISO: String, days: [DaySchedule]) -> ScheduleBlock {
        makeSchedule(startISO: startISO, weeks: 1, days: days)
    }

    private func makeSchedule(startISO: String, weeks: Int, days: [DaySchedule]) -> ScheduleBlock {
        ScheduleBlock(
            startDate: SchedulingTestFixtures.date(startISO),
            weeks: weeks,
            days: days
        )
    }

    private func csvLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    private func scheduleLines(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }
}

private final class InMemoryAppRepository: AppRepository {
    private(set) var state: WorkspaceState
    private var loadErrors: [Error]
    private(set) var workspaceSaveCallCount = 0
    private(set) var generatedSaveCallCount = 0
    private(set) var manualSaveCallCount = 0
    private(set) var clearCallCount = 0
    private(set) var clearWorkspaceStateCallCount = 0

    init(
        initialState: WorkspaceState = .empty,
        loadError: Error? = nil,
        loadErrors: [Error] = []
    ) {
        self.state = initialState
        self.loadErrors = loadErrors
        if let loadError {
            self.loadErrors.append(loadError)
        }
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        if loadErrors.isEmpty == false {
            throw loadErrors.removeFirst()
        }

        return state
    }

    func saveWorkspaceState(_ state: WorkspaceState) throws {
        workspaceSaveCallCount += 1
        self.state = state
    }

    func saveGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        generatedSaveCallCount += 1
        state.applyGeneratedSchedule(schedule, savedAt: savedAt)
    }

    func saveManualSchedule(_ schedule: ScheduleBlock, savedAt: Date) throws {
        manualSaveCallCount += 1
        state.applyManualSchedule(schedule, savedAt: savedAt)
    }

    func clearSchedules() throws {
        clearCallCount += 1
        state.clearSchedules()
    }

    func clearWorkspaceState() throws {
        clearWorkspaceStateCallCount += 1
        state = .empty
    }
}
#endif
