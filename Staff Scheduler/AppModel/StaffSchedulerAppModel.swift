import Combine
import Foundation
import SwiftUI

enum ActiveScheduleExportError: LocalizedError, Equatable, Sendable {
    case noActiveSchedule

    var errorDescription: String? {
        switch self {
        case .noActiveSchedule:
            return "No active schedule is available to export."
        }
    }
}

enum ActiveScheduleDayState: String, Equatable, Sendable {
    case open = "Open"
    case closed = "Closed"
}

struct ActiveScheduleAssignmentItem: Equatable, Sendable, Identifiable {
    let id: String
    let role: Role
    let position: Int
    let staffID: String
    let label: String
    let slotLabel: String
    let staffDisplayName: String
    let hoursText: String?
    let alertText: String?
    let statusLabels: [String]
    let isLocked: Bool
    let isUnfilled: Bool

    init(assignment: Assignment) {
        id = assignment.id
        role = assignment.role
        position = assignment.position
        staffID = assignment.staffId
        label = "\(assignment.role.rawValue) • \(assignment.staffName)"
        slotLabel = "\(assignment.role.rawValue) \(assignment.position + 1)"
        staffDisplayName = assignment.staffName
        isLocked = assignment.isLocked
        isUnfilled = assignment.isUnfilled
        hoursText = assignment.hours.map(ActiveScheduleAssignmentItem.formattedHours)
        alertText = ActiveScheduleAssignmentItem.makeAlertText(for: assignment)
        statusLabels = ActiveScheduleAssignmentItem.makeStatusLabels(for: assignment)
    }

    private static func makeAlertText(for assignment: Assignment) -> String? {
        guard let alertMessage = assignment.alertMessage, alertMessage.isEmpty == false else {
            return nil
        }

        return alertMessage
    }

    private static func makeStatusLabels(for assignment: Assignment) -> [String] {
        var labels: [String] = []

        if assignment.isUnfilled {
            labels.append("Unfilled")
        }

        if assignment.isLocked {
            labels.append("Locked")
        }

        if assignment.isAlert {
            labels.append("Alert")
        }

        return labels
    }

    nonisolated private static func formattedHours(_ hours: Double) -> String {
        if hours.rounded() == hours {
            return "\(Int(hours))h"
        }

        return "\(hours.formatted(.number.precision(.fractionLength(1))))h"
    }
}

struct ManualScheduleSlotOption: Equatable, Sendable, Identifiable {
    let reference: ScheduleSlotReference
    let staffDisplayName: String
    let isUnfilled: Bool

    var id: String {
        "\(reference.dateISO)-\(reference.role.rawValue)-\(reference.position)"
    }

    var menuLabel: String {
        let slotLabel = "\(reference.role.rawValue) \(reference.position + 1)"
        return "\(DateMath.jsWeekday(for: reference.date).shortName) \(reference.dateISO) • \(slotLabel) • \(staffDisplayName)"
    }
}

struct ManualScheduleMoveOptions: Equatable, Sendable {
    let reassignments: [ManualScheduleSlotOption]
    let swaps: [ManualScheduleSlotOption]

    static let empty = ManualScheduleMoveOptions(reassignments: [], swaps: [])

    var reassignmentCount: Int {
        reassignments.count
    }

    var swapCount: Int {
        swaps.count
    }

    var totalCount: Int {
        reassignmentCount + swapCount
    }
}

struct ActiveScheduleDayItem: Equatable, Sendable, Identifiable {
    let id: String
    let date: Date
    let dateISO: String
    let weekdayShortName: String
    let dayState: ActiveScheduleDayState
    let filledAssignmentCount: Int
    let unfilledAssignmentCount: Int
    let alertAssignmentCount: Int
    let inspectionSummary: String
    let hasCoverageGap: Bool
    let hasAttentionItems: Bool
    let attentionLabels: [String]
    let assignments: [ActiveScheduleAssignmentItem]

    @MainActor init(day: DaySchedule) {
        date = day.date
        dateISO = DateMath.formatISODate(day.date)
        id = dateISO
        weekdayShortName = day.dayOfWeek.shortName
        dayState = day.isClosed ? .closed : .open
        assignments = day.assignments
            .sorted(by: activeScheduleAssignmentSortKey)
            .map(ActiveScheduleAssignmentItem.init)
        unfilledAssignmentCount = assignments.filter(\.isUnfilled).count
        alertAssignmentCount = day.assignments.filter(\.isAlert).count
        filledAssignmentCount = assignments.count - unfilledAssignmentCount
        hasCoverageGap = day.isClosed == false && unfilledAssignmentCount > 0
        hasAttentionItems = hasCoverageGap || alertAssignmentCount > 0
        attentionLabels = ActiveScheduleDayItem.makeAttentionLabels(
            hasCoverageGap: hasCoverageGap,
            unfilledAssignmentCount: unfilledAssignmentCount,
            alertAssignmentCount: alertAssignmentCount
        )

        if day.isClosed {
            inspectionSummary = "Closed"
        } else if assignments.isEmpty {
            inspectionSummary = "No assignments"
        } else if unfilledAssignmentCount == 0 {
            inspectionSummary = "\(filledAssignmentCount) filled • Fully staffed"
        } else {
            inspectionSummary = "\(filledAssignmentCount) filled • \(unfilledAssignmentCount) unfilled"
        }
    }

    private static func makeAttentionLabels(
        hasCoverageGap: Bool,
        unfilledAssignmentCount: Int,
        alertAssignmentCount: Int
    ) -> [String] {
        var labels: [String] = []

        if hasCoverageGap {
            labels.append(countLabel(unfilledAssignmentCount, singular: "unfilled", plural: "unfilled"))
        }

        if alertAssignmentCount > 0 {
            labels.append(countLabel(alertAssignmentCount, singular: "alert"))
        }

        return labels
    }
}

struct ActiveScheduleWeekSection: Equatable, Sendable, Identifiable {
    let id: String
    let title: String
    let weekIndex: Int
    let openDayCount: Int
    let closedDayCount: Int
    let attentionDayCount: Int
    let alertAssignmentCount: Int
    let unfilledAssignmentCount: Int
    let attentionSummary: String
    let days: [ActiveScheduleDayItem]

