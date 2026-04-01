import { db } from '../database';
import { Staff } from '../types';

export const staffService = {
  async getAllStaff(): Promise<Staff[]> {
    return await db.staff.toArray();
  },

  async getStaffById(id: string): Promise<Staff | undefined> {
    return await db.staff.get(id);
  },

  async addStaff(staff: Staff): Promise<string> {
    return await db.staff.add(staff);
  },

  async updateStaff(staff: Staff): Promise<string> {
    return await db.staff.put(staff);
  },

  async deleteStaff(id: string): Promise<void> {
    return await db.staff.delete(id);
  },

  async bulkPutStaff(staffList: Staff[]): Promise<string> {
    return await db.staff.bulkPut(staffList);
  },

  async clearStaff(): Promise<void> {
    return await db.staff.clear();
  },

  async exportStaffJson(): Promise<string> {
    const staff = await this.getAllStaff();
    return JSON.stringify(staff, null, 2);
  },

  async importStaffJson(jsonString: string): Promise<void> {
    try {
      const data = JSON.parse(jsonString);
      if (!Array.isArray(data)) {
        throw new Error('Imported data must be an array of staff objects.');
      }
      
      // Basic validation
      const isValid = data.every(item => 
        item.id && typeof item.id === 'string' &&
        item.name && typeof item.name === 'string' &&
        item.role && typeof item.role === 'string'
      );

      if (!isValid) {
        throw new Error('Invalid staff data format. Missing required fields (id, name, role).');
      }

      await db.transaction('rw', db.staff, async () => {
        await db.staff.clear();
        await db.staff.bulkAdd(data);
      });
    } catch (error) {
      console.error('Failed to import staff:', error);
      throw error;
    }
  }
};
