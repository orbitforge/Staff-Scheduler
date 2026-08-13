#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct ActiveScheduleAnalyticsServiceTests {
    @Test
    func makeAnalyticsReturnsNilWhenWorkspaceHasNoActiveSchedule() {
        let service = ActiveScheduleAnalyticsService()
        let state = WorkspaceState(
            staff: [
                SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
            ],
            settings: WorkspaceSettings(
                generationStartDate: SchedulingTestFixtures.date("2026-04-01"),
                generationWeekCount: 1,
                dailyConstraints: [
                    SchedulingTestFixtures.makeDayConstraint(weekday: .wednesday, rnCount: 1, pctCount: 0)
                ]
            )
        )

        #expect(service.makeAnalytics(workspaceState: state) == nil)
        #expect(service.makeAttentionPanel(workspaceState: state) == nil)
    }

    @Test
    func makeAnalyticsUsesManualScheduleWhenPresentInWorkspaceState() throws {
        let service = ActiveScheduleAnalyticsService()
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

        let analytics = try #require(service.makeAnalytics(workspaceState: state))

        #expect(analytics.totalOpenDays == 1)
        #expect(analytics.filledAssignments == 0)
        #expect(analytics.requiredAssignments == 1)
        #expect(analytics.shortageCount == 1)
        #expect(analytics.alerts.map(\.title) == ["Wed 2026-04-08"])
        #expect(analytics.alerts.first?.labels == ["1 unfilled", "1 assignment gap"])
    }

    @Test
    func makeAttentionPanelProjectsPriorityMetricsAndOrderedAlerts() throws {
        let service = ActiveScheduleAnalyticsService()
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
            generatedSchedule: SavedSchedule(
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
        )

        let panel = try #require(service.makeAttentionPanel(workspaceState: state))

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
}
#endif
