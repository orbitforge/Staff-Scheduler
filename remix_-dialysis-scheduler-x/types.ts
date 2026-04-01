
export type Role = 'RN' | 'PCT';

export interface StaffPreferences {
  maximizeSaturdays?: boolean;
  wantExtraShifts?: boolean;
  preferThreeDays?: boolean; // New: Prefers max 3 days per week
  preferFourDaysInARow?: boolean; // New: Prefers 4 consecutive days when working
  maxTwoConsecutive?: boolean; // New: Prefers not to work more than 2 days in a row
}

export interface RequestedDayOn {
  date: string; // 'YYYY-MM-DD'
  preference: 'open' | 'close' | 'any';
}

export interface Staff {
  id: string;
  name: string;
  role: Role;
  color: string;
  unavailableDates: string[]; // ISO date strings 'YYYY-MM-DD'
  blockedDays: number[]; // 0=Sun, 1=Mon...
  isFloat: boolean;
  floatDays: number[]; // Days they MUST work if they are float
  canOpen?: boolean; // Can work position 1 (PCT Only)
  canClose?: boolean; // Can work position 6 (PCT Only)
  preferences: StaffPreferences;
  requestedDaysOn?: RequestedDayOn[]; // Days they request to work
}

export interface ShiftConstraint {
  role: Role;
  count: number;
}

export interface DailyConstraint {
  [key: string]: ShiftConstraint[]; // e.g., 'Mon': [{role: 'PCT', count: 6}]
}

// Maps Role -> Position -> Hours (e.g. PCT: { 1: 13.5, 2: 12 })
export interface ShiftHoursConfig {
  [role: string]: {
    [position: number]: number;
  };
}

export interface Assignment {
  id: string;
  staffId: string;
  role: Role;
  position: number;
  label: string; // "PCT 1", "RN 1", etc.
  hours: number;
  isAlert?: boolean;
  alertMessage?: string;
}

export interface DaySchedule {
  date: Date;
  assignments: Assignment[];
  isClosed: boolean;
}

export interface ScheduleBlock {
  startDate: Date;
  weeks: number;
  days: DaySchedule[];
}

export interface WeeklyStats {
  weekNumber: number;
  shiftCount: number;
  hours: number;
  saturdayCount: number;
}

export interface FairnessStats {
  staffId: string;
  name: string;
  role: Role;
  totalShifts: number;
  totalHours: number;
  saturdays: number;
  pct1Count: number; // Position 1
  pct6Count: number; // Position 6
  weeklyBreakdown: WeeklyStats[];
}

export interface CoverageIssue {
  date: Date;
  role: Role;
  required: number;
  available: number;
  missing: number;
  staffOnPTO: string[]; // Names of staff who specifically requested this date off
  staffBlocked: string[]; // Names of staff blocked by recurring constraints (e.g. No Tuesdays)
}

export interface GlobalSettings {
  id: string; // "default"
  startDate: string; // ISO string to store in DB
  constraints: DailyConstraint;
  shiftHours: ShiftHoursConfig;
}

export interface SavedSchedule {
  id: string; // "current"
  schedule: ScheduleBlock;
  updatedAt: string;
}
