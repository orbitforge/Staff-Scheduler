#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct DayAssignmentGeneratorScoringTests {
    private let generator = DayAssignmentGenerator()
    private let scheduleStartDate = SchedulingTestFixtures.date("2026-03-29")

    @Test
    func rankEligibleCandidatesUsesWeeklyPressureOrdering() {
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "rn-heavy",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = generator.rankEligibleCandidates(
            [
                SchedulingTestFixtures.makeStaff(id: "rn-heavy", name: "Heavy"),
                SchedulingTestFixtures.makeStaff(id: "rn-light", name: "Light")
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            scoringContext: context
        )

        #expect(ranked.map(\.id) == ["rn-light", "rn-heavy"])
    }

    @Test
    func selectBestCandidateUsesWeeklyPressureOrdering() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-heavy",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )

        let scoringContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "rn-heavy", name: "Heavy"),
                SchedulingTestFixtures.makeStaff(id: "rn-light", name: "Light")
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-light")
    }

    @Test
    func selectBestCandidateUsesSaturdayAwarenessOnSaturday() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-a",
            date: SchedulingTestFixtures.date("2026-04-04"),
            weekday: .saturday,
            weekIndex: 0
        )

        let scoringContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-11"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "rn-a", name: "A"),
                SchedulingTestFixtures.makeStaff(id: "rn-b", name: "B")
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-11",
                weekday: .saturday
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-b")
    }

    @Test
    func selectBestCandidateUsesDeterministicTieBreakWhenScoresMatch() {
        let scoringContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "rn-2", name: "Zulu"),
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "Alpha")
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-1")
    }

    @Test
    func selectBestCandidateFiltersIneligibleBeforeScoring() {
        let scoringContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "rn-ineligible", name: "Busy"),
                SchedulingTestFixtures.makeStaff(id: "rn-eligible", name: "Ready")
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday,
                assignedStaffIDs: ["rn-ineligible"]
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-eligible")
    }

    @Test
    func selectBestCandidatePrefersRequestedDayToWork() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let scoringContext = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "rn-no-request", name: "No Request"),
                SchedulingTestFixtures.makeStaff(
                    id: "rn-requested",
                    name: "Requested",
                    requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
                )
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-requested")
    }

    @Test
    func selectBestCandidatePrefersRequestedSlotMatch() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let scoringContext = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(
                    id: "rn-close-request",
                    name: "Close",
                    requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .close)]
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "rn-open-request",
                    name: "Open",
                    requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .open)]
                )
            ],
            shift: SchedulingTestFixtures.makeShift(role: .rn, position: 0, slotType: .opener),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday
            ),
            scoringContext: scoringContext
        )

        #expect(selected?.id == "rn-open-request")
    }
}
#endif
