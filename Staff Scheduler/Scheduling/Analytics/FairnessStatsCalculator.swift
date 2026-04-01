import Foundation

struct StaffFairnessReport: Equatable, Sendable {
    var staffID: String
    var staffName: String
    var role: Role
    var totalAssignments: Int
    var saturdayAssignments: Int
    var weeklyAssignments: [Int]
}

struct FairnessStatsReport: Equatable, Sendable {
    var weekCount: Int
    var staffReports: [StaffFairnessReport]
    var totalFilledAssignments: Int
    var totalUnfilledAssignments: Int
}

struct FairnessStatsCalculator {
    func calculate(
        scheduleBlock: ScheduleBlock,
        staffPool: [Staff],
        weekStartsOn: Weekday = ScheduleConstants.weekStartsOn
    ) -> FairnessStatsReport {
        var runningStats = RunningScheduleStats()
        var totalUnfilledAssignments = 0
        var metadataByStaffID: [String: (name: String, role: Role)] = [:]

        for staff in staffPool {
            metadataByStaffID[staff.id] = (name: staff.name, role: staff.role)
        }

        for daySchedule in scheduleBlock.days {
            let weekIndex = DateMath.weekIndex(
                for: daySchedule.date,
                relativeTo: scheduleBlock.startDate,
                weekStartsOn: weekStartsOn
            )

            for assignment in daySchedule.assignments {
                guard !assignment.isUnfilled else {
                    totalUnfilledAssignments += 1
                    continue
                }

                if metadataByStaffID[assignment.staffId] == nil {
                    metadataByStaffID[assignment.staffId] = (
                        name: assignment.staffName,
                        role: assignment.role
                    )
                }

                runningStats.recordAssignment(
                    staffID: assignment.staffId,
                    date: daySchedule.date,
                    weekday: daySchedule.dayOfWeek,
                    weekIndex: weekIndex
                )
            }
        }

        let weekCount = max(0, scheduleBlock.weeks)
        let sortedStaffIDs = metadataByStaffID.keys.sorted { lhs, rhs in
            guard let lhsMetadata = metadataByStaffID[lhs],
                  let rhsMetadata = metadataByStaffID[rhs]
            else {
                return lhs < rhs
            }

            if lhsMetadata.role != rhsMetadata.role {
                return lhsMetadata.role.rawValue < rhsMetadata.role.rawValue
            }

            if lhsMetadata.name != rhsMetadata.name {
                return lhsMetadata.name < rhsMetadata.name
            }

            return lhs < rhs
        }

        let staffReports = sortedStaffIDs.compactMap { staffID -> StaffFairnessReport? in
            guard let metadata = metadataByStaffID[staffID] else {
                return nil
            }

            return StaffFairnessReport(
                staffID: staffID,
                staffName: metadata.name,
                role: metadata.role,
                totalAssignments: runningStats.totalShifts(for: staffID),
                saturdayAssignments: runningStats.saturdayShifts(for: staffID),
                weeklyAssignments: (0..<weekCount).map { weekIndex in
                    runningStats.shifts(for: staffID, weekIndex: weekIndex)
                }
            )
        }

        return FairnessStatsReport(
            weekCount: weekCount,
            staffReports: staffReports,
            totalFilledAssignments: staffReports.reduce(0) { $0 + $1.totalAssignments },
            totalUnfilledAssignments: totalUnfilledAssignments
        )
    }
}
