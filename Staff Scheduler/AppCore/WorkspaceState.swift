import Foundation

enum ActiveScheduleSource: String, Codable, Equatable, Sendable {
    case generated
    case manual
}

struct WorkspaceState: Codable, Equatable, Sendable {
    var generatedSchedule: SavedSchedule?
    var manualSchedule: SavedSchedule?

    init(
        generatedSchedule: SavedSchedule? = nil,
        manualSchedule: SavedSchedule? = nil
    ) {
        self.generatedSchedule = generatedSchedule
        self.manualSchedule = manualSchedule
    }

    static let empty = WorkspaceState()

    var activeScheduleSource: ActiveScheduleSource? {
        if manualSchedule != nil {
            return .manual
        }

        if generatedSchedule != nil {
            return .generated
        }

        return nil
    }

    var activeSchedule: SavedSchedule? {
        manualSchedule ?? generatedSchedule
    }

    mutating func applyGeneratedSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) {
        generatedSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
    }

    mutating func applyManualSchedule(_ schedule: ScheduleBlock, savedAt: Date = Date()) {
        manualSchedule = SavedSchedule(schedule: schedule, savedAt: savedAt)
    }

    mutating func clearSchedules() {
        generatedSchedule = nil
        manualSchedule = nil
    }
}
