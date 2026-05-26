import Foundation

struct Staff: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var name: String
    var role: Role
    var canOpen: Bool
    var canClose: Bool
    var isFloat: Bool
    var floatDays: [Weekday]
    var blockedDays: [Weekday]
    var unavailableDates: [Date]
    var requestedDaysOn: [RequestedDayOn]
    var preferences: StaffPreferences

    init(
        id: String,
        name: String,
        role: Role,
        canOpen: Bool = true,
        canClose: Bool = true,
        isFloat: Bool = false,
        floatDays: [Weekday] = [],
        blockedDays: [Weekday] = [],
        unavailableDates: [Date] = [],
        requestedDaysOn: [RequestedDayOn] = [],
        preferences: StaffPreferences = StaffPreferences()
    ) {
        self.id = id
        self.name = name
        self.role = role
        self.canOpen = canOpen
        self.canClose = canClose
        self.isFloat = isFloat
        self.floatDays = floatDays
        self.blockedDays = blockedDays
        self.unavailableDates = unavailableDates.map(DateMath.startOfDay)
        self.requestedDaysOn = requestedDaysOn
        self.preferences = preferences
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case role
        case canOpen
        case canClose
        case isFloat
        case floatDays
        case blockedDays
        case unavailableDates
        case requestedDaysOn
        case preferences
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        role = try container.decode(Role.self, forKey: .role)
        canOpen = try container.decodeIfPresent(Bool.self, forKey: .canOpen) ?? true
        canClose = try container.decodeIfPresent(Bool.self, forKey: .canClose) ?? true
        isFloat = try container.decodeIfPresent(Bool.self, forKey: .isFloat) ?? false
        floatDays = try container.decodeIfPresent([Weekday].self, forKey: .floatDays) ?? []
        blockedDays = try container.decodeIfPresent([Weekday].self, forKey: .blockedDays) ?? []
        requestedDaysOn = try container.decodeIfPresent([RequestedDayOn].self, forKey: .requestedDaysOn) ?? []
        preferences = try container.decodeIfPresent(StaffPreferences.self, forKey: .preferences) ?? StaffPreferences()

        let encodedDates = try container.decodeIfPresent([String].self, forKey: .unavailableDates) ?? []
        unavailableDates = try encodedDates.map(DateMath.parseISODate)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(role, forKey: .role)
        try container.encode(canOpen, forKey: .canOpen)
        try container.encode(canClose, forKey: .canClose)
        try container.encode(isFloat, forKey: .isFloat)
        try container.encode(floatDays, forKey: .floatDays)
        try container.encode(blockedDays, forKey: .blockedDays)
        try container.encode(unavailableDates.map(DateMath.formatISODate), forKey: .unavailableDates)
        try container.encode(requestedDaysOn, forKey: .requestedDaysOn)
        try container.encode(preferences, forKey: .preferences)
    }

    func requestedDay(on date: Date) -> RequestedDayOn? {
        let normalizedDate = DateMath.startOfDay(date)
        return requestedDaysOn.first { DateMath.startOfDay($0.date) == normalizedDate }
    }

    func hasRequestedDay(on date: Date) -> Bool {
        requestedDay(on: date) != nil
    }

    func hasPTO(on date: Date) -> Bool {
        let normalizedDate = DateMath.startOfDay(date)
        return unavailableDates.contains(where: { DateMath.startOfDay($0) == normalizedDate })
    }

    mutating func setPTO(_ date: Date, isEnabled: Bool) {
        let normalizedDate = DateMath.startOfDay(date)

        if isEnabled {
            guard hasPTO(on: normalizedDate) == false else {
                return
            }

            unavailableDates.append(normalizedDate)
            unavailableDates.sort()
            return
        }

        unavailableDates.removeAll { DateMath.startOfDay($0) == normalizedDate }
    }

    mutating func setBlockedDay(_ weekday: Weekday, isEnabled: Bool) {
        if isEnabled {
            guard blockedDays.contains(weekday) == false else {
                return
            }

            blockedDays.append(weekday)
            blockedDays.sort(by: { $0.rawValue < $1.rawValue })
            return
        }

        blockedDays.removeAll { $0 == weekday }
    }

    mutating func setFloatDay(_ weekday: Weekday, isEnabled: Bool) {
        if isEnabled {
            guard floatDays.contains(weekday) == false else {
                return
            }

            floatDays.append(weekday)
            floatDays.sort(by: { $0.rawValue < $1.rawValue })
            return
        }

        floatDays.removeAll { $0 == weekday }
    }

    mutating func setRequestedDay(on date: Date, shiftPreference: RequestedShiftPreference) {
        let normalizedDate = DateMath.startOfDay(date)

        if let existingIndex = requestedDaysOn.firstIndex(where: {
            DateMath.startOfDay($0.date) == normalizedDate
        }) {
            requestedDaysOn[existingIndex].shiftPreference = shiftPreference
            return
        }

        requestedDaysOn.append(RequestedDayOn(date: normalizedDate, shiftPreference: shiftPreference))
        requestedDaysOn.sort(by: { $0.date < $1.date })
    }

    mutating func removeRequestedDay(on date: Date) {
        let normalizedDate = DateMath.startOfDay(date)
        requestedDaysOn.removeAll { DateMath.startOfDay($0.date) == normalizedDate }
    }
}
