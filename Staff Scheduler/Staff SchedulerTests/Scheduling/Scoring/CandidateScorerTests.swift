#if canImport(Testing)
import Foundation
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
    func rnWeeklyTargetPenaltyAppliesAboveThreeShifts() {
        var stats = RunningScheduleStats()
        for (offset, weekday) in [(0, Weekday.sunday), (1, .monday), (2, .tuesday), (3, .wednesday)] {
            stats.recordAssignment(
                staffID: "rn-over",
                date: SchedulingTestFixtures.date("2026-03-29").addingTimeInterval(TimeInterval(offset * 86_400)),
                weekday: weekday,
                weekIndex: 0
            )
        }

        stats.recordAssignment(
            staffID: "rn-target",
            date: SchedulingTestFixtures.date("2026-03-29"),
            weekday: .sunday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-target",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-target",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-02"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-over", name: "Over"), shift: SchedulingTestFixtures.makeShift()),
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-target", name: "Target"), shift: SchedulingTestFixtures.makeShift())
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-target", "rn-over"])
    }

    @Test
    func pctTargetThreeDayPreferenceBeatsMetDefaultTarget() {
        var stats = RunningScheduleStats()
        for (staffID, dates) in [
            ("pct-default", ["2026-03-29", "2026-03-30", "2026-03-31"]),
            ("pct-three-day", ["2026-03-29", "2026-03-30"])
        ] {
            for date in dates {
                stats.recordAssignment(
                    staffID: staffID,
                    date: SchedulingTestFixtures.date(date),
                    weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                    weekIndex: 0
                )
            }
        }

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-default",
                        name: "Default",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-three-day",
                        name: "Three Day",
                        role: .pct,
                        preferences: StaffPreferences(preferThreeDays: true)
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-three-day", "pct-default"])
    }

    @Test
    func pctAtTargetWithoutExtraIsStronglyPenalizedInScoring() {
        var stats = RunningScheduleStats()
        for date in ["2026-03-29", "2026-03-30", "2026-03-31", "2026-04-01"] {
            stats.recordAssignment(
                staffID: "pct-capped",
                date: SchedulingTestFixtures.date(date),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                weekIndex: 0
            )
        }

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-02"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-capped",
                        name: "Capped",
                        role: .pct,
                        preferences: StaffPreferences(wantExtraShifts: false)
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-needs-shifts",
                        name: "Needs",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-needs-shifts", "pct-capped"])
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
    func fridayCountAwarenessPrefersLowerFridayLoadAfterRequestsAreSatisfied() {
        let friday = SchedulingTestFixtures.date("2026-04-03")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "rn-requested",
            date: SchedulingTestFixtures.date("2026-03-20"),
            weekday: .friday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-requested",
            date: SchedulingTestFixtures.date("2026-03-27"),
            weekday: .friday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-requested",
            date: SchedulingTestFixtures.date("2026-04-03"),
            weekday: .friday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-light-friday",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-heavy-friday",
            date: SchedulingTestFixtures.date("2026-04-03"),
            weekday: .friday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: friday,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "rn-requested",
                        name: "Requested",
                        requestedDaysOn: [RequestedDayOn(date: friday, shiftPreference: .any)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .rn)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "rn-light-friday", name: "Light Friday"),
                    shift: SchedulingTestFixtures.makeShift(role: .rn)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "rn-heavy-friday", name: "Heavy Friday"),
                    shift: SchedulingTestFixtures.makeShift(role: .rn)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-requested", "rn-light-friday", "rn-heavy-friday"])
    }

    @Test
    func pctFridayCountAwarenessPrefersLowerFridayLoadAfterRequestsAreSatisfied() {
        let friday = SchedulingTestFixtures.date("2026-04-03")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "pct-heavy-friday",
            date: SchedulingTestFixtures.date("2026-03-27"),
            weekday: .friday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: friday,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-heavy-friday", name: "Heavy Friday", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-light-friday", name: "Light Friday", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-light-friday", "pct-heavy-friday"])
    }

    @Test
    func pctOpenerPrioritizesHistoricalTotalsBeforeWeeklyBalance() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "pct-weekly-heavy-opener",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .opener
        )

        stats.recordAssignment(
            staffID: "pct-weekly-light-opener",
            date: SchedulingTestFixtures.date("2026-03-23"),
            weekday: .monday,
            weekIndex: -1,
            role: .pct,
            position: 0,
            slotType: .opener
        )
        stats.recordAssignment(
            staffID: "pct-weekly-light-opener",
            date: SchedulingTestFixtures.date("2026-03-24"),
            weekday: .tuesday,
            weekIndex: -1,
            role: .pct,
            position: 0,
            slotType: .opener
        )

        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-weekly-heavy-opener", name: "Weekly Heavy", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-weekly-light-opener", name: "Weekly Light", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-weekly-heavy-opener", "pct-weekly-light-opener"])
    }

    @Test
    func pctCloserPrioritizesHistoricalTotalsBeforeWeeklyBalance() {
        let date = SchedulingTestFixtures.date("2026-04-02")
        var stats = RunningScheduleStats()

        stats.recordAssignment(
            staffID: "pct-weekly-heavy-closer",
            date: SchedulingTestFixtures.date("2026-04-01"),
            weekday: .wednesday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .closer
        )

        stats.recordAssignment(
            staffID: "pct-weekly-light-closer",
            date: SchedulingTestFixtures.date("2026-03-25"),
            weekday: .wednesday,
            weekIndex: -1,
            role: .pct,
            position: 0,
            slotType: .closer
        )
        stats.recordAssignment(
            staffID: "pct-weekly-light-closer",
            date: SchedulingTestFixtures.date("2026-03-26"),
            weekday: .thursday,
            weekIndex: -1,
            role: .pct,
            position: 0,
            slotType: .closer
        )

        let context = CandidateScoringContext(
            date: date,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-weekly-heavy-closer", name: "Weekly Heavy", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, slotType: .closer)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-weekly-light-closer", name: "Weekly Light", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, slotType: .closer)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-weekly-heavy-closer", "pct-weekly-light-closer"])
    }

    @Test
    func saturdayCountCanOutweighWeeklyCountOnSaturday() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-a",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-a",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-b",
            date: SchedulingTestFixtures.date("2026-04-04"),
            weekday: .saturday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-11"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-a", name: "A"), shift: SchedulingTestFixtures.makeShift()),
                ScoringCandidate(staff: SchedulingTestFixtures.makeStaff(id: "rn-b", name: "B"), shift: SchedulingTestFixtures.makeShift())
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["rn-a", "rn-b"])
    }

    @Test
    func saturdayAssignmentPrefersStaffWhoDidNotAlreadyWorkMondayWhenPossible() {
        let saturday = SchedulingTestFixtures.date("2026-04-04")
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-worked-monday",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: saturday,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-worked-monday",
                        name: "Worked Monday",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-monday-off",
                        name: "Monday Off",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-monday-off", "pct-worked-monday"])
    }

    @Test
    func saturdayAssignmentDoesNotPenalizeExtraShiftStaffForMondaySaturdaySpacing() {
        let saturday = SchedulingTestFixtures.date("2026-04-04")
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-extra",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "pct-standard",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )

        let context = CandidateScoringContext(
            date: saturday,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-extra",
                        name: "Extra",
                        role: .pct,
                        preferences: StaffPreferences(wantExtraShifts: true)
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-standard",
                        name: "Standard",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-extra", "pct-standard"])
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
    func requestedDayToWorkOutranksLowerWeeklyCount() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "rn-no-request",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0
        )
        stats.recordAssignment(
            staffID: "rn-no-request",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0
        )

        stats.recordAssignment(
            staffID: "rn-requested",
            date: SchedulingTestFixtures.date("2026-03-29"),
            weekday: .sunday,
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

    @Test
    func pctOpenerPrefersLowerWeeklyOpenerCount() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-heavy-opener",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .opener
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-heavy-opener", name: "Heavy", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-light-opener", name: "Light", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-light-opener", "pct-heavy-opener"])
    }

    @Test
    func pctCloserPrefersLowerWeeklyCloserCount() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-heavy-closer",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-02"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-heavy-closer", name: "Heavy", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 2, slotType: .closer)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-light-closer", name: "Light", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 2, slotType: .closer)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-light-closer", "pct-heavy-closer"])
    }

    @Test
    func pctOpenerPenalizesPriorDayCloserWhenAlternativeExists() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-fatigued",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-fatigued", name: "Fatigued", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-rested", name: "Rested", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-rested", "pct-fatigued"])
    }

    @Test
    func pctOpenerWeeklyFairnessOutranksCloseThenOpenFatigue() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-rested-heavy",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .opener
        )
        stats.recordAssignment(
            staffID: "pct-fatigued-light",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )

        let context = CandidateScoringContext(
            date: SchedulingTestFixtures.date("2026-04-01"),
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-rested-heavy", name: "Rested Heavy", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(id: "pct-fatigued-light", name: "Fatigued Light", role: .pct),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-fatigued-light", "pct-rested-heavy"])
    }

    @Test
    func pctOpenerFairnessCanOutrankGenericRequestedDayPreference() {
        let date = SchedulingTestFixtures.date("2026-04-01")
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-requested-heavy",
            date: SchedulingTestFixtures.date("2026-03-30"),
            weekday: .monday,
            weekIndex: 0,
            role: .pct,
            position: 0,
            slotType: .opener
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
                        id: "pct-requested-heavy",
                        name: "Requested Heavy",
                        role: .pct,
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-light",
                        name: "Light",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-light", "pct-requested-heavy"])
    }

    @Test
    func pctCloserFairnessCanOutrankGenericRequestedDayPreference() {
        let date = SchedulingTestFixtures.date("2026-04-02")
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-requested-heavy",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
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
                        id: "pct-requested-heavy",
                        name: "Requested Heavy",
                        role: .pct,
                        requestedDaysOn: [RequestedDayOn(date: date, shiftPreference: .any)]
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 2, slotType: .closer)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-light",
                        name: "Light",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 2, slotType: .closer)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id) == ["pct-light", "pct-requested-heavy"])
    }

    @Test
    func pctConstrainedWeeklyTargetCompletionOutranksSaturdaySoftness() {
        let saturday = SchedulingTestFixtures.date("2026-04-04")
        var stats = RunningScheduleStats()

        for date in ["2026-03-30", "2026-04-01", "2026-04-03"] {
            stats.recordAssignment(
                staffID: "pct-constrained",
                date: SchedulingTestFixtures.date(date),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                weekIndex: 0,
                role: .pct,
                position: 1,
                slotType: .standard
            )
        }

        stats.recordAssignment(
            staffID: "pct-flexible",
            date: SchedulingTestFixtures.date("2026-03-28"),
            weekday: .saturday,
            weekIndex: 0,
            role: .pct,
            position: 1,
            slotType: .standard
        )

        let context = CandidateScoringContext(
            date: saturday,
            scheduleStartDate: scheduleStartDate,
            runningStats: stats
        )

        let ranked = scorer.rank(
            [
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-flexible",
                        name: "Flexible",
                        role: .pct
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 1, slotType: .standard)
                ),
                ScoringCandidate(
                    staff: SchedulingTestFixtures.makeStaff(
                        id: "pct-constrained",
                        name: "Constrained",
                        role: .pct,
                        blockedDays: [.sunday, .tuesday, .thursday]
                    ),
                    shift: SchedulingTestFixtures.makeShift(role: .pct, position: 1, slotType: .standard)
                )
            ],
            context: context
        )

        #expect(ranked.map(\.staff.id).first == "pct-constrained")
    }
}
#endif
