import Foundation

struct ActiveScheduleSummary: Equatable, Sendable {
    let startDateISO: String
    let endDateISO: String
    let totalDays: Int
    let closedDays: Int
    let assignmentCount: Int
    let unfilledCount: Int
}

struct ActiveScheduleMetadata: Equatable, Sendable {
    let source: ActiveScheduleSource
    let scheduleStartDateISO: String
    let scheduleWeekCount: Int
    let scheduleSpanDays: Int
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
}

struct ActiveScheduleProjectionService {
    func makeSummary(schedule: ScheduleBlock) -> ActiveScheduleSummary {
        let sortedDays = schedule.days.sorted(by: { $0.date < $1.date })
        let lastDate = sortedDays.last?.date ?? schedule.startDate

        return ActiveScheduleSummary(
            startDateISO: DateMath.formatISODate(schedule.startDate),
            endDateISO: DateMath.formatISODate(lastDate),
            totalDays: sortedDays.count,
            closedDays: sortedDays.filter(\.isClosed).count,
            assignmentCount: sortedDays.reduce(0) { $0 + $1.assignments.count },
            unfilledCount: sortedDays.reduce(0) { runningTotal, day in
                runningTotal + day.assignments.filter(\.isUnfilled).count
            }
        )
    }

    func makeMetadata(source: ActiveScheduleSource, schedule: ScheduleBlock) -> ActiveScheduleMetadata {
        let weekCount = max(1, schedule.weeks)

        return ActiveScheduleMetadata(
            source: source,
            scheduleStartDateISO: DateMath.formatISODate(schedule.startDate),
            scheduleWeekCount: weekCount,
            scheduleSpanDays: weekCount * 7
        )
    }

    func makeOverview(source: ActiveScheduleSource, savedSchedule: SavedSchedule) -> ActiveScheduleOverview {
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
        let sourceLabel = projectionSourceLabel(source)

        return ActiveScheduleOverview(
            savedStateLabel: "\(sourceLabel) schedule • Saved \(DateMath.formatISODate(savedSchedule.savedAt))",
            sourceLabel: sourceLabel,
            dateRangeLabel: "\(DateMath.formatISODate(schedule.startDate)) to \(DateMath.formatISODate(lastDate))",
            attentionWeekSummaryLabel: projectionAttentionWeekSummaryLabel(
                attentionWeekCount: attentionWeekCount,
                totalWeekCount: weekCount
            ),
            staffingProgressLabel: "\(fullyStaffedOpenDayCount) of \(openDays.count) open days fully staffed",
            assignmentFillProgressLabel: "\(filledAssignmentCount) of \(totalAssignmentCount) assignments filled",
            scheduleSpanLabel: "\(weekCount) week(s) • \(weekCount * 7) day(s)",
            dayBreakdownLabel: [
                projectionCountLabel(openDays.count, singular: "open", plural: "open"),
                projectionCountLabel(closedDayCount, singular: "closed", plural: "closed"),
                projectionCountLabel(fullyStaffedOpenDayCount, singular: "fully staffed", plural: "fully staffed")
            ]
            .joined(separator: " • "),
            attentionSummaryLabel: [
                projectionCountLabel(attentionDayCount, singular: "attention day"),
                projectionCountLabel(unfilledAssignmentCount, singular: "unfilled", plural: "unfilled"),
                projectionCountLabel(alertAssignmentCount, singular: "alert")
            ]
            .joined(separator: " • "),
            assignmentSummaryLabel: "\(totalAssignmentCount) assignments • \(filledAssignmentCount) filled",
            hasAttentionItems: attentionDayCount > 0
        )
    }
}

private func projectionSourceLabel(_ source: ActiveScheduleSource) -> String {
    switch source {
    case .generated:
        "Generated"
    case .manual:
        "Manual"
    }
}

private func projectionAttentionWeekSummaryLabel(attentionWeekCount: Int, totalWeekCount: Int) -> String {
    if attentionWeekCount == 0 {
        return "All \(totalWeekCount) weeks clear"
    }

    return "\(attentionWeekCount) of \(totalWeekCount) weeks need attention"
}

private func projectionCountLabel(_ count: Int, singular: String, plural: String? = nil) -> String {
    let resolvedPlural = plural ?? singular + "s"
    return "\(count) \(count == 1 ? singular : resolvedPlural)"
}
