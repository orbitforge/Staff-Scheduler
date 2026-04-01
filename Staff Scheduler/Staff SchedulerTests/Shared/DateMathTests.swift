import Foundation
import Testing
@testable import Staff_Scheduler

struct DateMathTests {
    @Test
    func jsWeekdayUsesSundayZeroIndex() throws {
        let sunday = try DateMath.parseISODate("2026-03-29")
        let monday = try DateMath.parseISODate("2026-03-30")
        let saturday = try DateMath.parseISODate("2026-04-04")

        #expect(DateMath.jsWeekday(for: sunday) == .sunday)
        #expect(DateMath.jsWeekday(for: monday) == .monday)
        #expect(DateMath.jsWeekday(for: saturday) == .saturday)
    }

    @Test
    func isoFormattingAndParsingRoundTripDateOnlyValues() throws {
        let date = try DateMath.parseISODate("2026-04-11")

        #expect(DateMath.formatISODate(date) == "2026-04-11")
        #expect(DateMath.startOfDay(date) == date)
    }

    @Test
    func addDaysAndWeekIndexMatchSundayBasedWeekBoundaries() throws {
        let startDate = try DateMath.parseISODate("2026-03-28")
        let monday = DateMath.addDays(2, to: startDate)
        let nextSunday = DateMath.addDays(8, to: startDate)

        #expect(DateMath.formatISODate(monday) == "2026-03-30")
        #expect(DateMath.weekIndex(for: startDate, relativeTo: startDate) == 0)
        #expect(DateMath.weekIndex(for: monday, relativeTo: startDate) == 1)
        #expect(DateMath.weekIndex(for: nextSunday, relativeTo: startDate) == 2)
    }
}
