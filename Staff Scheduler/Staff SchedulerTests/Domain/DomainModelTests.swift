import Foundation
import Testing
@testable import Staff_Scheduler

struct DomainModelTests {
    @Test
    func requestedDayOnCodableUsesDateOnlyStrings() throws {
        let request = RequestedDayOn(
            date: try DateMath.parseISODate("2026-04-02"),
            shiftPreference: .close
        )

        let data = try JSONEncoder().encode(request)
        let json = try #require(String(data: data, encoding: .utf8))
        let decoded = try JSONDecoder().decode(RequestedDayOn.self, from: data)

        #expect(json.contains("\"date\":\"2026-04-02\""))
        #expect(decoded == request)
    }

    @Test
    func staffCodablePreservesParityRelevantFields() throws {
        let staff = Staff(
            id: "pct-1",
            name: "Alex",
            role: .pct,
            canOpen: true,
            canClose: false,
            isFloat: true,
            floatDays: [.monday, .thursday],
            blockedDays: [.wednesday],
            unavailableDates: [try DateMath.parseISODate("2026-04-07")],
            requestedDaysOn: [
                RequestedDayOn(
                    date: try DateMath.parseISODate("2026-04-09"),
                    shiftPreference: .open
                )
            ],
            preferences: StaffPreferences(
                preferThreeDays: true,
                wantExtraShifts: false,
                preferFourDaysInARow: true,
                maxTwoConsecutive: false,
                maximizeSaturdays: true
            )
        )

        let data = try JSONEncoder().encode(staff)
        let decoded = try JSONDecoder().decode(Staff.self, from: data)

        #expect(decoded == staff)
    }

    @Test
    func unfilledAssignmentUsesExplicitSentinel() {
        let assignment = Assignment.unfilled(role: .pct, position: 3)

        #expect(assignment.isUnfilled)
        #expect(assignment.staffId == ScheduleConstants.unfilledStaffID)
        #expect(assignment.staffName == ScheduleConstants.unfilledLabel)
        #expect(assignment.isAlert == false)
    }
}