    init(weekIndex: Int, days: [ActiveScheduleDayItem]) {
        self.weekIndex = weekIndex
        title = "Week \(weekIndex + 1)"
        id = title
        self.days = days
        openDayCount = days.filter { $0.dayState == .open }.count
        closedDayCount = days.filter { $0.dayState == .closed }.count
        attentionDayCount = days.filter(\.hasAttentionItems).count
        alertAssignmentCount = days.reduce(0) { $0 + $1.alertAssignmentCount }
        unfilledAssignmentCount = days.reduce(0) { runningTotal, day in
            runningTotal + day.assignments.filter(\.isUnfilled).count
        }
        attentionSummary = [
            countLabel(attentionDayCount, singular: "attention day"),
            countLabel(unfilledAssignmentCount, singular: "unfilled", plural: "unfilled"),
            countLabel(alertAssignmentCount, singular: "alert")
        ]
        .joined(separator: " • ")
    }
}

enum ActiveScheduleGridScaffoldRow: Equatable, Sendable, Identifiable {
    case rnSlot(position: Int)
    case separator
    case pctSlot(position: Int)

    var id: String {
        switch self {
        case .rnSlot(let position):
            return "rn-\(position)"
        case .separator:
            return "separator-rn-pct"
        case .pctSlot(let position):
            return "pct-\(position)"
        }
    }

    var slotLabel: String? {
        switch self {
        case .rnSlot(let position):
            return "RN \(position + 1)"
        case .separator:
            return nil
        case .pctSlot(let position):
            return "PCT \(position + 1)"
        }
    }

    fileprivate var assignmentKey: String? {
        switch self {
        case .rnSlot(let position):
            return ActiveScheduleGridScaffold.makeAssignmentKey(role: .rn, position: position)
        case .separator:
            return nil
        case .pctSlot(let position):
            return ActiveScheduleGridScaffold.makeAssignmentKey(role: .pct, position: position)
        }
    }
}

struct ActiveScheduleGridScaffold: Equatable, Sendable {
    let rnSlotCount: Int
    let pctSlotCount: Int
    let rows: [ActiveScheduleGridScaffoldRow]

    init(weekDays: [ActiveScheduleDayItem], dailyConstraints: [DailyConstraint]) {
        let constraintsByWeekday = Dictionary(uniqueKeysWithValues: dailyConstraints.map { ($0.weekday, $0) })

        let requiredRNSlots = weekDays.reduce(0) { runningMax, day in
            let weekday = DateMath.jsWeekday(for: day.date)
            let requiredCount = constraintsByWeekday[weekday]?.requirement(for: .rn) ?? 0
            return max(runningMax, requiredCount)
        }

        let requiredPCTSlots = weekDays.reduce(0) { runningMax, day in
            let weekday = DateMath.jsWeekday(for: day.date)
            let requiredCount = constraintsByWeekday[weekday]?.requirement(for: .pct) ?? 0
            return max(runningMax, requiredCount)
        }

        let observedRNSlots = weekDays.reduce(0) { runningMax, day in
            let maxPosition = day.assignments
                .filter({ $0.role == .rn })
                .map(\.position)
                .max() ?? -1
            return max(runningMax, maxPosition + 1)
        }

        let observedPCTSlots = weekDays.reduce(0) { runningMax, day in
            let maxPosition = day.assignments
                .filter({ $0.role == .pct })
                .map(\.position)
                .max() ?? -1
            return max(runningMax, maxPosition + 1)
        }

        rnSlotCount = max(requiredRNSlots, observedRNSlots)
        pctSlotCount = max(requiredPCTSlots, observedPCTSlots)

        var scaffoldRows: [ActiveScheduleGridScaffoldRow] = []
        scaffoldRows += (0..<rnSlotCount).map { .rnSlot(position: $0) }

        if rnSlotCount > 0 || pctSlotCount > 0 {
            scaffoldRows.append(.separator)
        }

        scaffoldRows += (0..<pctSlotCount).map { .pctSlot(position: $0) }
        rows = scaffoldRows
    }

    func assignment(for day: ActiveScheduleDayItem, row: ActiveScheduleGridScaffoldRow) -> ActiveScheduleAssignmentItem? {
        guard let assignmentKey = row.assignmentKey else {
            return nil
        }

        let assignmentsByKey = Dictionary(
            uniqueKeysWithValues: day.assignments.map { assignment in
                (Self.makeAssignmentKey(role: assignment.role, position: assignment.position), assignment)
            }
        )

        return assignmentsByKey[assignmentKey]
    }

    fileprivate static func makeAssignmentKey(role: Role, position: Int) -> String {
        "\(role.rawValue)-\(position)"
    }
}

enum ActiveSchedulePersonGridCellKind: String, Equatable, Sendable {
    case standard
    case opener
    case closer
    case requested
    case pto
    case closed
}

struct ActiveSchedulePersonGridDateItem: Equatable, Sendable, Identifiable {
    let id: String
    let date: Date
    let dateISO: String
    let weekdayShortName: String

    init(date: Date) {
        self.date = date
        dateISO = DateMath.formatISODate(date)
        id = dateISO
        weekdayShortName = DateMath.jsWeekday(for: date).shortName
    }
}

struct ActiveSchedulePersonGridCell: Equatable, Sendable, Identifiable {
    let id: String
    let dateISO: String
    let primaryText: String
    let secondaryText: String?
    let kind: ActiveSchedulePersonGridCellKind
    let isRequestedDay: Bool
    let isBoldPrimaryText: Bool

    init(
        staffID: String,
        date: Date,
        primaryText: String,
        secondaryText: String? = nil,
        kind: ActiveSchedulePersonGridCellKind,
        isRequestedDay: Bool = false,
        isBoldPrimaryText: Bool = false
    ) {
        dateISO = DateMath.formatISODate(date)
        id = "\(staffID)-\(dateISO)"
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.kind = kind
        self.isRequestedDay = isRequestedDay
        self.isBoldPrimaryText = isBoldPrimaryText
    }
}

struct ActiveSchedulePersonGridRow: Equatable, Sendable, Identifiable {
    let id: String
    let staffID: String
    let staffName: String
    let role: Role
    let cells: [ActiveSchedulePersonGridCell]

