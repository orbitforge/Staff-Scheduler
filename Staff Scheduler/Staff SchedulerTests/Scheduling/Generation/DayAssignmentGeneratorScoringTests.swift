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

    @Test
    func selectBestCandidateAvoidsCloseThenOpenWhenAlternativeEligible() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-closed-yesterday",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "pct-closed-yesterday", name: "Closed", role: .pct),
                SchedulingTestFixtures.makeStaff(id: "pct-rested", name: "Rested", role: .pct)
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday,
                runningStats: stats
            ),
            scoringContext: CandidateScoringContext(
                date: SchedulingTestFixtures.date("2026-04-01"),
                scheduleStartDate: scheduleStartDate,
                runningStats: stats
            )
        )

        #expect(selected?.id == "pct-rested")
    }

    @Test
    func selectBestCandidateStillFillsWhenPriorCloserIsOnlyEligibleOpener() {
        var stats = RunningScheduleStats()
        stats.recordAssignment(
            staffID: "pct-only-opener",
            date: SchedulingTestFixtures.date("2026-03-31"),
            weekday: .tuesday,
            weekIndex: 0,
            role: .pct,
            position: 2,
            slotType: .closer
        )

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "pct-only-opener", name: "Only", role: .pct, canOpen: true),
                SchedulingTestFixtures.makeStaff(id: "pct-cannot-open", name: "No Open", role: .pct, canOpen: false)
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-01",
                weekday: .wednesday,
                runningStats: stats
            ),
            scoringContext: CandidateScoringContext(
                date: SchedulingTestFixtures.date("2026-04-01"),
                scheduleStartDate: scheduleStartDate,
                runningStats: stats
            )
        )

        #expect(selected?.id == "pct-only-opener")
    }

    @Test
    func selectBestCandidateRespectsOpenCloseQualifications() {
        let opener = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "pct-cannot-open", name: "No Open", role: .pct, canOpen: false),
                SchedulingTestFixtures.makeStaff(id: "pct-can-open", name: "Can Open", role: .pct, canOpen: true)
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 0, slotType: .opener),
            dayContext: SchedulingTestFixtures.makeDayContext(isoDate: "2026-04-01", weekday: .wednesday),
            scoringContext: CandidateScoringContext(
                date: SchedulingTestFixtures.date("2026-04-01"),
                scheduleStartDate: scheduleStartDate,
                runningStats: RunningScheduleStats()
            )
        )

        let closer = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(id: "pct-cannot-close", name: "No Close", role: .pct, canClose: false),
                SchedulingTestFixtures.makeStaff(id: "pct-can-close", name: "Can Close", role: .pct, canClose: true)
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 2, slotType: .closer),
            dayContext: SchedulingTestFixtures.makeDayContext(isoDate: "2026-04-01", weekday: .wednesday),
            scoringContext: CandidateScoringContext(
                date: SchedulingTestFixtures.date("2026-04-01"),
                scheduleStartDate: scheduleStartDate,
                runningStats: RunningScheduleStats()
            )
        )

        #expect(opener?.id == "pct-can-open")
        #expect(closer?.id == "pct-can-close")
    }

    @Test
    func selectBestCandidateUsesExtraShiftPctWhenNonExtraPctIsAtWeeklyCap() {
        var stats = RunningScheduleStats()
        let cappedDates = ["2026-03-29", "2026-03-30", "2026-03-31", "2026-04-01"]
        for date in cappedDates {
            stats.recordAssignment(
                staffID: "pct-capped",
                date: SchedulingTestFixtures.date(date),
                weekday: DateMath.jsWeekday(for: SchedulingTestFixtures.date(date)),
                weekIndex: 0,
                role: .pct,
                position: 1,
                slotType: .standard
            )
        }

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(
                    id: "pct-capped",
                    name: "Capped",
                    role: .pct,
                    preferences: StaffPreferences(wantExtraShifts: false)
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "pct-extra",
                    name: "Extra",
                    role: .pct,
                    preferences: StaffPreferences(wantExtraShifts: true)
                )
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 1, slotType: .standard),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-02",
                weekday: .thursday,
                weekIndex: 0,
                runningStats: stats
            ),
            scoringContext: CandidateScoringContext(
                date: SchedulingTestFixtures.date("2026-04-02"),
                scheduleStartDate: scheduleStartDate,
                runningStats: stats
            )
        )

        #expect(selected?.id == "pct-extra")
    }

    @Test
    func selectBestCandidateDoesNotUseConstrainedSaturdayWhenWeeklyHardCapReached() {
        let saturday = SchedulingTestFixtures.date("2026-04-04")
        var stats = RunningScheduleStats()

        for date in ["2026-03-29", "2026-03-30", "2026-04-01", "2026-04-03"] {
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

        let selected = generator.selectBestCandidate(
            from: [
                SchedulingTestFixtures.makeStaff(
                    id: "pct-constrained",
                    name: "Constrained",
                    role: .pct,
                    blockedDays: [.sunday, .tuesday, .thursday],
                    requestedDaysOn: [RequestedDayOn(date: saturday, shiftPreference: .any)],
                    preferences: StaffPreferences(wantExtraShifts: false)
                ),
                SchedulingTestFixtures.makeStaff(
                    id: "pct-flexible",
                    name: "Flexible",
                    role: .pct
                )
            ],
            shift: SchedulingTestFixtures.makeShift(role: .pct, position: 1, slotType: .standard),
            dayContext: SchedulingTestFixtures.makeDayContext(
                isoDate: "2026-04-04",
                weekday: .saturday,
                weekIndex: 0,
                runningStats: stats
            ),
            scoringContext: CandidateScoringContext(
                date: saturday,
                scheduleStartDate: scheduleStartDate,
                runningStats: stats
            )
        )

        #expect(selected?.id == "pct-flexible")
    }
}
#endif
