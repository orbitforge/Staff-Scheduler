#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct DayAssignmentGeneratorWeekendSmoothingTests {
    private let generator = DayAssignmentGenerator()
    private let scheduleStartDate = SchedulingTestFixtures.date("2026-03-29")

    @Test
    func saturdayWorkerGetsSundayAndMondayOffWhenLegalImprovementExists() {
        let staffPool = makeStaffPool()
        let schedule = primaryWeekendSchedule()

        let smoothed = generator.applyWeekendSmoothing(in: schedule, staffPool: staffPool)

        #expect(smoothed == primaryExpectedSchedule())
    }

    @Test
    func fallsBackToSaturdayAndSundayOffWhenSundayAndMondayCannotBeAchieved() {
        let staffPool = makeStaffPool(
            canOpen: [
                "pct-b": false,
                "pct-c": false
            ]
        )
        let schedule = fallbackWeekendSchedule()

        let smoothed = generator.applyWeekendSmoothing(in: schedule, staffPool: staffPool)

        #expect(smoothed == fallbackExpectedSchedule())
    }

    @Test
    func noSmoothingMoveIsMadeWhenItWouldViolateConstraints() {
        let staffPool = makeStaffPool(
            blockedDays: [
                "pct-b": [.saturday],
                "pct-c": [.saturday]
            ],
            canOpen: [
                "pct-b": false,
                "pct-c": false
            ]
        )
        let schedule = fallbackWeekendSchedule()

        let smoothed = generator.applyWeekendSmoothing(in: schedule, staffPool: staffPool)

        #expect(smoothed == schedule)
    }

    @Test
    func smoothingIsDeterministicAndIdempotentForStableInputs() {
        let staffPool = makeStaffPool()
        let schedule = primaryWeekendSchedule()

        let firstPass = generator.applyWeekendSmoothing(in: schedule, staffPool: staffPool)
        let secondPass = generator.applyWeekendSmoothing(in: firstPass, staffPool: staffPool)

        #expect(firstPass == secondPass)
    }

    private func makeStaffPool(
        blockedDays: [String: [Weekday]] = [:],
        canOpen: [String: Bool] = [:]
    ) -> [Staff] {
        [
            SchedulingTestFixtures.makeStaff(
                id: "pct-a",
                name: "PCT A",
                role: .pct,
                canOpen: canOpen["pct-a"] ?? true,
                blockedDays: blockedDays["pct-a"] ?? []
            ),
            SchedulingTestFixtures.makeStaff(
                id: "pct-b",
                name: "PCT B",
                role: .pct,
                canOpen: canOpen["pct-b"] ?? true,
                blockedDays: blockedDays["pct-b"] ?? []
            ),
            SchedulingTestFixtures.makeStaff(
                id: "pct-c",
                name: "PCT C",
                role: .pct,
                canOpen: canOpen["pct-c"] ?? true,
                blockedDays: blockedDays["pct-c"] ?? []
            )
        ]
    }

    private func primaryWeekendSchedule() -> ScheduleBlock {
        ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                makeDay("2026-03-29", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-03-30", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-03-31", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-01", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-02", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-03", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-04", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-05", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-06", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-07", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-08", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")])
            ]
        )
    }

    private func fallbackWeekendSchedule() -> ScheduleBlock {
        ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                makeDay("2026-03-29", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-03-30", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-03-31", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-01", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-02", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-03", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-04", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-05", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-06", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A", slotType: .opener)]),
                makeDay("2026-04-07", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-08", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")])
            ]
        )
    }

    private func primaryExpectedSchedule() -> ScheduleBlock {
        ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                makeDay("2026-03-29", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-03-30", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-03-31", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-01", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-02", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-03", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-04", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-05", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-06", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-07", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-08", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")])
            ]
        )
    }

    private func fallbackExpectedSchedule() -> ScheduleBlock {
        ScheduleBlock(
            startDate: scheduleStartDate,
            weeks: 2,
            days: [
                makeDay("2026-03-29", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-03-30", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-03-31", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-01", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-02", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-03", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")]),
                makeDay("2026-04-04", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-05", assignments: [makePctAssignment(staffID: "pct-b", staffName: "PCT B")]),
                makeDay("2026-04-06", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A", slotType: .opener)]),
                makeDay("2026-04-07", assignments: [makePctAssignment(staffID: "pct-a", staffName: "PCT A")]),
                makeDay("2026-04-08", assignments: [makePctAssignment(staffID: "pct-c", staffName: "PCT C")])
            ]
        )
    }

    private func makeDay(_ isoDate: String, assignments: [Assignment] = []) -> DaySchedule {
        DaySchedule(date: SchedulingTestFixtures.date(isoDate), assignments: assignments)
    }

    private func makePctAssignment(
        staffID: String,
        staffName: String,
        slotType: ShiftSlotType = .standard
    ) -> Assignment {
        Assignment(
            role: .pct,
            position: 0,
            slotType: slotType,
            staffId: staffID,
            staffName: staffName
        )
    }
}
#endif