    init(staff: Staff, cells: [ActiveSchedulePersonGridCell]) {
        id = staff.id
        staffID = staff.id
        staffName = staff.name
        role = staff.role
        self.cells = cells
    }
}

struct ActiveSchedulePersonGrid: Equatable, Sendable {
    let dates: [ActiveSchedulePersonGridDateItem]
    let rows: [ActiveSchedulePersonGridRow]

    init(schedule: ScheduleBlock, staffPool: [Staff]) {
        let sortedDays = schedule.days
            .sorted(by: { $0.date < $1.date })
            .filter { $0.dayOfWeek != .sunday }
        dates = sortedDays.map { ActiveSchedulePersonGridDateItem(date: $0.date) }

        rows = staffPool.map { staff in
            ActiveSchedulePersonGridRow(
                staff: staff,
                cells: sortedDays.map { day in
                    ActiveSchedulePersonGrid.makeCell(for: staff, in: day)
                }
            )
        }
    }

    private static func makeCell(for staff: Staff, in day: DaySchedule) -> ActiveSchedulePersonGridCell {
        let requestedDay = staff.requestedDay(on: day.date)
        let hasRequestedDay = requestedDay != nil

        if day.isClosed {
            return ActiveSchedulePersonGridCell(
                staffID: staff.id,
                date: day.date,
                primaryText: "Closed",
                kind: .closed
            )
        }

        if staff.hasPTO(on: day.date) {
            return ActiveSchedulePersonGridCell(
                staffID: staff.id,
                date: day.date,
                primaryText: "RO",
                kind: .pto,
                isBoldPrimaryText: true
            )
        }

        if let assignment = day.assignments.first(where: { $0.staffId == staff.id }) {
            let kind: ActiveSchedulePersonGridCellKind
            switch assignment.slotType {
            case .opener:
                kind = .opener
            case .closer:
                kind = .closer
            case .standard:
                kind = hasRequestedDay ? .requested : .standard
            }

            return ActiveSchedulePersonGridCell(
                staffID: staff.id,
                date: day.date,
                primaryText: "\(assignment.role.rawValue) \(assignment.position + 1)",
                secondaryText: requestedDay.map { requestedPreferenceLabel(for: $0.shiftPreference) },
                kind: kind,
                isRequestedDay: hasRequestedDay,
                isBoldPrimaryText: assignment.slotType == .opener || assignment.slotType == .closer
            )
        }

        if let requestedDay {
            return ActiveSchedulePersonGridCell(
                staffID: staff.id,
                date: day.date,
                primaryText: "Req",
                secondaryText: requestedPreferenceLabel(for: requestedDay.shiftPreference),
                kind: .requested,
                isRequestedDay: true,
                isBoldPrimaryText: true
            )
        }

        return ActiveSchedulePersonGridCell(
            staffID: staff.id,
            date: day.date,
            primaryText: "—",
            kind: .standard
        )
    }

    private static func requestedPreferenceLabel(for preference: RequestedShiftPreference) -> String {
        switch preference {
        case .any:
            return "Any"
        case .open:
            return "Open"
        case .close:
            return "Close"
        }
    }
}

struct ActiveScheduleQuickGlanceGridWeekColumn: Equatable, Sendable, Identifiable {
    let id: String
    let weekIndex: Int
    let title: String

    init(weekIndex: Int) {
        self.weekIndex = weekIndex
        id = "week-\(weekIndex)"
        title = "Week \(weekIndex + 1)"
    }
}

struct ActiveScheduleQuickGlanceGridRow: Equatable, Sendable, Identifiable {
    let id: String
    let staffID: String
    let staffName: String
    let role: Role
    let saturdayCount: Int
    let weekShiftCounts: [Int]
    let fridayCount: Int

    init(
        staff: Staff,
        saturdayCount: Int,
        weekShiftCounts: [Int],
        fridayCount: Int
    ) {
        id = staff.id
        staffID = staff.id
        staffName = staff.name
        role = staff.role
        self.saturdayCount = saturdayCount
        self.weekShiftCounts = weekShiftCounts
        self.fridayCount = fridayCount
    }
}

struct ActiveScheduleQuickGlanceGrid: Equatable, Sendable {
    let weekColumns: [ActiveScheduleQuickGlanceGridWeekColumn]
    let rows: [ActiveScheduleQuickGlanceGridRow]

    init(schedule: ScheduleBlock, staffPool: [Staff]) {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        let computedWeekCount = max(
            schedule.weeks,
            sortedDays
                .map {
                    DateMath.weekIndex(
                        for: $0.date,
                        relativeTo: schedule.startDate,
                        weekStartsOn: ScheduleConstants.weekStartsOn
                    ) + 1
                }
                .max() ?? 0
        )

        let computedWeekColumns = (0..<computedWeekCount).map(ActiveScheduleQuickGlanceGridWeekColumn.init)
        weekColumns = computedWeekColumns

        var stats = RunningScheduleStats()
        stats.absorb(schedule: schedule)

        rows = staffPool.map { staff in
            ActiveScheduleQuickGlanceGridRow(
                staff: staff,
                saturdayCount: stats.saturdayShifts(for: staff.id),
                weekShiftCounts: computedWeekColumns.map { column in
                    stats.shifts(for: staff.id, weekIndex: column.weekIndex)
                },
                fridayCount: stats.fridayShifts(for: staff.id)
            )
        }
    }
}

struct ActiveScheduleAttentionItem: Equatable, Sendable, Identifiable {
    let id: String
    let date: Date
    let dateISO: String
    let weekdayShortName: String
    let summaryLabel: String
    let attentionLabels: [String]

    init(day: ActiveScheduleDayItem) {
        id = day.id
        date = day.date
        dateISO = day.dateISO
        weekdayShortName = day.weekdayShortName
        summaryLabel = day.inspectionSummary
        attentionLabels = day.attentionLabels
    }
}

struct ActiveScheduleFairnessHighlight: Equatable, Sendable, Identifiable {
    let role: Role
    let assignmentSpread: Int
    let saturdaySpread: Int

    var id: String {
        role.rawValue
    }

    var summaryLabel: String {
        "\(role.rawValue) spread \(assignmentSpread) • Saturdays \(saturdaySpread)"
    }

