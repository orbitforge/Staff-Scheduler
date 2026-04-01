import { db } from '../database';
import { GlobalSettings } from '../types';

export const settingsService = {
    async getSettings(): Promise<GlobalSettings | undefined> {
        return await db.settings.get('default');
    },

    async saveSettings(settings: Omit<GlobalSettings, 'id'>): Promise<string> {
        const fullSettings: GlobalSettings = {
            ...settings,
            id: 'default'
        };
        return await db.settings.put(fullSettings);
    }
};
