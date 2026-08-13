import Foundation

enum DateMath {
    nonisolated(unsafe) static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    nonisolated static func startOfDay(_ date: Date) -> Date {
        utcCalendar.startOfDay(for: date)
    }

    nonisolated static func jsWeekday(for date: Date) -> Weekday {
        let weekday = utcCalendar.component(.weekday, from: startOfDay(date))
        return Weekday(rawValue: weekday - 1) ?? .sunday
    }

    nonisolated static func addDays(_ days: Int, to date: Date) -> Date {
        utcCalendar.date(byAdding: .day, value: days, to: startOfDay(date)) ?? startOfDay(date)
    }

    nonisolated static func daysBetween(start: Date, end: Date) -> Int {
        utcCalendar.dateComponents([.day], from: startOfDay(start), to: startOfDay(end)).day ?? 0
    }

    nonisolated static func startOfWeek(for date: Date, weekStartsOn: Weekday = .sunday) -> Date {
        let normalizedDate = startOfDay(date)
        let currentWeekday = jsWeekday(for: normalizedDate).rawValue
        let offset = (currentWeekday - weekStartsOn.rawValue + 7) % 7
        return addDays(-offset, to: normalizedDate)
    }

    nonisolated static func weekIndex(for date: Date, relativeTo startDate: Date, weekStartsOn: Weekday = .sunday) -> Int {
        let startWeek = startOfWeek(for: startDate, weekStartsOn: weekStartsOn)
        let targetWeek = startOfWeek(for: date, weekStartsOn: weekStartsOn)
        return max(0, daysBetween(start: startWeek, end: targetWeek) / 7)
    }

    nonisolated static func formatISODate(_ date: Date) -> String {
        let components = utcCalendar.dateComponents([.year, .month, .day], from: startOfDay(date))
        let year = components.year ?? 0
        let month = components.month ?? 0
        let day = components.day ?? 0
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    nonisolated static func parseISODate(_ value: String) throws -> Date {
        let parts = value.split(separator: "-").map(String.init)
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else {
            throw ISODateCodingError.invalidFormat(value)
        }

        var components = DateComponents()
        components.calendar = utcCalendar
        components.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        components.year = year
        components.month = month
        components.day = day

        guard let date = utcCalendar.date(from: components) else {
            throw ISODateCodingError.invalidFormat(value)
        }

        return startOfDay(date)
    }

    nonisolated static func preserveLocalCalendarDay(_ date: Date) -> Date {
        // Keep canonical UTC day-only values stable (e.g. parsed ISO dates).
        if date == startOfDay(date) {
            return date
        }

        let localCalendar = Calendar.autoupdatingCurrent
        let components = localCalendar.dateComponents([.year, .month, .day], from: date)

        var utcComponents = DateComponents()
        utcComponents.calendar = utcCalendar
        utcComponents.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        utcComponents.year = components.year
        utcComponents.month = components.month
        utcComponents.day = components.day

        guard let utcDate = utcCalendar.date(from: utcComponents) else {
            return startOfDay(date)
        }

        return startOfDay(utcDate)
    }
}

enum ISODateCodingError: Error, Equatable, Sendable {
    case invalidFormat(String)
}