    static func build(from report: FairnessStatsReport) -> [ActiveScheduleFairnessHighlight] {
        Role.allCases.compactMap { role in
            let staffReports = report.staffReports.filter { $0.role == role }
            guard let maxAssignments = staffReports.map(\.totalAssignments).max(),
                  let minAssignments = staffReports.map(\.totalAssignments).min(),
                  let maxSaturdayAssignments = staffReports.map(\.saturdayAssignments).max(),
                  let minSaturdayAssignments = staffReports.map(\.saturdayAssignments).min()
            else {
                return nil
            }

            return ActiveScheduleFairnessHighlight(
                role: role,
                assignmentSpread: maxAssignments - minAssignments,
                saturdaySpread: maxSaturdayAssignments - minSaturdayAssignments
            )
        }
    }
}

struct ActiveScheduleAnalyticsAlertItem: Equatable, Sendable, Identifiable {
    enum Kind: String, Equatable, Sendable {
        case shortage
        case attention
        case fairness

        var sortPriority: Int {
            switch self {
            case .shortage:
                return 0
            case .attention:
                return 1
            case .fairness:
                return 2
            }
        }
    }

    let id: String
    let kind: Kind
    let date: Date?
    let dateISO: String?
    let weekdayShortName: String?
    let title: String
    let detail: String
    let labels: [String]

    init(dayReport: CoverageDayReport, assignmentAlertCount: Int) {
        let dateISO = DateMath.formatISODate(dayReport.date)

        id = "day-\(dateISO)"
        kind = dayReport.unfilledSlots > 0 ? .shortage : .attention
        date = dayReport.date
        self.dateISO = dateISO
        weekdayShortName = dayReport.weekday.shortName
        title = "\(dayReport.weekday.shortName) \(dateISO)"
        detail = Self.makeDetail(
            unfilledSlots: dayReport.unfilledSlots,
            availabilityLimitedShortage: dayReport.availabilityLimitedShortage,
            assignmentGap: dayReport.assignmentGap,
            assignmentAlertCount: assignmentAlertCount
        )
        labels = Self.makeLabels(
            unfilledSlots: dayReport.unfilledSlots,
            availabilityLimitedShortage: dayReport.availabilityLimitedShortage,
            assignmentGap: dayReport.assignmentGap,
            assignmentAlertCount: assignmentAlertCount
        )
    }

    init(fairnessHighlight: ActiveScheduleFairnessHighlight) {
        id = "fairness-\(fairnessHighlight.role.rawValue)"
        kind = .fairness
        date = nil
        dateISO = nil
        weekdayShortName = nil
        title = "\(fairnessHighlight.role.rawValue) fairness"
        detail = fairnessHighlight.summaryLabel
        labels = [
            "Spread \(fairnessHighlight.assignmentSpread)",
            "Sat \(fairnessHighlight.saturdaySpread)"
        ]
    }

    private static func makeLabels(
        unfilledSlots: Int,
        availabilityLimitedShortage: Int,
        assignmentGap: Int,
        assignmentAlertCount: Int
    ) -> [String] {
        var labels: [String] = []

        if unfilledSlots > 0 {
            labels.append(countLabel(unfilledSlots, singular: "unfilled", plural: "unfilled"))
        }

        if availabilityLimitedShortage > 0 {
            labels.append("\(availabilityLimitedShortage) availability-limited")
        }

        if assignmentGap > 0 {
            labels.append("\(assignmentGap) assignment gap")
        }

        if assignmentAlertCount > 0 {
            labels.append(countLabel(assignmentAlertCount, singular: "alert"))
        }

        return labels
    }

    private static func makeDetail(
        unfilledSlots: Int,
        availabilityLimitedShortage: Int,
        assignmentGap: Int,
        assignmentAlertCount: Int
    ) -> String {
        var parts: [String] = []

        if unfilledSlots > 0 {
            parts.append(countLabel(unfilledSlots, singular: "slot", plural: "slots") + " unfilled")
        }

        if availabilityLimitedShortage > 0 {
            parts.append("\(availabilityLimitedShortage) limited by availability")
        }

        if assignmentGap > 0 {
            parts.append("\(assignmentGap) still assignable")
        }

        if assignmentAlertCount > 0 {
            parts.append(countLabel(assignmentAlertCount, singular: "assignment alert"))
        }

        return parts.joined(separator: " • ")
    }
}

struct ActiveScheduleAnalyticsMetric: Equatable, Sendable, Identifiable {
    enum Tone: Equatable, Sendable {
        case positive
        case info
        case warning
        case neutral
    }

    let id: String
    let title: String
    let value: String
    let tone: Tone
}

struct ActiveScheduleAttentionPanel: Equatable, Sendable {
    let metrics: [ActiveScheduleAnalyticsMetric]
    let alerts: [ActiveScheduleAnalyticsAlertItem]

    var hasAlerts: Bool {
        alerts.isEmpty == false
    }

    init(analytics: ActiveScheduleAnalytics) {
        metrics = [
            ActiveScheduleAnalyticsMetric(
                id: "shortages",
                title: "Shortages",
                value: analytics.shortageSummaryLabel,
                tone: analytics.shortageCount == 0 ? .positive : .warning
            ),
            ActiveScheduleAnalyticsMetric(
                id: "attention",
                title: "Attention",
                value: analytics.attentionSummaryLabel,
                tone: analytics.attentionDayCount == 0 ? .positive : .warning
            ),
            ActiveScheduleAnalyticsMetric(
                id: "coverage",
                title: "Coverage",
                value: analytics.coverageSummaryLabel,
                tone: analytics.shortageCount == 0 ? .positive : .info
            ),
            ActiveScheduleAnalyticsMetric(
                id: "availability-limited",
                title: "Availability-Limited",
                value: analytics.availabilityLimitedSummaryLabel,
                tone: analytics.availabilityLimitedShortageCount == 0 ? .positive : .warning
            ),
            ActiveScheduleAnalyticsMetric(
                id: "assignment-gap",
                title: "Assignable Gap",
                value: analytics.assignmentGapSummaryLabel,
                tone: analytics.assignmentGapCount == 0 ? .positive : .warning
            )
        ] + (analytics.fairnessHighlights.isEmpty ? [] : [
            ActiveScheduleAnalyticsMetric(
                id: "fairness",
                title: "Fairness",
                value: analytics.fairnessSummaryLabel,
                tone: .neutral
            )
        ])

        alerts = analytics.alerts
    }
}

