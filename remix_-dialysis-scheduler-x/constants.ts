import { Staff, DailyConstraint, ShiftHoursConfig } from './types';

const getFirstMondayOfCurrentMonth = (): Date => {
  const now = new Date();
  const firstDay = new Date(now.getFullYear(), now.getMonth(), 1);
  const day = firstDay.getDay();
  const offset = day === 0 ? 1 : day === 1 ? 0 : 8 - day;
  return new Date(now.getFullYear(), now.getMonth(), 1 + offset, 0, 0, 0);
};

export const DEFAULT_START_DATE = getFirstMondayOfCurrentMonth();
export const DEFAULT_WEEKS = 6;

// 0 = Sun, 1 = Mon, ..., 6 = Sat
export const DEFAULT_CONSTRAINTS: DailyConstraint = {
  '1': [{ role: 'PCT', count: 6 }, { role: 'RN', count: 2 }], // Mon
  '2': [{ role: 'PCT', count: 3 }, { role: 'RN', count: 1 }], // Tue
  '3': [{ role: 'PCT', count: 6 }, { role: 'RN', count: 2 }], // Wed
  '4': [{ role: 'PCT', count: 3 }, { role: 'RN', count: 1 }], // Thu
  '5': [{ role: 'PCT', count: 6 }, { role: 'RN', count: 2 }], // Fri
  '6': [{ role: 'PCT', count: 3 }, { role: 'RN', count: 1 }], // Sat
  '0': [], // Sun (Closed)
};

export const DEFAULT_SHIFT_HOURS: ShiftHoursConfig = {
  'PCT': {
    1: 10.5,
    2: 10.5,
    3: 10.5,
    4: 10.5,
    5: 10.5,
    6: 10.5,
  },
  'RN': {
    1: 10.5,
    2: 10.5,
    3: 10.5
  }
};