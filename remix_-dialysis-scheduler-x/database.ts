import Dexie, { Table } from 'dexie';
import { Staff, GlobalSettings, SavedSchedule } from './types';

export class SchedulerDatabase extends Dexie {
  staff!: Table<Staff, string>;
  settings!: Table<GlobalSettings, string>;
  savedSchedules!: Table<SavedSchedule, string>;

  constructor() {
    super('SchedulerDatabase');
    this.version(1).stores({
      staff: 'id, name, role',
      scheduleAssignments: 'id, staffId, date' // legacy, not actively used but kept for migration if needed
    });
    this.version(2).stores({
      staff: 'id, name, role',
      settings: 'id',
      savedSchedules: 'id'
    });
  }
}

export const db = new SchedulerDatabase();
