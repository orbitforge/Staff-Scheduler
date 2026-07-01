import Foundation

struct ActiveScheduleHumanReadablePayload: Equatable, Sendable, Identifiable {
    let id: String
    let fileName: String
    let text: String
}

struct ActiveScheduleExportPayload: Equatable, Sendable {
    let fileName: String
    let csvText: String

    func write(to url: URL) throws {
        try csvText.write(to: url, atomically: true, encoding: .utf8)
    }
}

struct ActiveScheduleExportService {
    func makeHumanReadablePayload(
        source: ActiveScheduleSource,
        savedSchedule: SavedSchedule,
        staffPool: [Staff]
    ) -> ActiveScheduleHumanReadablePayload {
        let schedule = savedSchedule.schedule
        let sortedDays = schedule.days
            .sorted(by: { $0.date < $1.date })
            .filter { $0.dayOfWeek != .sunday }
        let scheduleStartDateISO = DateMath.formatISODate(schedule.startDate)
        let orderedStaff = staffPool.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.role != rhs.element.role {
                    return lhs.element.role == .pct
                }

                return lhs.offset < rhs.offset
            }
            .map(\.element)

        let headerRow = ["Staff"] + sortedDays.map { humanReadableDayHeader(for: $0) }
        let bodyRows = orderedStaff.map { staff in
            [staff.name] + sortedDays.map { humanReadableDayCellText(for: staff, day: $0) }
        }
        let metadataRows = [
            ["Schedule Source", exportSourceLabel(source)],
            ["Saved", DateMath.formatISODate(savedSchedule.savedAt)],
            ["Range", "\(DateMath.formatISODate(schedule.startDate)) to \(DateMath.formatISODate(sortedDays.last?.date ?? schedule.startDate))"],
            ["Weeks", String(max(1, schedule.weeks))]
        ]
        let allRows = metadataRows + [[]] + [headerRow] + bodyRows
        let id = "staff-schedule-\(source.rawValue)-\(scheduleStartDateISO)"

        return ActiveScheduleHumanReadablePayload(
            id: id,
            fileName: "\(id).txt",
            text: allRows.map(exportPipeRow).joined(separator: "\n")
        )
    }

    func makeCSVPayload(
        source: ActiveScheduleSource,
        savedSchedule: SavedSchedule
    ) -> ActiveScheduleExportPayload {
        let schedule = savedSchedule.schedule
        let sortedDays = schedule.days
            .sorted(by: { $0.date < $1.date })
            .filter { $0.dayOfWeek != .sunday }
        let scheduleStartDateISO = DateMath.formatISODate(schedule.startDate)
        var lines: [String] = []

        lines.append(exportCSVRow([
            "schedule_source",
            "saved_at_iso",
            "schedule_start_date_iso",
            "schedule_week_count",
            "day_date_iso",
            "day_weekday",
            "day_state",
            "day_assignment_count",
            "day_unfilled_count",
            "day_alert_count",
            "day_has_coverage_gap",
            "day_has_attention_items",
            "assignment_role",
            "assignment_position",
            "assignment_slot_type",
            "staff_id",
            "staff_name",
            "hours",
            "is_locked",
            "is_alert",
            "alert_message"
        ]))

        for day in sortedDays {
            let sortedAssignments = day.assignments.sorted(by: exportAssignmentSortKey)
            let dayColumns = [
                exportSourceLabel(source),
                DateMath.formatISODate(savedSchedule.savedAt),
                DateMath.formatISODate(schedule.startDate),
                String(max(1, schedule.weeks)),
                DateMath.formatISODate(day.date),
                day.dayOfWeek.shortName,
                day.isClosed ? ActiveScheduleDayState.closed.rawValue : ActiveScheduleDayState.open.rawValue,
                String(day.assignments.count),
                String(day.assignments.filter(\.isUnfilled).count),
                String(day.assignments.filter(\.isAlert).count),
                String(day.isClosed == false && day.assignments.contains(where: \.isUnfilled)),
                String(day.isClosed == false && (day.assignments.contains(where: \.isUnfilled) || day.assignments.contains(where: \.isAlert)))
            ]

            if sortedAssignments.isEmpty {
                lines.append(exportCSVRow(dayColumns + Array(repeating: "", count: 9)))
                continue
            }

            for assignment in sortedAssignments {
                lines.append(
                    exportCSVRow(
                        dayColumns + [
                            assignment.role.rawValue,
                            String(assignment.position + 1),
                            assignment.slotType.rawValue,
                            assignment.staffId,
                            assignment.staffName,
                            assignment.hours.map(exportFormattedHours) ?? "",
                            String(assignment.isLocked),
                            String(assignment.isAlert),
                            assignment.alertMessage ?? ""
                        ]
                    )
                )
            }
        }

        return ActiveScheduleExportPayload(
            fileName: "staff-schedule-\(source.rawValue)-\(scheduleStartDateISO).csv",
            csvText: lines.joined(separator: "\n")
        )
    }
}

private func exportSourceLabel(_ source: ActiveScheduleSource) -> String {
    switch source {
    case .generated:
        "Generated"
    case .manual:
        "Manual"
    }
}

private func exportRoleSortIndex(for role: Role) -> Int {
    switch role {
    case .rn:
        return 0
    case .pct:
        return 1
    }
}

private func exportAssignmentSortKey(lhs: Assignment, rhs: Assignment) -> Bool {
    if exportRoleSortIndex(for: lhs.role) != exportRoleSortIndex(for: rhs.role) {
        return exportRoleSortIndex(for: lhs.role) < exportRoleSortIndex(for: rhs.role)
    }

    return lhs.position < rhs.position
}

private func exportFormattedHours(_ hours: Double) -> String {
    if hours.rounded() == hours {
        return String(Int(hours))
    }

    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = false
    formatter.minimumFractionDigits = 0
    formatter.maximumFractionDigits = 2
    return formatter.string(from: NSNumber(value: hours)) ?? String(hours)
}

private func humanReadableDayHeader(for day: DaySchedule) -> String {
    let incompleteMarker = day.isClosed == false && day.assignments.contains(where: \.isUnfilled) ? "*" : ""
    return "\(DateMath.formatISODate(day.date))\(incompleteMarker)"
}

private func humanReadableDayCellText(for staff: Staff, day: DaySchedule) -> String {
    if day.isClosed {
        return ""
    }

    if staff.hasPTO(on: day.date) {
        return "RO"
    }

    if let assignment = day.assignments.first(where: { $0.staffId == staff.id }) {
        return String(assignment.position + 1)
    }

    return ""
}

private func exportPipeRow(_ columns: [String]) -> String {
    columns.map(exportPipeEscape).joined(separator: "|")
}

private func exportPipeEscape(_ value: String) -> String {
    guard value.contains("|") || value.contains("\n") || value.contains("\r") else {
        return value
    }

    let sanitized = value
        .replacingOccurrences(of: "|", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "\r", with: " ")
    return sanitized
}

private func exportCSVRow(_ columns: [String]) -> String {
    columns.map(exportCSVEscape).joined(separator: ",")
}

private func exportCSVEscape(_ value: String) -> String {
    guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else {
        return value
    }

    let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
    return "\"\(escaped)\""
}
