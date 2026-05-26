import Foundation

struct RNWeeklyDistributionValidationReport: Equatable, Sendable {
    let invalidWeekIndices: [Int]

    var isAcceptable: Bool {
        invalidWeekIndices.isEmpty
    }
}

struct RNWeeklyDistributionValidator {
    private let preferredWeeklyRNShiftCount: Int

    init(preferredWeeklyRNShiftCount: Int = 3) {
        self.preferredWeeklyRNShiftCount = preferredWeeklyRNShiftCount
    }

    func validate(schedule: ScheduleBlock, staffPool: [Staff]) -> RNWeeklyDistributionValidationReport {
        let rnStaffIDs = staffPool
            .filter { $0.role == .rn }
            .map(\.id)

        guard rnStaffIDs.count > 1 else {
            return RNWeeklyDistributionValidationReport(invalidWeekIndices: [])
        }

        var stats = RunningScheduleStats()

        for daySchedule in schedule.days {
            let weekIndex = DateMath.weekIndex(
                for: daySchedule.date,
                relativeTo: schedule.startDate,
                weekStartsOn: ScheduleConstants.weekStartsOn
            )

            for assignment in daySchedule.assignments {
                guard !assignment.isUnfilled else {
                    continue
                }
                guard assignment.role == .rn else {
                    continue
                }
                guard assignment.isLocked == false else {
                    continue
                }

                stats.recordAssignment(
                    staffID: assignment.staffId,
                    date: daySchedule.date,
                    weekday: daySchedule.dayOfWeek,
                    weekIndex: weekIndex
                )
            }
        }

        let computedWeekCount = max(
            schedule.weeks,
            schedule.days
                .map {
                    DateMath.weekIndex(
                        for: $0.date,
                        relativeTo: schedule.startDate,
                        weekStartsOn: ScheduleConstants.weekStartsOn
                    ) + 1
                }
                .max() ?? 0
        )

        let invalidWeekIndices = (0..<computedWeekCount).filter { weekIndex in
            let weeklyShiftCounts = rnStaffIDs.map { stats.shifts(for: $0, weekIndex: weekIndex) }
            guard let maximumShiftCount = weeklyShiftCounts.max(),
                  let minimumShiftCount = weeklyShiftCounts.min() else {
                return false
            }

            return maximumShiftCount > preferredWeeklyRNShiftCount &&
                minimumShiftCount < preferredWeeklyRNShiftCount
        }

        return RNWeeklyDistributionValidationReport(invalidWeekIndices: invalidWeekIndices)
    }
}