struct ActiveScheduleAnalytics: Equatable, Sendable {
    let totalOpenDays: Int
    let fullyStaffedOpenDays: Int
    let filledAssignments: Int
    let requiredAssignments: Int
    let shortageCount: Int
    let availabilityLimitedShortageCount: Int
    let assignmentGapCount: Int
    let attentionDayCount: Int
    let fairnessHighlights: [ActiveScheduleFairnessHighlight]
    let alerts: [ActiveScheduleAnalyticsAlertItem]

    var openDaysSummaryLabel: String {
        "\(fullyStaffedOpenDays) of \(totalOpenDays) fully staffed"
    }

    var coverageSummaryLabel: String {
        "\(filledAssignments) of \(requiredAssignments) required filled"
    }

    var shortageSummaryLabel: String {
        countLabel(shortageCount, singular: "unfilled", plural: "unfilled")
    }

    var availabilityLimitedSummaryLabel: String {
        countLabel(
            availabilityLimitedShortageCount,
            singular: "availability-limited",
            plural: "availability-limited"
        )
    }

    var assignmentGapSummaryLabel: String {
        countLabel(assignmentGapCount, singular: "assignable gap")
    }

    var attentionSummaryLabel: String {
        countLabel(attentionDayCount, singular: "attention day")
    }

    var fairnessSummaryLabel: String {
        fairnessHighlights.map(\.summaryLabel).joined(separator: " • ")
    }

    init(schedule: ScheduleBlock, fairnessReport: FairnessStatsReport, coverageReport: CoverageValidationReport) {
        let assignmentAlertCountByDateISO = Dictionary(
            uniqueKeysWithValues: schedule.days.map { day in
                (
                    DateMath.formatISODate(day.date),
                    day.assignments.filter(\.isAlert).count
                )
            }
        )

        totalOpenDays = coverageReport.dayReports.filter { $0.isClosed == false }.count
        fullyStaffedOpenDays = coverageReport.dayReports.filter {
            $0.isClosed == false && $0.unfilledSlots == 0
        }.count
        filledAssignments = coverageReport.totalFilledSlots
        requiredAssignments = coverageReport.totalRequiredSlots
        shortageCount = coverageReport.totalUnfilledSlots
        availabilityLimitedShortageCount = coverageReport.totalAvailabilityLimitedShortage
        assignmentGapCount = coverageReport.totalAssignmentGap
        fairnessHighlights = ActiveScheduleFairnessHighlight.build(from: fairnessReport)

        let dayAlerts = coverageReport.dayReports
            .filter { $0.isClosed == false }
            .compactMap { dayReport -> ActiveScheduleAnalyticsAlertItem? in
                let assignmentAlertCount = assignmentAlertCountByDateISO[
                    DateMath.formatISODate(dayReport.date),
                    default: 0
                ]
                guard dayReport.unfilledSlots > 0 || assignmentAlertCount > 0 else {
                    return nil
                }

                return ActiveScheduleAnalyticsAlertItem(
                    dayReport: dayReport,
                    assignmentAlertCount: assignmentAlertCount
                )
            }
            .sorted { lhs, rhs in
                if lhs.kind.sortPriority != rhs.kind.sortPriority {
                    return lhs.kind.sortPriority < rhs.kind.sortPriority
                }

                guard let lhsDate = lhs.date, let rhsDate = rhs.date else {
                    return lhs.title < rhs.title
                }

                return lhsDate < rhsDate
            }

        attentionDayCount = dayAlerts.count

        let fairnessAlerts = fairnessHighlights
            .filter { $0.assignmentSpread > 1 || $0.saturdaySpread > 1 }
            .map { highlight in
                ActiveScheduleAnalyticsAlertItem(fairnessHighlight: highlight)
            }

        alerts = Array((dayAlerts + fairnessAlerts).prefix(5))
    }
}

private func countLabel(_ count: Int, singular: String, plural: String? = nil) -> String {
    if count == 1 {
        return "1 \(singular)"
    }

    return "\(count) \(plural ?? "\(singular)s")"
}

private func activeScheduleRoleSortIndex(for role: Role) -> Int {
    switch role {
    case .rn:
        return 0
    case .pct:
        return 1
    }
}

private func activeScheduleAssignmentSortKey(lhs: Assignment, rhs: Assignment) -> Bool {
    if activeScheduleRoleSortIndex(for: lhs.role) != activeScheduleRoleSortIndex(for: rhs.role) {
        return activeScheduleRoleSortIndex(for: lhs.role) < activeScheduleRoleSortIndex(for: rhs.role)
    }

    return lhs.position < rhs.position
}

final class StaffSchedulerAppModel: ObservableObject {
    @Published private(set) var workspaceState: WorkspaceState
    @Published private(set) var isHydrated: Bool
    @Published private(set) var focusedScheduleDayID: String?
    @Published private(set) var hydrationError: WorkspaceHydrationError?
    @Published private(set) var hasStaleManualScheduleWarning: Bool

    private var coordinator: ScheduleWorkspaceCoordinator
    private let scheduleGenerator: ScheduleGenerator
    private let fairnessStatsCalculator: FairnessStatsCalculator
    private let coverageValidator: CoverageValidator
    private let exportService: ActiveScheduleExportService
    private let projectionService: ActiveScheduleProjectionService
    private let mutationController: WorkspaceMutationController

    init(
        coordinator: ScheduleWorkspaceCoordinator = ScheduleWorkspaceCoordinator(),
        scheduleGenerator: ScheduleGenerator = ScheduleGenerator(),
        fairnessStatsCalculator: FairnessStatsCalculator = FairnessStatsCalculator(),
        coverageValidator: CoverageValidator = CoverageValidator(),
        exportService: ActiveScheduleExportService = ActiveScheduleExportService(),
        projectionService: ActiveScheduleProjectionService = ActiveScheduleProjectionService(),
        mutationController: WorkspaceMutationController = WorkspaceMutationController()
    ) {
        self.coordinator = coordinator
        self.scheduleGenerator = scheduleGenerator
        self.fairnessStatsCalculator = fairnessStatsCalculator
        self.coverageValidator = coverageValidator
        self.exportService = exportService
        self.projectionService = projectionService
        self.mutationController = mutationController
        self.workspaceState = coordinator.workspaceState
        self.isHydrated = false
        self.focusedScheduleDayID = nil
        self.hydrationError = nil
        self.hasStaleManualScheduleWarning = coordinator.workspaceState.hasStaleManualScheduleWarning
    }

