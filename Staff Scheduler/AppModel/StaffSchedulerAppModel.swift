import Combine
import Foundation
import SwiftUI

struct StaffSchedulerGenerationConfig: Equatable, Sendable {
    var startDate: Date
    var weekCount: Int
    var dailyConstraints: [DailyConstraint]
    var staffPool: [Staff]

    init(
        startDate: Date,
        weekCount: Int,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) {
        self.startDate = DateMath.startOfDay(startDate)
        self.weekCount = max(1, weekCount)
        self.dailyConstraints = dailyConstraints
        self.staffPool = staffPool
    }

    static func appDefault(referenceDate: Date = Date()) -> StaffSchedulerGenerationConfig {
        let normalizedReferenceDate = DateMath.startOfDay(referenceDate)
        let startDate = DateMath.startOfWeek(for: normalizedReferenceDate, weekStartsOn: ScheduleConstants.weekStartsOn)

        let dailyConstraints = Weekday.allCases.map { weekday in
            DailyConstraint(
                weekday: weekday,
                shiftConstraints: [
                    ShiftConstraint(role: .rn, count: 1),
                    ShiftConstraint(role: .pct, count: 1)
                ]
            )
        }

        let staffPool = [
            Staff(id: "rn-1", name: "RN 1", role: .rn),
            Staff(id: "rn-2", name: "RN 2", role: .rn),
            Staff(id: "pct-1", name: "PCT 1", role: .pct),
            Staff(id: "pct-2", name: "PCT 2", role: .pct)
        ]

        return StaffSchedulerGenerationConfig(
            startDate: startDate,
            weekCount: 1,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )
    }
}

struct ActiveScheduleSummary: Equatable, Sendable {
    var startDateISO: String
    var endDateISO: String
    var totalDays: Int
    var closedDays: Int
    var assignmentCount: Int
    var unfilledCount: Int

    init(schedule: ScheduleBlock) {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        let lastDate = sortedDays.last?.date ?? schedule.startDate

        startDateISO = DateMath.formatISODate(schedule.startDate)
        endDateISO = DateMath.formatISODate(lastDate)
        totalDays = sortedDays.count
        closedDays = sortedDays.filter(\.isClosed).count
        assignmentCount = sortedDays.reduce(0) { $0 + $1.assignments.count }
        unfilledCount = sortedDays.reduce(0) { runningTotal, day in
            runningTotal + day.assignments.filter(\.isUnfilled).count
        }
    }
}

struct ActiveScheduleMetadata: Equatable, Sendable {
    var source: ActiveScheduleSource
    var scheduleStartDateISO: String
    var scheduleWeekCount: Int
    var scheduleSpanDays: Int

    init(source: ActiveScheduleSource, schedule: ScheduleBlock) {
        self.source = source
        scheduleStartDateISO = DateMath.formatISODate(schedule.startDate)
        scheduleWeekCount = max(1, schedule.weeks)
        scheduleSpanDays = scheduleWeekCount * 7
    }
}

struct ActiveScheduleOverview: Equatable, Sendable {
    let savedStateLabel: String
    let sourceLabel: String
    let dateRangeLabel: String
    let attentionWeekSummaryLabel: String
    let staffingProgressLabel: String
    let assignmentFillProgressLabel: String
    let scheduleSpanLabel: String
    let dayBreakdownLabel: String
    let attentionSummaryLabel: String
    let assignmentSummaryLabel: String
    let hasAttentionItems: Bool

    init(source: ActiveScheduleSource, savedSchedule: SavedSchedule) {
        let schedule = savedSchedule.schedule
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        let lastDate = sortedDays.last?.date ?? schedule.startDate
        let openDays = sortedDays.filter { $0.isClosed == false }
        let closedDayCount = sortedDays.count - openDays.count
        let totalAssignmentCount = sortedDays.reduce(0) { $0 + $1.assignments.count }
        let unfilledAssignmentCount = sortedDays.reduce(0) { runningTotal, day in
            runningTotal + day.assignments.filter(\.isUnfilled).count
        }
        let alertAssignmentCount = sortedDays.reduce(0) { runningTotal, day in
            runningTotal + day.assignments.filter(\.isAlert).count
        }
        let fullyStaffedOpenDayCount = openDays.filter { day in
            day.assignments.isEmpty == false && day.assignments.allSatisfy { $0.isUnfilled == false }
        }.count
        let attentionDayCount = openDays.filter { day in
            day.assignments.contains(where: \.isUnfilled) || day.assignments.contains(where: \.isAlert)
        }.count
        let filledAssignmentCount = totalAssignmentCount - unfilledAssignmentCount
        let weekCount = max(1, schedule.weeks)
        let attentionWeekCount = Set(
            openDays.compactMap { day -> Int? in
                guard day.assignments.contains(where: \.isUnfilled) || day.assignments.contains(where: \.isAlert) else {
                    return nil
                }

                return DateMath.weekIndex(
                    for: day.date,
                    relativeTo: schedule.startDate,
                    weekStartsOn: ScheduleConstants.weekStartsOn
                )
            }
        ).count

        sourceLabel = activeScheduleSourceLabel(source)
        savedStateLabel = "\(sourceLabel) schedule • Saved \(DateMath.formatISODate(savedSchedule.savedAt))"
        dateRangeLabel = "\(DateMath.formatISODate(schedule.startDate)) to \(DateMath.formatISODate(lastDate))"
        attentionWeekSummaryLabel = makeAttentionWeekSummaryLabel(
            attentionWeekCount: attentionWeekCount,
            totalWeekCount: weekCount
        )
        staffingProgressLabel = "\(fullyStaffedOpenDayCount) of \(openDays.count) open days fully staffed"
        assignmentFillProgressLabel = "\(filledAssignmentCount) of \(totalAssignmentCount) assignments filled"
        scheduleSpanLabel = "\(weekCount) week(s) • \(weekCount * 7) day(s)"
        dayBreakdownLabel = [
            countLabel(openDays.count, singular: "open", plural: "open"),
            countLabel(closedDayCount, singular: "closed", plural: "closed"),
            countLabel(fullyStaffedOpenDayCount, singular: "fully staffed", plural: "fully staffed")
        ]
        .joined(separator: " • ")
        attentionSummaryLabel = [
            countLabel(attentionDayCount, singular: "attention day"),
            countLabel(unfilledAssignmentCount, singular: "unfilled", plural: "unfilled"),
            countLabel(alertAssignmentCount, singular: "alert")
        ]
        .joined(separator: " • ")
        assignmentSummaryLabel = "\(totalAssignmentCount) assignments • \(filledAssignmentCount) filled"
        hasAttentionItems = attentionDayCount > 0
    }
}

