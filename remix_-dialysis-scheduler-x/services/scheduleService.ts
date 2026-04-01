import { db } from '../database';
import { SavedSchedule, ScheduleBlock } from '../types';

export const scheduleService = {
    async getSavedSchedule(): Promise<SavedSchedule | undefined> {
        return await db.savedSchedules.get('current');
    },

    async saveScheduleLocally(schedule: ScheduleBlock): Promise<string> {
        const saved: SavedSchedule = {
            id: 'current',
            schedule,
            updatedAt: new Date().toISOString()
        };
        return await db.savedSchedules.put(saved);
    },

    async clearSavedSchedule(): Promise<void> {
        await db.savedSchedules.delete('current');
    }
};
