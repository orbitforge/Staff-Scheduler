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
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(manualSchedule: manualSchedule)
        )
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        #expect(model.hasSchedule == false)

        try model.hydrate()

        #expect(model.hasSchedule == true)
        #expect(model.activeScheduleSource == .manual)
        #expect(model.workspaceState.manualSchedule == manualSchedule)
    }

    @Test
    func generateSchedulePersistsGeneratedScheduleAndUpdatesWorkspace() throws {
        let repository = InMemoryAppRepository()
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(
            coordinator: coordinator,
            generationConfig: .init(
                startDate: SchedulingTestFixtures.date("2026-04-05"),
                weekCount: 1,
                dailyConstraints: [
                    DailyConstraint(
                        weekday: .sunday,
                        shiftConstraints: [
                            ShiftConstraint(role: .rn, count: 1),
                            ShiftConstraint(role: .pct, count: 1)
                        ]
                    )
                ],
                staffPool: [
                    SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn),
                    SchedulingTestFixtures.makeStaff(id: "pct-1", name: "PCT 1", role: .pct)
                ]
            )
        )

        try model.generateSchedule()

        #expect(repository.generatedSaveCallCount == 1)
        #expect(model.activeScheduleSource == .generated)
        #expect(model.hasSchedule == true)
        #expect(model.activeScheduleSummary?.totalDays == 7)
    }

    @Test
    func updateGenerationInputsNormalizesStartDateAndClampsWeekCount() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        let midday = SchedulingTestFixtures.date("2026-04-12").addingTimeInterval(15 * 60 * 60)
        model.updateGenerationStartDate(midday)
        model.updateGenerationWeekCount(0)

        #expect(DateMath.formatISODate(model.generationStartDate) == "2026-04-12")
        #expect(model.generationWeekCount == 1)
    }

    @Test
    func generateScheduleUsesUpdatedGenerationInputs() throws {
        let repository = InMemoryAppRepository()
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        model.updateGenerationStartDate(SchedulingTestFixtures.date("2026-04-12"))
        model.updateGenerationWeekCount(2)

        try model.generateSchedule()

        #expect(repository.generatedSaveCallCount == 1)
        #expect(model.activeScheduleSummary?.totalDays == 14)
        #expect(model.activeScheduleDays.first?.dateISO == "2026-04-12")
    }

    @Test
    func clearSchedulesRemovesActiveSchedule() throws {
        let repository = InMemoryAppRepository(
            initialState: WorkspaceState(
                generatedSchedule: SavedSchedule(schedule: makeSchedule(startISO: "2026-04-01"))
            )
        )
        let coordinator = ScheduleWorkspaceCoordinator(repository: repository)
        let model = StaffSchedulerAppModel(coordinator: coordinator)

        try model.hydrate()
        #expect(model.hasSchedule == true)

        try model.clearSchedules()

        #expect(repository.clearCallCount == 1)
        #expect(model.hasSchedule == false)
        #expect(model.activeScheduleSource == nil)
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
    func activeScheduleWeekSectionsProjectsOrderedWeeksWithStableWeekIndexing() {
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

        #expect(weekSections.count == 2)
        #expect(weekSections[0].title == "Week 1")
        #expect(weekSections[0].weekIndex == 0)
        #expect(weekSections[0].days.map(\.dateISO) == ["2026-04-05", "2026-04-06"])
        #expect(weekSections[1].title == "Week 2")
        #expect(weekSections[1].weekIndex == 1)
        #expect(weekSections[1].days.map(\.dateISO) == ["2026-04-12"])
    }

    @Test
    func activeScheduleWeekSectionsReportsClosedAndUnfilledRollups() {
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

        #expect(weekSections[0].openDayCount == 1)
        #expect(weekSections[0].closedDayCount == 1)
        #expect(weekSections[0].unfilledAssignmentCount == 1)
        #expect(weekSections[1].openDayCount == 1)
        #expect(weekSections[1].closedDayCount == 0)
        #expect(weekSections[1].unfilledAssignmentCount == 1)
    }

    @Test
    func activeScheduleWeekSectionsReportsAttentionRollups() {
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

        #expect(weekSections[0].attentionDayCount == 1)
        #expect(weekSections[0].alertAssignmentCount == 1)
        #expect(weekSections[0].attentionSummary == "1 attention day • 1 unfilled • 1 alert")
        #expect(weekSections[1].attentionDayCount == 1)
        #expect(weekSections[1].alertAssignmentCount == 1)
        #expect(weekSections[1].attentionSummary == "1 attention day • 0 unfilled • 1 alert")
    }

    @Test
    func activeScheduleWeekSectionsProducesExactlyOneSectionForSingleWeekSchedule() {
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
        #expect(weekSections[0].title == "Week 1")
        #expect(weekSections[0].days.count == 2)
    }

    @Test
    func activeScheduleWeekSectionsIsEmptyWhenNoActiveSchedule() {
        let model = StaffSchedulerAppModel(
            coordinator: ScheduleWorkspaceCoordinator(repository: InMemoryAppRepository())
        )

        #expect(model.activeScheduleWeekSections.isEmpty == true)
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

private final class InMemoryAppRepository: AppRepository {
    private var state: WorkspaceState
    private(set) var generatedSaveCallCount = 0
    private(set) var manualSaveCallCount = 0
    private(set) var clearCallCount = 0

    init(initialState: WorkspaceState = .empty) {
        self.state = initialState
    }

    func loadWorkspaceState() throws -> WorkspaceState {
        state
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
}
#endif