    var generationStartDate: Date {
        workspaceState.settings.generationStartDate
    }

    var generationWeekCount: Int {
        workspaceState.settings.generationWeekCount
    }

    var staff: [Staff] {
        workspaceState.staff
    }

    var dailyConstraints: [DailyConstraint] {
        workspaceState.settings.dailyConstraints
    }

    var activeScheduleSource: ActiveScheduleSource? {
        workspaceState.activeScheduleSource
    }

    var hasSchedule: Bool {
        workspaceState.activeSchedule != nil
    }

    var activeScheduleSummary: ActiveScheduleSummary? {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return nil
        }

        return projectionService.makeSummary(schedule: schedule)
    }

    var activeScheduleMetadata: ActiveScheduleMetadata? {
        guard
            let source = workspaceState.activeScheduleSource,
            let schedule = workspaceState.activeSchedule?.schedule
        else {
            return nil
        }

        return projectionService.makeMetadata(source: source, schedule: schedule)
    }

    func exportActiveSchedule() throws -> ActiveScheduleExportPayload {
        guard
            let source = workspaceState.activeScheduleSource,
            let savedSchedule = workspaceState.activeSchedule
        else {
            throw ActiveScheduleExportError.noActiveSchedule
        }

        return exportService.makeCSVPayload(source: source, savedSchedule: savedSchedule)
    }

    func exportHumanReadableActiveSchedule() throws -> ActiveScheduleHumanReadablePayload {
        guard
            let source = workspaceState.activeScheduleSource,
            let savedSchedule = workspaceState.activeSchedule
        else {
            throw ActiveScheduleExportError.noActiveSchedule
        }

        return exportService.makeHumanReadablePayload(
            source: source,
            savedSchedule: savedSchedule,
            staffPool: workspaceState.staff
        )
    }

    var activeScheduleOverview: ActiveScheduleOverview? {
        guard
            let source = workspaceState.activeScheduleSource,
            let savedSchedule = workspaceState.activeSchedule
        else {
            return nil
        }

        return projectionService.makeOverview(source: source, savedSchedule: savedSchedule)
    }

    var activeScheduleAnalytics: ActiveScheduleAnalytics? {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return nil
        }

        let fairnessReport = fairnessStatsCalculator.calculate(
            scheduleBlock: schedule,
            staffPool: workspaceState.staff
        )
        let coverageReport = coverageValidator.validate(
            scheduleBlock: schedule,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        )

        return ActiveScheduleAnalytics(
            schedule: schedule,
            fairnessReport: fairnessReport,
            coverageReport: coverageReport
        )
    }

    var activeScheduleAttentionPanel: ActiveScheduleAttentionPanel? {
        guard let analytics = activeScheduleAnalytics else {
            return nil
        }

        return ActiveScheduleAttentionPanel(analytics: analytics)
    }

    @MainActor var activeScheduleDays: [ActiveScheduleDayItem] {
        guard let days = workspaceState.activeSchedule?.schedule.days else {
            return []
        }

        return days
            .sorted(by: { $0.date < $1.date })
            .map(ActiveScheduleDayItem.init)
    }

    @MainActor var activeScheduleWeekSections: [ActiveScheduleWeekSection] {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return []
        }

        let sortedDays = schedule.days
            .sorted(by: { $0.date < $1.date })
            .filter { $0.dayOfWeek != .sunday }
            .map(ActiveScheduleDayItem.init)

        var sections: [ActiveScheduleWeekSection] = []
        var currentWeekIndex: Int?
        var currentDays: [ActiveScheduleDayItem] = []

        for day in sortedDays {
            let weekIndex = DateMath.weekIndex(
                for: day.date,
                relativeTo: schedule.startDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            )

            if currentWeekIndex == weekIndex {
                currentDays.append(day)
                continue
            }

            if let currentWeekIndex {
                sections.append(
                    ActiveScheduleWeekSection(
                        weekIndex: currentWeekIndex,
                        days: currentDays
                    )
                )
            }

            currentWeekIndex = weekIndex
            currentDays = [day]
        }

        if let currentWeekIndex {
            sections.append(
                ActiveScheduleWeekSection(
                    weekIndex: currentWeekIndex,
                    days: currentDays
                )
            )
        }

        return sections
    }

    @MainActor var activeSchedulePersonGrid: ActiveSchedulePersonGrid? {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return nil
        }

        return ActiveSchedulePersonGrid(schedule: schedule, staffPool: workspaceState.staff)
    }

    @MainActor var activeScheduleQuickGlanceGrid: ActiveScheduleQuickGlanceGrid? {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return nil
        }

        return ActiveScheduleQuickGlanceGrid(schedule: schedule, staffPool: workspaceState.staff)
    }

    @MainActor
    func scheduleGridScaffold(for weekSection: ActiveScheduleWeekSection) -> ActiveScheduleGridScaffold {
        ActiveScheduleGridScaffold(
            weekDays: weekSection.days,
            dailyConstraints: workspaceState.settings.dailyConstraints
        )
    }

    @MainActor var activeScheduleAttentionItems: [ActiveScheduleAttentionItem] {
        activeScheduleDays
            .filter(\.hasAttentionItems)
            .map(ActiveScheduleAttentionItem.init)
    }

    @discardableResult
    func focusScheduleDay(on date: Date) -> Bool {
        guard let targetDayID = activeScheduleDayID(on: date) else {
            return false
        }

        focusedScheduleDayID = targetDayID
        return true
    }

    func hydrate() throws {
        do {
            try coordinator.hydrateFromRepository()
            syncFromCoordinator()
            isHydrated = true
            hydrationError = nil
        } catch let error as WorkspaceHydrationError {
            isHydrated = false
            hydrationError = error
            throw error
        }
    }

    func generateSchedule() throws {
        let generatedSchedule = scheduleGenerator.generateScheduleBlock(
            startingAt: workspaceState.settings.generationStartDate,
            weekCount: workspaceState.settings.generationWeekCount,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        )

        try coordinator.saveGeneratedSchedule(generatedSchedule)
        syncFromCoordinator()
    }

    func clearSchedules() throws {
        try coordinator.clearSchedules()
        syncFromCoordinator()
    }

    func updateGenerationStartDate(_ startDate: Date) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            state.settings.generationStartDate = DateMath.preserveLocalCalendarDay(startDate)
        }
    }

    func updateGenerationWeekCount(_ weekCount: Int) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            state.settings.generationWeekCount = max(1, weekCount)
        }
    }

    func addStaff(role: Role = .rn) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            state.staff.append(
                Staff(
                    id: UUID().uuidString,
                    name: nextStaffName(for: role),
                    role: role
                )
            )
        }
    }

    func updateStaffName(id: String, name: String) throws {
        try persistWorkspaceStateMutation { state in
            try state.updateStaff(id: id) { staff in
                staff.name = name
            }
        }
    }

    func updateStaffRole(id: String, role: Role) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.role = role
            }
        }
    }

    func removeStaff(id: String) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            state.staff.removeAll(where: { $0.id == id })
        }
    }

    func moveStaff(fromOffsets offsets: IndexSet, toOffset destination: Int) throws {
        try persistWorkspaceStateMutation { state in
            state.staff.move(fromOffsets: offsets, toOffset: destination)
        }
    }

    func updateStaffCanOpen(id: String, canOpen: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.canOpen = canOpen
            }
        }
    }

    func updateStaffCanClose(id: String, canClose: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.canClose = canClose
            }
        }
    }

    func updateStaffIsFloat(id: String, isFloat: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.isFloat = isFloat
            }
        }
    }

    func updateStaffPreferThreeDays(id: String, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.preferences.preferThreeDays = isEnabled
            }
        }
    }

    func updateStaffWantExtraShifts(id: String, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.preferences.wantExtraShifts = isEnabled
            }
        }
    }

    func updateStaffPreferFourDaysInARow(id: String, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.preferences.preferFourDaysInARow = isEnabled
            }
        }
    }

    func updateStaffMaxTwoConsecutive(id: String, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.preferences.maxTwoConsecutive = isEnabled
            }
        }
    }

    func updateStaffMaximizeSaturdays(id: String, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.preferences.maximizeSaturdays = isEnabled
            }
        }
    }

    func updateStaffFloatDay(id: String, weekday: Weekday, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setFloatDay(weekday, isEnabled: isEnabled)
            }
        }
    }

    func updateStaffBlockedDay(id: String, weekday: Weekday, isEnabled: Bool) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setBlockedDay(weekday, isEnabled: isEnabled)
            }
        }
    }

    func addStaffPTODate(id: String, date: Date) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setPTO(date, isEnabled: true)
            }
        }
    }

    func removeStaffPTODate(id: String, date: Date) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setPTO(date, isEnabled: false)
            }
        }
    }

    func addStaffRequestedDay(id: String, date: Date, shiftPreference: RequestedShiftPreference) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setRequestedDay(on: date, shiftPreference: shiftPreference)
            }
        }
    }

    func updateStaffRequestedDayPreference(
        id: String,
        date: Date,
        shiftPreference: RequestedShiftPreference
    ) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.setRequestedDay(on: date, shiftPreference: shiftPreference)
            }
        }
    }

    func removeStaffRequestedDay(id: String, date: Date) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            try state.updateStaff(id: id) { staff in
                staff.removeRequestedDay(on: date)
            }
        }
    }

    func dailyConstraintCount(weekday: Weekday, role: Role) -> Int {
        workspaceState.settings.dailyConstraints
            .first(where: { $0.weekday == weekday })?
            .requirement(for: role) ?? 0
    }

    func updateDailyConstraintCount(weekday: Weekday, role: Role, count: Int) throws {
        try persistWorkspaceStateMutation(markManualScheduleStale: true) { state in
            if let existingIndex = state.settings.dailyConstraints.firstIndex(where: { $0.weekday == weekday }) {
                updateShiftConstraint(
                    in: &state.settings.dailyConstraints[existingIndex],
                    role: role,
                    count: count
                )
            } else {
                var dailyConstraint = DailyConstraint(weekday: weekday, shiftConstraints: [])
                updateShiftConstraint(in: &dailyConstraint, role: role, count: count)
                state.settings.dailyConstraints.append(dailyConstraint)
                state.settings.dailyConstraints.sort(by: { $0.weekday.rawValue < $1.weekday.rawValue })
            }
        }
    }

    func assignStaff(
        withID staffID: String,
        toAssignmentOn date: Date,
        role: Role,
        position: Int
    ) throws {
        try persistManualScheduleMutation { state in
            try state.assignStaff(
                withID: staffID,
                toActiveScheduleSlotOn: date,
                role: role,
                position: position
            )
        }
    }

    func reassignAssignment(
        from source: ScheduleSlotReference,
        to destination: ScheduleSlotReference
    ) throws {
        try persistManualScheduleMutation { state in
            try state.reassignActiveScheduleAssignment(from: source, to: destination)
        }
    }

    func swapAssignments(
        _ first: ScheduleSlotReference,
        with second: ScheduleSlotReference
    ) throws {
        try persistManualScheduleMutation { state in
            try state.swapActiveScheduleAssignments(first, with: second)
        }
    }

    func clearAssignment(on date: Date, role: Role, position: Int) throws {
        try persistManualScheduleMutation { state in
            try state.clearActiveScheduleSlot(
                on: date,
                role: role,
                position: position
            )
        }
    }

    func lockAssignment(on date: Date, role: Role, position: Int) throws {
        try persistManualScheduleMutation { state in
            try state.lockActiveScheduleSlot(on: date, role: role, position: position)
        }
    }

    func unlockAssignment(on date: Date, role: Role, position: Int) throws {
        try persistManualScheduleMutation { state in
            try state.unlockActiveScheduleSlot(on: date, role: role, position: position)
        }
    }

    func regenerateDay(on date: Date) throws {
        guard let activeSchedule = workspaceState.activeSchedule?.schedule else {
            throw WorkspaceStateEditError.noActiveSchedule
        }

        let normalizedDate = DateMath.startOfDay(date)
        guard let regeneratedDay = scheduleGenerator.regenerateDaySchedule(
            in: activeSchedule,
            on: normalizedDate,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        ) else {
            throw WorkspaceStateEditError.scheduleDayNotFound(
                dateISO: DateMath.formatISODate(normalizedDate)
            )
        }

        try persistManualScheduleMutation(clearStaleManualScheduleWarning: true) { state in
            try state.replaceActiveScheduleDay(regeneratedDay)
        }
    }

    func regenerateWeek(at weekIndex: Int) throws {
        guard let activeSchedule = workspaceState.activeSchedule?.schedule else {
            throw WorkspaceStateEditError.noActiveSchedule
        }

        guard let regeneratedWeek = scheduleGenerator.regenerateWeekSchedule(
            in: activeSchedule,
            weekIndex: weekIndex,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        ) else {
            throw WorkspaceStateEditError.scheduleWeekNotFound(weekIndex: weekIndex)
        }

        try persistManualScheduleMutation(clearStaleManualScheduleWarning: true) { state in
            try state.replaceActiveScheduleDays(regeneratedWeek)
        }
    }

    func regenerateSchedule() throws {
        guard let activeSchedule = workspaceState.activeSchedule?.schedule else {
            throw WorkspaceStateEditError.noActiveSchedule
        }

        let regeneratedSchedule = scheduleGenerator.regenerateScheduleBlock(
            in: activeSchedule,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        )

        try persistManualScheduleMutation(clearStaleManualScheduleWarning: true) { state in
            state.applyManualSchedule(regeneratedSchedule)
        }
    }

    func regenerateStaleManualSchedule() throws {
        let generatedSchedule = scheduleGenerator.generateScheduleBlock(
            startingAt: workspaceState.settings.generationStartDate,
            weekCount: workspaceState.settings.generationWeekCount,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        )
        let savedAt = Date()

        try persistWorkspaceStateMutation { state in
            state.manualSchedule = nil
            state.applyGeneratedSchedule(generatedSchedule, savedAt: savedAt)
        }
    }

    func editableStaff(for role: Role) -> [Staff] {
        workspaceState.staff
            .filter { $0.role == role }
    }

    func manualMoveOptions(from source: ScheduleSlotReference) -> ManualScheduleMoveOptions {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return .empty
        }

        var reassignments: [ManualScheduleSlotOption] = []
        var swaps: [ManualScheduleSlotOption] = []

        for day in schedule.days.sorted(by: { $0.date < $1.date }) {
            for assignment in day.assignments where assignment.role == source.role {
                guard day.date != source.date || assignment.position != source.position else {
                    continue
                }

                guard assignment.isLocked == false else {
                    continue
                }

                let option = ManualScheduleSlotOption(
                    reference: ScheduleSlotReference(
                        date: day.date,
                        role: assignment.role,
                        position: assignment.position
                    ),
                    staffDisplayName: assignment.staffName,
                    isUnfilled: assignment.isUnfilled
                )

                if assignment.isUnfilled {
                    reassignments.append(option)
                } else {
                    swaps.append(option)
                }
            }
        }

        return ManualScheduleMoveOptions(
            reassignments: reassignments,
            swaps: swaps
        )
    }

    private func syncFromCoordinator() {
        workspaceState = coordinator.workspaceState
        reconcileFocusedScheduleDayID()
        reconcileStaleManualScheduleWarning()
    }

    private func activeScheduleDayID(on date: Date) -> String? {
        let normalizedDate = DateMath.startOfDay(date)
        return workspaceState.activeSchedule?.schedule.days
            .first(where: { DateMath.startOfDay($0.date) == normalizedDate })
            .map { DateMath.formatISODate($0.date) }
    }

    private func reconcileFocusedScheduleDayID() {
        guard let focusedScheduleDayID else {
            return
        }

        let stillExists = workspaceState.activeSchedule?.schedule.days.contains { day in
            DateMath.formatISODate(day.date) == focusedScheduleDayID
        } ?? false
        if stillExists == false {
            self.focusedScheduleDayID = nil
        }
    }

    private func persistWorkspaceStateMutation(
        markManualScheduleStale: Bool = false,
        mutate: (inout WorkspaceState) throws -> Void
    ) throws {
        let effect = try mutationController.prepareWorkspaceStateMutation(
            from: workspaceState,
            markManualScheduleStale: markManualScheduleStale,
            mutate: mutate
        )
        try coordinator.saveWorkspaceState(effect.updatedState)
        syncFromCoordinator()
    }

    private func nextStaffName(for role: Role) -> String {
        let existingCount = workspaceState.staff.filter { $0.role == role }.count
        return "\(role.rawValue) \(existingCount + 1)"
    }

    private func updateShiftConstraint(
        in dailyConstraint: inout DailyConstraint,
        role: Role,
        count: Int
    ) {
        let normalizedCount = max(0, count)

        if let index = dailyConstraint.shiftConstraints.firstIndex(where: { $0.role == role }) {
            dailyConstraint.shiftConstraints[index].count = normalizedCount
            return
        }

        dailyConstraint.shiftConstraints.append(ShiftConstraint(role: role, count: normalizedCount))
        dailyConstraint.shiftConstraints.sort(by: { $0.role.rawValue < $1.role.rawValue })
    }

    private func persistManualScheduleMutation(
        clearStaleManualScheduleWarning: Bool = false,
        mutate: (inout WorkspaceState) throws -> Void
    ) throws {
        guard let effect = try mutationController.prepareManualScheduleMutation(
            from: workspaceState,
            clearStaleManualScheduleWarning: clearStaleManualScheduleWarning,
            mutate: mutate
        ) else {
            return
        }

        try coordinator.saveManualSchedule(
            effect.manualSchedule.schedule,
            savedAt: effect.manualSchedule.savedAt
        )
        syncFromCoordinator()
    }

    private func reconcileStaleManualScheduleWarning() {
        hasStaleManualScheduleWarning = mutationController.reconciledStaleManualScheduleWarning(
            currentValue: hasStaleManualScheduleWarning,
            workspaceState: workspaceState
        )
    }
}
