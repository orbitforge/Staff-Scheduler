#if canImport(Testing)
import Foundation
import Testing
@testable import Staff_Scheduler

struct ActiveScheduleExportServiceTests {
    @Test
    func makeCSVPayloadUsesGeneratedFilenameAndExpectedHeader() {
        let service = ActiveScheduleExportService()
        let savedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-06"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-07"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-08")
        )

        let payload = service.makeCSVPayload(source: .generated, savedSchedule: savedSchedule)

        #expect(payload.fileName == "staff-schedule-generated-2026-04-06.csv")
        #expect(csvLines(payload.csvText).first == "schedule_source,saved_at_iso,schedule_start_date_iso,schedule_week_count,day_date_iso,day_weekday,day_state,day_assignment_count,day_unfilled_count,day_alert_count,day_has_coverage_gap,day_has_attention_items,assignment_role,assignment_position,assignment_slot_type,staff_id,staff_name,hours,is_locked,is_alert,alert_message")
    }

    @Test
    func makeCSVPayloadMarksUnfilledOpenDaysAndUsesManualSourceLabel() {
        let service = ActiveScheduleExportService()
        let savedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-08"),
                weeks: 1,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-09"),
                        assignments: [
                            Assignment.unfilled(role: .pct, position: 0)
                        ]
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-11")
        )

        let payload = service.makeCSVPayload(source: .manual, savedSchedule: savedSchedule)

        #expect(csvLines(payload.csvText)[1] == "Manual,2026-04-11,2026-04-08,1,2026-04-09,Thu,Open,1,1,0,true,true,PCT,1,standard,unfilled,UNFILLED,,false,false,")
    }

    @Test
    func makeHumanReadablePayloadUsesManualFilenameSourceAndMetadataRows() {
        let service = ActiveScheduleExportService()
        let savedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
                weeks: 2,
                days: [
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-01"),
                        assignments: [
                            Assignment(role: .rn, position: 0, staffId: "rn-1", staffName: "RN 1")
                        ]
                    ),
                    DaySchedule(
                        date: SchedulingTestFixtures.date("2026-04-08"),
                        isClosed: true
                    )
                ]
            ),
            savedAt: SchedulingTestFixtures.date("2026-04-11")
        )
        let staff = [
            SchedulingTestFixtures.makeStaff(id: "rn-1", name: "RN 1", role: .rn)
        ]

        let payload = service.makeHumanReadablePayload(
            source: .manual,
            savedSchedule: savedSchedule,
            staffPool: staff
        )

        #expect(payload.id == "staff-schedule-manual-2026-04-01")
        #expect(payload.fileName == "staff-schedule-manual-2026-04-01.txt")
        #expect(Array(scheduleLines(payload.text).prefix(4)) == [
            "Schedule Source|Manual",
            "Saved|2026-04-11",
            "Range|2026-04-01 to 2026-04-08",
            "Weeks|2"
        ])
    }

    @Test
    func makeHumanReadablePayloadMarksUnfilledDaysAndPreservesPeopleGridOrdering() {
        let service = ActiveScheduleExportService()
        let savedSchedule = SavedSchedule(
            schedule: ScheduleBlock(
                startDate: SchedulingTestFixtures.date("2026-04-01"),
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
        let staff = [
            SchedulingTestFixtures.makeStaff(
                id: "rn-a",
                name: "RN A",
                role: .rn,
                unavailableDates: [SchedulingTestFixtures.date("2026-04-02")]
            ),
            SchedulingTestFixtures.makeStaff(id: "pct-a", name: "PCT A", role: .pct),
            SchedulingTestFixtures.makeStaff(id: "pct-b", name: "PCT B", role: .pct)
        ]

        let payload = service.makeHumanReadablePayload(
            source: .manual,
            savedSchedule: savedSchedule,
            staffPool: staff
        )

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

    private func csvLines(_ csvText: String) -> [String] {
        csvText.components(separatedBy: "\n")
    }

    private func scheduleLines(_ text: String) -> [String] {
        text.components(separatedBy: "\n")
    }
}
#endif
