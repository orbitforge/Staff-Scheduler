import { ScheduleBlock, Staff } from '../types';
import { format, parse, isValid } from 'date-fns';

// --- Schedule Export ---

export const exportScheduleToCSV = (schedule: ScheduleBlock, staffList: Staff[]) => {
  // Headers
  let csvContent = "Date,Day,Role,Position,Staff Name,Hours,Shift Label\n";

  schedule.days.forEach(day => {
    const dateStr = format(day.date, 'yyyy-MM-dd');
    const dayStr = format(day.date, 'EEEE');

    // Sort assignments by role then position
    const sortedAssignments = [...day.assignments].sort((a, b) => {
      if (a.role !== b.role) return a.role.localeCompare(b.role);
      return a.position - b.position;
    });

    sortedAssignments.forEach(assign => {
      const staffMember = staffList.find(s => s.id === assign.staffId);
      const staffName = staffMember ? staffMember.name : "UNFILLED";

      const row = [
        dateStr,
        dayStr,
        assign.role,
        assign.position,
        `"${staffName}"`, // Quote name to handle potential commas
        assign.hours,
        assign.label
      ].join(",");
      csvContent += row + "\n";
    });
  });

  downloadFile(csvContent, `schedule_export_${format(new Date(), 'yyyy-MM-dd')}.csv`);
};

// --- Staff Roster & Time Off Export/Import ---

export const downloadStaffTemplate = () => {
  const template: Staff[] = [
    {
      id: "staff-template-1",
      name: "John Doe",
      role: "PCT",
      color: "bg-blue-100 text-blue-900 border-blue-300",
      unavailableDates: ["2025-03-10", "2025-03-11"],
      blockedDays: [0, 2],
      isFloat: false,
      floatDays: [],
      canOpen: true,
      canClose: true,
      preferences: {
        maximizeSaturdays: false,
        wantExtraShifts: true,
        preferThreeDays: false
      },
      requestedDaysOn: [
        { date: "2025-03-12", preference: "any" },
        { date: "2025-03-13", preference: "open" }
      ]
    }
  ];

  downloadFile(JSON.stringify(template, null, 2), "staff_roster_template.json", "application/json");
};

export const exportStaffToJSON = (staffList: Staff[]) => {
  downloadFile(JSON.stringify(staffList, null, 2), `staff_roster_export_${format(new Date(), 'yyyy-MM-dd')}.json`, "application/json");
};

