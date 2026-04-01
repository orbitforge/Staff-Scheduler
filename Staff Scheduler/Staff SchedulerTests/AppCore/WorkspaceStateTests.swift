#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct WorkspaceStateTests {
    @Test
    func initDefaultsToNoSchedules() {
        let state = WorkspaceState()

        #expect(state.generatedSchedule == nil)
        #expect(state.manualSchedule == nil)
        #expect(state.activeSchedule == nil)
        #expect(state.activeScheduleSource == nil)
    }

    @Test
    func activeSchedulePrefersManualScheduleOverGeneratedSchedule() {
        let generated = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-01"),
            savedAt: SchedulingTestFixtures.date("2026-04-03")
        )
        let manual = SavedSchedule(
            schedule: makeSchedule(startISO: "2026-04-08"),
            savedAt: SchedulingTestFixtures.date("2026-04-10")
        )
        let state = WorkspaceState(generatedSchedule: generated, manualSchedule: manual)

        #expect(state.activeSchedule == manual)
        #expect(state.activeScheduleSource == .manual)
    }

    @Test
    func applyGeneratedAndManualScheduleUpdatesStateDeterministically() {
        var state = WorkspaceState.empty
        let generated = makeSchedule(startISO: "2026-04-01")
        let manual = makeSchedule(startISO: "2026-04-08")

        state.applyGeneratedSchedule(generated, savedAt: SchedulingTestFixtures.date("2026-04-03"))
        #expect(state.generatedSchedule?.schedule == generated)
        #expect(state.activeScheduleSource == .generated)

        state.applyManualSchedule(manual, savedAt: SchedulingTestFixtures.date("2026-04-10"))
        #expect(state.manualSchedule?.schedule == manual)
        #expect(state.activeScheduleSource == .manual)

        state.clearSchedules()
        #expect(state == .empty)
    }

    @Test
    func codableRoundTripPreservesGeneratedAndManualSchedules() throws {
        let generatedBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-01"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-01"),
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                    ]
                )
            ]
        )

        let manualBlock = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-08"),
            weeks: 1,
            days: [
                DaySchedule(
                    date: SchedulingTestFixtures.date("2026-04-08"),
                    assignments: [
                        Assignment(role: .pct, position: 0, staffId: "pct-1", staffName: "PCT 1", isLocked: true)
                    ]
                )
            ]
        )

        let state = WorkspaceState(
            generatedSchedule: SavedSchedule(
                schedule: generatedBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-03")
            ),
            manualSchedule: SavedSchedule(
                schedule: manualBlock,
                savedAt: SchedulingTestFixtures.date("2026-04-09")
            )
        )

        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(WorkspaceState.self, from: data)

        #expect(decoded == state)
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
