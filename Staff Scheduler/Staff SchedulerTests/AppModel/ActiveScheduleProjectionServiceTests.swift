#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct ActiveScheduleProjectionServiceTests {
    @Test
    func makeSummaryCountsDatesClosedDaysAndUnfilledAssignments() {
        let service = ActiveScheduleProjectionService()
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
                    assignments: [
                        Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1"),
                        Assignment.unfilled(role: .pct, position: 0)
                    ]
                )
            ]
        )

        let summary = service.makeSummary(schedule: schedule)

        #expect(summary.startDateISO == "2026-04-01")
        #expect(summary.endDateISO == "2026-04-02")
        #expect(summary.totalDays == 2)
        #expect(summary.closedDays == 1)
        #expect(summary.assignmentCount == 2)
        #expect(summary.unfilledCount == 1)
    }

    @Test
    func makeMetadataPreservesActiveSourceAndScheduleSpan() {
        let service = ActiveScheduleProjectionService()
        let schedule = ScheduleBlock(
            startDate: SchedulingTestFixtures.date("2026-04-08"),
            weeks: 2,
            days: []
        )

        let metadata = service.makeMetadata(source: .manual, schedule: schedule)

        #expect(metadata.source == .manual)
        #expect(metadata.scheduleStartDateISO == "2026-04-08")
        #expect(metadata.scheduleWeekCount == 2)
        #expect(metadata.scheduleSpanDays == 14)
    }

    @Test
    func makeOverviewUsesGeneratedSourceSavedStateRangeAndAttentionWording() {
        let service = ActiveScheduleProjectionService()
        let savedSchedule = SavedSchedule(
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

        let overview = service.makeOverview(source: .generated, savedSchedule: savedSchedule)

        #expect(overview.sourceLabel == "Generated")
        #expect(overview.savedStateLabel == "Generated schedule • Saved 2026-04-05")
        #expect(overview.dateRangeLabel == "2026-04-05 to 2026-04-07")
        #expect(overview.scheduleSpanLabel == "2 week(s) • 14 day(s)")
        #expect(overview.attentionWeekSummaryLabel == "1 of 2 weeks need attention")
        #expect(overview.attentionSummaryLabel == "1 attention day • 1 unfilled • 1 alert")
        #expect(overview.assignmentSummaryLabel == "4 assignments • 3 filled")
        #expect(overview.hasAttentionItems == true)
    }

    @Test
    func makeOverviewUsesManualSourceAndClearAttentionWording() {
        let service = ActiveScheduleProjectionService()
        let savedSchedule = SavedSchedule(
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

        let overview = service.makeOverview(source: .manual, savedSchedule: savedSchedule)

        #expect(overview.sourceLabel == "Manual")
        #expect(overview.savedStateLabel == "Manual schedule • Saved 2026-04-20")
        #expect(overview.attentionWeekSummaryLabel == "All 2 weeks clear")
        #expect(overview.attentionSummaryLabel == "0 attention days • 0 unfilled • 0 alerts")
        #expect(overview.hasAttentionItems == false)
    }
}
#endif
