import Foundation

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
            labels.append(analyticsCountLabel(unfilledSlots, singular: "unfilled", plural: "unfilled"))
        }

        if availabilityLimitedShortage > 0 {
            labels.append("\(availabilityLimitedShortage) availability-limited")
        }

        if assignmentGap > 0 {
            labels.append("\(assignmentGap) assignment gap")
        }

        if assignmentAlertCount > 0 {
            labels.append(analyticsCountLabel(assignmentAlertCount, singular: "alert"))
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
            parts.append(analyticsCountLabel(unfilledSlots, singular: "slot", plural: "slots") + " unfilled")
        }

        if availabilityLimitedShortage > 0 {
            parts.append("\(availabilityLimitedShortage) limited by availability")
        }

        if assignmentGap > 0 {
            parts.append("\(assignmentGap) still assignable")
        }

        if assignmentAlertCount > 0 {
            parts.append(analyticsCountLabel(assignmentAlertCount, singular: "assignment alert"))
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
        analyticsCountLabel(shortageCount, singular: "unfilled", plural: "unfilled")
    }

    var availabilityLimitedSummaryLabel: String {
        analyticsCountLabel(
            availabilityLimitedShortageCount,
            singular: "availability-limited",
            plural: "availability-limited"
        )
    }

    var assignmentGapSummaryLabel: String {
        analyticsCountLabel(assignmentGapCount, singular: "assignable gap")
    }

    var attentionSummaryLabel: String {
        analyticsCountLabel(attentionDayCount, singular: "attention day")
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

struct ActiveScheduleAnalyticsService {
    private let fairnessStatsCalculator: FairnessStatsCalculator
    private let coverageValidator: CoverageValidator

    init(
        fairnessStatsCalculator: FairnessStatsCalculator = FairnessStatsCalculator(),
        coverageValidator: CoverageValidator = CoverageValidator()
    ) {
        self.fairnessStatsCalculator = fairnessStatsCalculator
        self.coverageValidator = coverageValidator
    }

    func makeAnalytics(workspaceState: WorkspaceState) -> ActiveScheduleAnalytics? {
        guard let schedule = workspaceState.activeSchedule?.schedule else {
            return nil
        }

        return makeAnalytics(
            schedule: schedule,
            dailyConstraints: workspaceState.settings.dailyConstraints,
            staffPool: workspaceState.staff
        )
    }

    func makeAnalytics(
        schedule: ScheduleBlock,
        dailyConstraints: [DailyConstraint],
        staffPool: [Staff]
    ) -> ActiveScheduleAnalytics {
        let fairnessReport = fairnessStatsCalculator.calculate(
            scheduleBlock: schedule,
            staffPool: staffPool
        )
        let coverageReport = coverageValidator.validate(
            scheduleBlock: schedule,
            dailyConstraints: dailyConstraints,
            staffPool: staffPool
        )

        return ActiveScheduleAnalytics(
            schedule: schedule,
            fairnessReport: fairnessReport,
            coverageReport: coverageReport
        )
    }

    func makeAttentionPanel(workspaceState: WorkspaceState) -> ActiveScheduleAttentionPanel? {
        guard let analytics = makeAnalytics(workspaceState: workspaceState) else {
            return nil
        }

        return makeAttentionPanel(analytics: analytics)
    }

    func makeAttentionPanel(analytics: ActiveScheduleAnalytics) -> ActiveScheduleAttentionPanel {
        ActiveScheduleAttentionPanel(analytics: analytics)
    }
}

private func analyticsCountLabel(_ count: Int, singular: String, plural: String? = nil) -> String {
    if count == 1 {
        return "1 \(singular)"
    }

    return "\(count) \(plural ?? "\(singular)s")"
}
