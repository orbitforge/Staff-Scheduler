#if canImport(Testing)
import Testing
@testable import Staff_Scheduler

struct CandidateScorerTests {
    private let scorer = CandidateScorer()
    private let scheduleStartDate = SchedulingTestFixtures.date("2026-03-29")

    @Test
    func weeklyCountPressurePrefersLowerWeeklyCount() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-heavy",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-heavy",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-heavy", name: "Heavy"), shift: SchedulingTestFixtures.makeShift()),
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-light", name: "Light"), shift: SchedulingTestFixtures.makeShift())
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-light", "rn-heavy"])
    }

    @Test
    func saturdayCountAwarenessAppliesOnSaturdayOnly() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-a",
            date: SchedulingTestFixtures.date("2026-04-04"),
            weekday: .saturday,
            weekIndex: 0
        )

        let saturdayContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-11"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let mondayContext = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-06"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let candidates = [
            ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-a", name: "A"), shift: SchedulingTestFixtures.makeShift()),
            ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-b", name: "B"), shift: SchedulingTestFixtures.makeShift())
        ]

        let saturdayRanked = scorer.rank(candidates, context: saturdayContext)
        let mondayRanked = scorer.rank(candidates, context: mondayContext)

        #expect(saturdayRanked.map(\.staff.id) == ["rn-b", "rn-a"])
        #expect(mondayRanked.map(\.staff.id) == ["rn-a", "rn-b"])
    }

    @Test
    func deterministicTieBreakUsesStaffIDWhenScoresMatch() {
        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-2", name: "Zulu"), shift: SchedulingTestFixtures.makeShift(position: 0)),
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-1", name: "Alpha"), shift: SchedulingTestFixtures.makeShift(position: 0))
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-1", "rn-2"])
    }

    @Test
    func requestedDayToWorkPrefersMatchingRequestOverNoRequest() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-no-request",
                        name: "No Request"
                    ),
                    shift: SchedulingTestFixtures.makeShift()
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-requested",
                        name: "Requested",
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
                    ),
                    shift: SchedulingTestFixtures.makeShift()
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-requested", "rn-no-request"])
    }

    @Test
    func requestedDayToWorkPrefersMatchingSlotPreference() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-open-request",
                        name: "Open Request",
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .open)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-close-request",
                        name: "Close Request",
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .close)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-open-request", "rn-close-request"])
    }

    @Test
    func requestedDayToWorkNonMatchingSlotFallsBackToCurrentTieBreakers() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: RunningScheduleStats()
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-no-request",
                        name: "Alpha"
                    ),
                    shift: SchedulingTestFixtures.makeShift(slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-close-request",
                        name: "Zulu",
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .close)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-close-request", "rn-no-request"])
    }

    @Test
    func consecutiveDayPressurePrefersShorterPriorStreakWhenHigherRanksTie() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "rn-streak",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-streak",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-rested",
            date: SchedulingTestFixtures.date("2026-03-29"),
            weekday: .sunday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-rested",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "rn-streak", name: "Streak"),
                    shift: SchedulingTestFixtures.makeShift()
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "rn-rested", name: "Rested"),
                    shift: SchedulingTestFixtures.makeShift()
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-rested", "rn-streak"])
    }

    @Test
    func requestedDayPreferenceOutranksConsecutiveDayPressure() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "rn-requested",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-no-request",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-requested",
                        name: "Requested",
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
                    ),
                    shift: SchedulingTestFixtures.makeShift()
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-no-request",
                        name: "No Request"
                    ),
                    shift: SchedulingTestFixtures.makeShift()
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-requested", "rn-no-request"])
    }
}
#endif