enum ActiveScheduleDayState: String, Equatable, Sendable {
    case open = "Open"
    case closed = "Closed"
}

struct ActiveScheduleAssignmentItem: Equatable, Sendable, Identifiable {
    let id: String
    let label: String
    let slotLabel: String
    let staffDisplayName: String
    let hoursText: String?
    let alertText: String?
    let statusLabels: [String]
    let isUnfilled: Bool

    init(assignment: Assignment) {
        id = assignment.id
        label = "\(assignment.role.rawValue) • \(assignment.staffName)"
        slotLabel = "\(assignment.role.rawValue) \(assignment.position + 1)"
        staffDisplayName = assignment.staffName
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

    private static func formattedHours(_ hours: Double) -> String {
        if hours.rounded() == hours {
            return "\(Int(hours))h"
        }

        return "\(hours.formatted(.number.precision(.fractionLength(1))))h"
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
        assignments = day.assignments.map(ActiveScheduleAssignmentItem.init)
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

private func countLabel(_ count: Int, singular: String, plural: String? = nil) -> String {
    if count == 1 {
        return "1 \(singular)"
    }

    return "\(count) \(plural ?? "\(singular)s")"
}

private func activeScheduleSourceLabel(_ source: ActiveScheduleSource) -> String {
    switch source {
    case .generated:
        "Generated"
    case .manual:
        "Manual"
    }
}

private func makeAttentionWeekSummaryLabel(attentionWeekCount: Int, totalWeekCount: Int) -> String {
    if attentionWeekCount == 0 {
        return "All \(totalWeekCount) weeks clear"
    }

    return "\(attentionWeekCount) of \(totalWeekCount) weeks need attention"
}

final class StaffSchedulerAppModel: ObservableObject {
    @Published private(set) var workspaceState: WorkspaceState
    @Published private(set) var isHydrated: Bool
    @Published private(set) var generationStartDate: Date
    @Published private(set) var generationWeekCount: Int

    private var coordinator: ScheduleWorkspaceCoordinator
    private let scheduleGenerator: ScheduleGenerator
    private var generationConfig: StaffSchedulerGenerationConfig

    init(
        coordinator: ScheduleWorkspaceCoordinator = ScheduleWorkspaceCoordinator(),
        scheduleGenerator: ScheduleGenerator = ScheduleGenerator(),
        generationConfig: StaffSchedulerGenerationConfig = .appDefault()
    ) {
        let normalizedConfig = StaffSchedulerGenerationConfig(
            startDate: generationConfig.startDate,
            weekCount: generationConfig.weekCount,
            dailyConstraints: generationConfig.dailyConstraints,
            staffPool: generationConfig.staffPool
        )
        self.coordinator = coordinator
        self.scheduleGenerator = scheduleGenerator
        self.generationConfig = normalizedConfig
        self.workspaceState = coordinator.workspaceState
        self.isHydrated = false
        self.generationStartDate = normalizedConfig.startDate
        self.generationWeekCount = normalizedConfig.weekCount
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

        return ActiveScheduleSummary(schedule: schedule)
    }

    var activeScheduleMetadata: ActiveScheduleMetadata? {
        guard
            let source = workspaceState.activeScheduleSource,
            let schedule = workspaceState.activeSchedule?.schedule
        else {
            return nil
        }

        return ActiveScheduleMetadata(source: source, schedule: schedule)
    }

    var activeScheduleOverview: ActiveScheduleOverview? {
        guard
            let source = workspaceState.activeScheduleSource,
            let savedSchedule = workspaceState.activeSchedule
        else {
            return nil
        }

        return ActiveScheduleOverview(source: source, savedSchedule: savedSchedule)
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

    func hydrate() throws {
        try coordinator.hydrateFromRepository()
        syncFromCoordinator()
        isHydrated = true
    }

    func generateSchedule() throws {
        let generatedSchedule = scheduleGenerator.generateScheduleBlock(
            startingAt: generationConfig.startDate,
            weekCount: generationConfig.weekCount,
            dailyConstraints: generationConfig.dailyConstraints,
            staffPool: generationConfig.staffPool
        )

        try coordinator.saveGeneratedSchedule(generatedSchedule)
        syncFromCoordinator()
    }

    func clearSchedules() throws {
        try coordinator.clearSchedules()
        syncFromCoordinator()
    }

    func updateGenerationStartDate(_ startDate: Date) {
        generationConfig.startDate = DateMath.startOfDay(startDate)
        generationStartDate = generationConfig.startDate
    }

    func updateGenerationWeekCount(_ weekCount: Int) {
        generationConfig.weekCount = max(1, weekCount)
        generationWeekCount = generationConfig.weekCount
    }

    private func syncFromCoordinator() {
        workspaceState = coordinator.workspaceState
    }
}