export const parseStaffJSON = (jsonText: string): { updatedStaff: Staff[], errors: string[] } => {
  const errors: string[] = [];
  let newStaffList: Staff[] = [];

  try {
    const parsedData = JSON.parse(jsonText);

    if (!Array.isArray(parsedData)) {
      errors.push("Invalid JSON format: Expected an array of staff members.");
      return { updatedStaff: [], errors };
    }

    const colors = [
      'bg-blue-100 text-blue-900 border-blue-300',
      'bg-emerald-100 text-emerald-900 border-emerald-300',
      'bg-purple-100 text-purple-900 border-purple-300',
      'bg-amber-100 text-amber-900 border-amber-300',
      'bg-pink-100 text-pink-900 border-pink-300',
      'bg-cyan-100 text-cyan-900 border-cyan-300',
      'bg-rose-100 text-rose-900 border-rose-300',
      'bg-violet-100 text-violet-900 border-violet-300',
    ];

    parsedData.forEach((item: any, index: number) => {
      if (!item.name || (item.role !== 'RN' && item.role !== 'PCT')) {
        errors.push(`Item ${index + 1}: Invalid name or role.`);
        return;
      }

      // Validate dates
      const unavailableDates: string[] = [];
      if (Array.isArray(item.unavailableDates)) {
        item.unavailableDates.forEach((dateStr: string) => {
          const parsedDate = parse(dateStr, 'yyyy-MM-dd', new Date());
          if (isValid(parsedDate)) {
            unavailableDates.push(format(parsedDate, 'yyyy-MM-dd'));
          } else {
            errors.push(`Item ${index + 1}: Invalid date format "${dateStr}". Use YYYY-MM-DD.`);
          }
        });
      }

      // Validate requested days on
      const requestedDaysOn: any[] = [];
      if (Array.isArray(item.requestedDaysOn)) {
        item.requestedDaysOn.forEach((req: any) => {
          if (req && req.date) {
            const parsedDate = parse(req.date, 'yyyy-MM-dd', new Date());
            if (isValid(parsedDate)) {
              requestedDaysOn.push({
                date: format(parsedDate, 'yyyy-MM-dd'),
                preference: ['open', 'close', 'any'].includes(req.preference) ? req.preference : 'any'
              });
            } else {
              errors.push(`Item ${index + 1}: Invalid requested date format "${req.date}". Use YYYY-MM-DD.`);
            }
          }
        });
      }

      newStaffList.push({
        id: item.id || `staff-${Date.now()}-${index}`,
        name: item.name,
        role: item.role,
        color: item.color || colors[newStaffList.length % colors.length],
        unavailableDates,
        blockedDays: Array.isArray(item.blockedDays) ? item.blockedDays : [],
        isFloat: !!item.isFloat,
        floatDays: Array.isArray(item.floatDays) ? item.floatDays : [],
        canOpen: item.canOpen !== false,
        canClose: item.canClose !== false,
        preferences: {
          maximizeSaturdays: !!item.preferences?.maximizeSaturdays,
          wantExtraShifts: !!item.preferences?.wantExtraShifts,
          preferThreeDays: !!item.preferences?.preferThreeDays
        },
        requestedDaysOn
      });
    });

  } catch (e) {
    errors.push("Failed to parse JSON file. Please ensure it is valid JSON.");
  }

  if (newStaffList.length > 0) {
    errors.unshift(`Successfully imported ${newStaffList.length} staff members.`);
  }

  return { updatedStaff: newStaffList, errors };
};

// --- Full Schedule Export/Import ---

export const exportFullScheduleJSON = (schedule: ScheduleBlock) => {
  downloadFile(JSON.stringify(schedule, null, 2), `full_schedule_export_${format(new Date(), 'yyyy-MM-dd')}.json`, "application/json");
};

export const parseFullScheduleJSON = (jsonText: string): { schedule: ScheduleBlock | null, errors: string[] } => {
  const errors: string[] = [];
  try {
    const parsedData = JSON.parse(jsonText);

    if (!parsedData.startDate || !parsedData.weeks || !Array.isArray(parsedData.days)) {
      errors.push("Invalid JSON format: Missing required schedule properties (startDate, weeks, days).");
      return { schedule: null, errors };
    }

    const startDate = new Date(parsedData.startDate);
    if (!isValid(startDate)) {
      errors.push("Invalid JSON format: Invalid startDate.");
      return { schedule: null, errors };
    }

    const days = parsedData.days.map((d: any, index: number) => {
      const date = new Date(d.date);
      if (!isValid(date)) {
        errors.push(`Day ${index}: Invalid date format.`);
      }
      return {
        ...d,
        date
      };
    });

    if (errors.length > 0) {
      return { schedule: null, errors };
    }

    const schedule: ScheduleBlock = {
      startDate,
      weeks: parsedData.weeks,
      days
    };

    return { schedule, errors: [] };

  } catch (e) {
    errors.push("Failed to parse JSON file. Please ensure it is valid JSON.");
    return { schedule: null, errors };
  }
};

// --- Helper ---

const downloadFile = (content: string, filename: string, contentType: string = 'text/csv;charset=utf-8;') => {
  const blob = new Blob([content], { type: contentType });
  const link = document.createElement("a");
  if (link.download !== undefined) {
    const url = URL.createObjectURL(blob);
    link.setAttribute("href", url);
    link.setAttribute("download", filename);
    link.style.visibility = 'hidden';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  }
};
