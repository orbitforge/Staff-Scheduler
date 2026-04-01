import { Staff, ScheduleBlock, DaySchedule, Assignment, DailyConstraint, FairnessStats, ShiftHoursConfig, CoverageIssue } from '../types';
import { addDays, getDay, isSameDay, startOfDay, format, differenceInCalendarWeeks } from 'date-fns';

// Helper to calculate stats from a partial or full schedule
const calculateRunningStats = (days: DaySchedule[], staffList: Staff[], weeks: number) => {
  const stats: Record<string, {
    total: number;
    totalHours: number;
    sats: number;
    pct1: number;
    pct6: number;
    lastWorked: number;
    currentStreak: number;
    weeklyCounts: number[];
    weeklyHours: number[];
    lastSaturdayIndex: number;
  }> = {};

  staffList.forEach(s => {
    stats[s.id] = {
      total: 0,
      totalHours: 0,
      sats: 0,
      pct1: 0,
      pct6: 0,
      lastWorked: -1,
      currentStreak: 0,
      weeklyCounts: new Array(weeks).fill(0),
      weeklyHours: new Array(weeks).fill(0),
      lastSaturdayIndex: -1
    };
  });

  days.forEach((day, dayIndex) => {
    if (!day || !day.assignments) return;

    const weekIdx = Math.floor(dayIndex / 7);
    const isSaturday = getDay(day.date) === 6;
    const workersToday = new Set<string>();

    day.assignments.forEach(a => {
      if (a.staffId === 'unfilled') return;

      workersToday.add(a.staffId);
      const s = stats[a.staffId];
      if (s) {
        s.total++;
        s.totalHours += (a.hours || 0);
        if (isSaturday) {
          s.sats++;
          s.lastSaturdayIndex = dayIndex;
        }
        if (a.role === 'PCT' && a.position === 1) s.pct1++;
        if (a.role === 'PCT' && a.position === 6) s.pct6++;
        s.lastWorked = dayIndex;
        if (weekIdx < s.weeklyCounts.length) {
          s.weeklyCounts[weekIdx]++;
          s.weeklyHours[weekIdx] += (a.hours || 0);
        }
      }
    });

    // Update streaks
    staffList.forEach(s => {
      if (workersToday.has(s.id)) {
        stats[s.id].currentStreak = (stats[s.id].currentStreak || 0) + 1;
      } else {
        stats[s.id].currentStreak = 0;
      }
    });
  });

  return stats;
};

// Core weight calculation logic
const calculateWeight = (
  s: Staff,
  dayIndex: number,
  isSat: boolean,
  rolePos: number | undefined,
  currentStats: any,
  dayOfWeek: number,
  constraints: DailyConstraint,
  date: Date
) => {
  let weight = 0;
  const weekIdx = Math.floor(dayIndex / 7);
  const currentWeekCount = currentStats[s.id].weeklyCounts[weekIdx];
  const currentWeeklyHours = currentStats[s.id].weeklyHours[weekIdx] || 0;
  const totalHours = currentStats[s.id].totalHours || 0;
  const satCount = currentStats[s.id].sats;

  // --- Float Logic ---
  // If staff is float and today is one of their days, priority #1
  if (s.isFloat && s.floatDays.includes(dayOfWeek)) {
    return 200000 + Math.random(); // Massive weight to ensure assignment
  }

  // --- Requested Days On Logic ---
  const dateStr = format(date, 'yyyy-MM-dd');
  const requestedDay = (s.requestedDaysOn || []).find(r => r.date === dateStr);
  const isTTS = dayOfWeek === 2 || dayOfWeek === 4 || dayOfWeek === 6;
  const closerPos = isTTS ? 3 : 6;

  if (requestedDay) {
    if (requestedDay.preference === 'any') {
      weight += 150000; // Very high priority
    } else if (requestedDay.preference === 'open' && rolePos === 1) {
      weight += 150000;
    } else if (requestedDay.preference === 'close' && rolePos === closerPos) {
      weight += 150000;
    } else if (requestedDay.preference === 'open' || requestedDay.preference === 'close') {
      weight += 50000; // Still high priority to work, but prefer the specific position
    }
  }

  // --- Fallback Penalties ---
  // If this function is called on a staff member who is technically unavailable (fallback scenario)
  if ((s.unavailableDates || []).includes(dateStr)) {
    weight -= 1000000; // Massive penalty for requested days off
  } else if ((s.blockedDays || []).includes(dayOfWeek) && !requestedDay) {
    weight -= 500000; // Large penalty for blocked days
  }

  // --- Critical Availability Logic ---
  // Check if this person has limited availability such that they MUST work this day to meet target
  // e.g., if they need 4 days and only have 4 days available, all those days are Critical.
  const targetShifts = s.preferences.preferThreeDays ? 3 : 4;

  // Calculate week start date to check the whole week's availability
  const weekStart = addDays(date, -dayOfWeek);

  let potentialShifts = 0;
  for (let i = 0; i < 7; i++) {
    const d = i; // 0=Sun, 1=Mon...
    // 1. Is Clinic Open for their role?
    const dayReqs = constraints[d.toString()] || [];
    const roleReq = dayReqs.find(r => r.role === s.role);
    const isOpenForRole = roleReq && roleReq.count > 0;

    if (!isOpenForRole) continue;

    // 2. Is Staff Blocked?
    const checkDate = addDays(weekStart, i);
    const dateStr = format(checkDate, 'yyyy-MM-dd');
    const hasRequestedDay = (s.requestedDaysOn || []).some(r => r.date === dateStr);
    if ((s.blockedDays || []).includes(d) && !hasRequestedDay) continue;

    // 3. Is Staff Unavailable Date?
    if ((s.unavailableDates || []).includes(dateStr)) continue;

    potentialShifts++;
  }

  // If their potential shifts are equal to (or less than) their target, 
  // they CANNOT afford to miss a day. This overrides fairness logic.
  if (potentialShifts <= targetShifts) {
    weight += 100000; // Super priority
  }

  // --- Consecutive Days Logic (RN Focus) ---
  const currentStreak = currentStats[s.id].currentStreak || 0;

  if (s.role === 'RN') {
    // Avoid more than 2 days in a row
    if (currentStreak >= 2) {
      weight -= 5000; // Major penalty for 3rd day
    }
  }

  // --- Weekly Shift/Hours Limits Logic ---

  const wantsExtra = s.preferences.wantExtraShifts;
  const preferThree = s.preferences.preferThreeDays;

  // RN Rules: Target ~36 hours (3 shifts)
  if (s.role === 'RN') {
    if (currentWeekCount >= 3) {
      // If they want extra, penalize less severely
      weight -= wantsExtra ? 50 : 1000;
    } else {
      weight += 50; // Boost to reach min
    }
  }

  // PCT Rules
  if (s.role === 'PCT') {

    if (currentWeekCount < targetShifts) {
      // Has NOT met minimum/target yet. 
      // High Priority boost to ensure they get scheduled.
      weight += 5000;

      // Progressive boost: Prioritize those furthest from target
      weight += (targetShifts - currentWeekCount) * 1000;

      // Tie-breaker: If needing shifts, prefer those with fewer total hours globally
      weight -= totalHours;
    } else {
      // Has MET or EXCEEDED target.
      if (wantsExtra) {
        weight += 100;
        weight -= totalHours;
      } else {
        weight -= 50000;
      }
    }
  }

  // --- 4 Days in a Row Logic (PCT) ---
  if (s.role === 'PCT' && s.preferences.preferFourDaysInARow) {
    if (currentStreak > 0 && currentStreak < 4) {
      weight += 2000; // Encourage continuing the block
    } else if (currentStreak >= 4) {
      weight -= 50000; // Strong penalty for 5th day in a row
    }
  }

  // --- Max 2 Days in a Row Logic ---
  if (s.preferences.maxTwoConsecutive) {
    if (currentStreak >= 2) {
      weight -= 10000; // Moderate penalty to discourage 3rd day, but less than RN's limit
    }
  }

  // --- General Fairness Logic (HOURS BASED) ---

  // Penalize high total hours to even out global load over 6 weeks
  weight -= totalHours;

  // Saturday Logic
  if (isSat) {
    if (s.role === 'RN') {
      // RN Specific Constraint: Avoid consecutive Saturdays
      const lastSat = currentStats[s.id].lastSaturdayIndex;
      if (lastSat !== -1 && (dayIndex - lastSat) === 7) {
        weight -= 10000; // Massive penalty for consecutive Saturdays
      }

      // RN Specific Constraint: Strict Equality
      weight -= currentStats[s.id].sats * 500;
    } else {
      // PCT Logic
      // MINIMUM REQUIREMENT: 2 Saturdays Mandatory (unless unavailable)
      if (satCount < 2) {
        weight += 50000;
      }

      if (s.preferences.maximizeSaturdays) {
        weight += 500;
        weight -= satCount * 10;
      } else {
        weight -= satCount * 2000;
      }
    }
  }

  // Fairness for PCT 1 and PCT 6 positions
  // WEIGHT ADJUSTMENT: Increased penalty to overcome "Need Shift" bias. 
  // If someone is behind on hours (e.g. blocked Tue), they have high priority for a shift. 
  // We want them to get a shift, but NOT necessarily Pos 1 if they did it recently.
  if (rolePos === 1) weight -= currentStats[s.id].pct1 * 5000;
  if (rolePos === 6) weight -= currentStats[s.id].pct6 * 5000;

  // Small random factor to prevent identical patterns
  weight += Math.random() * 5;

  return weight;
};

const generateDayAssignments = (
  date: Date,
  dayIndex: number,
  staffList: Staff[],
  constraints: DailyConstraint,
  shiftHours: ShiftHoursConfig,
  currentStats: any,
  existingAssignments: Assignment[] = []
): DaySchedule => {
  const dayOfWeek = getDay(date);
  const dateString = format(date, 'yyyy-MM-dd');
  const dailyReqs = constraints[dayOfWeek.toString()] || [];
  const isClosed = dailyReqs.length === 0;
  const assignments: Assignment[] = [];

  if (!isClosed) {
    ['RN', 'PCT'].forEach(roleType => {
      const req = dailyReqs.find(r => r.role === roleType);
      if (!req) return;

      const count = req.count;

      const existingForRole = existingAssignments.filter(a => a.role === roleType);
      if (existingForRole.length > 0) {
        existingForRole.forEach(a => assignments.push({ ...a }));
        return;
      }

      const eligibleStaff = staffList.filter(s => {
        if (s.role !== roleType) return false;
        // Float staff MUST work their float days, but strictly obey unavailability
        // Standard block check (unless explicitly requested)
        const hasRequestedDay = (s.requestedDaysOn || []).some(r => r.date === dateString);
        if ((s.blockedDays || []).includes(dayOfWeek) && !hasRequestedDay) return false;
        // Date check
        if ((s.unavailableDates || []).includes(dateString)) return false;

        // CAP LOGIC for PCTs
        if (roleType === 'PCT') {
          const weekIdx = Math.floor(dayIndex / 7);
          const currentWeekCount = currentStats[s.id].weeklyCounts[weekIdx] || 0;
          const wantsExtra = s.preferences.wantExtraShifts;
          const preferThree = s.preferences.preferThreeDays;

          // Dynamic Limit
          // Standard: 4
          // PreferThree: 3
          const limit = preferThree ? 3 : 4;

          // If they have reached their limit AND do not want extra shifts, filter them out.
          // UNLESS they explicitly requested to work this day.
          if (currentWeekCount >= limit && !wantsExtra && !hasRequestedDay) {
            return false;
          }
        }

        return true;
      });

      const isSaturday = dayOfWeek === 6;
      let availableForDay = [...eligibleStaff];

      // Generate positions array: [1, 2, ... count]
      const positions = Array.from({ length: count }, (_, i) => i + 1);

      // Randomize position order to prevent high-priority staff from always getting Position 1
      for (let i = positions.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [positions[i], positions[j]] = [positions[j], positions[i]];
      }

      // Sort positions so that positions with explicit requests are evaluated first
      positions.sort((a, b) => {
        const isTTS = dayOfWeek === 2 || dayOfWeek === 4 || dayOfWeek === 6;
        const aCloserPos = isTTS ? 3 : 6;
        const bCloserPos = isTTS ? 3 : 6;

        const aRequests = availableForDay.filter(s => (s.requestedDaysOn || []).some(r => r.date === dateString && ((a === 1 && r.preference === 'open') || (a === aCloserPos && r.preference === 'close')))).length;
        const bRequests = availableForDay.filter(s => (s.requestedDaysOn || []).some(r => r.date === dateString && ((b === 1 && r.preference === 'open') || (b === bCloserPos && r.preference === 'close')))).length;
        return bRequests - aRequests;
      });

      // Iterate through randomized positions
      for (const pos of positions) {
        // Filter candidates based on specific position qualifications
        let candidates = availableForDay;

        if (roleType === 'PCT') {
          const isTTS = dayOfWeek === 2 || dayOfWeek === 4 || dayOfWeek === 6;

          if (pos === 1) {
            // Only consider those who can open (default true if undefined)
            candidates = candidates.filter(s => s.canOpen !== false);
          }

          if (isTTS) {
            if (pos === 3) {
              // PCT 3 is the closer on TTS
              candidates = candidates.filter(s => s.canClose !== false);
            }
          } else {
            if (pos === 6) {
              // PCT 6 is the closer on MWF
              candidates = candidates.filter(s => s.canClose !== false);
            }
          }
        }

        candidates.sort((a, b) => {
          const wa = calculateWeight(a, dayIndex, isSaturday, roleType === 'PCT' ? pos : undefined, currentStats, dayOfWeek, constraints, date);
          const wb = calculateWeight(b, dayIndex, isSaturday, roleType === 'PCT' ? pos : undefined, currentStats, dayOfWeek, constraints, date);
          return wb - wa;
        });

        const selected = candidates[0];
        const hours = shiftHours[roleType]?.[pos] || 12; // Default to 12 if not found

        let finalSelected = selected;
        let isAlert = false;
        let alertMessage = '';

        if (!finalSelected) {
          // FALLBACK: NO OTHER SOLUTION
          // Find someone from all staff of this role who is NOT already working today.
          let fallbackCandidates = staffList.filter(s => {
            if (s.role !== roleType) return false;
            if (assignments.some(a => a.staffId === s.id)) return false;

            if (roleType === 'PCT') {
              const isTTS = dayOfWeek === 2 || dayOfWeek === 4 || dayOfWeek === 6;
              if (pos === 1 && s.canOpen === false) return false;
              if (isTTS && pos === 3 && s.canClose === false) return false;
              if (!isTTS && pos === 6 && s.canClose === false) return false;
            }
            return true;
          });

          fallbackCandidates.sort((a, b) => {
            const wa = calculateWeight(a, dayIndex, isSaturday, roleType === 'PCT' ? pos : undefined, currentStats, dayOfWeek, constraints, date);
            const wb = calculateWeight(b, dayIndex, isSaturday, roleType === 'PCT' ? pos : undefined, currentStats, dayOfWeek, constraints, date);
            return wb - wa;
          });

          finalSelected = fallbackCandidates[0];
          if (finalSelected) {
            isAlert = true;
            const isUnavailable = (finalSelected.unavailableDates || []).includes(dateString);
            const isBlocked = (finalSelected.blockedDays || []).includes(dayOfWeek);

            if (isUnavailable) {
              alertMessage = 'Scheduled on a requested day off.';
            } else if (isBlocked) {
              alertMessage = 'Scheduled on a blocked day.';
            } else {
              alertMessage = 'Scheduled over weekly limit.';
            }
          }
        }

        if (finalSelected) {
          assignments.push({
            id: `${dayIndex}-${roleType}-${pos}-${Date.now()}`,
            staffId: finalSelected.id,
            role: finalSelected.role as 'RN' | 'PCT',
            position: pos,
            label: `${finalSelected.role} ${pos}`,
            hours: hours,
            ...(isAlert ? { isAlert, alertMessage } : {})
          });

          // Update Stats in place
          const sStat = currentStats[finalSelected.id];
          sStat.total++;
          sStat.totalHours = (sStat.totalHours || 0) + hours;

          if (isSaturday) {
            sStat.sats++;
            sStat.lastSaturdayIndex = dayIndex;
          }
          if (roleType === 'PCT' && pos === 1) sStat.pct1++;
          if (roleType === 'PCT' && pos === 6) sStat.pct6++;
          sStat.lastWorked = dayIndex;
          sStat.currentStreak = (sStat.currentStreak || 0) + 1; // Increment for this simulation step

          const weekIdx = Math.floor(dayIndex / 7);
          if (weekIdx < sStat.weeklyCounts.length) {
            sStat.weeklyCounts[weekIdx]++;
            sStat.weeklyHours[weekIdx] = (sStat.weeklyHours[weekIdx] || 0) + hours;
          }

          // Remove selected from available pool for subsequent positions
          availableForDay = availableForDay.filter(s => s.id !== finalSelected.id);
        } else {
          assignments.push({
            id: `${dayIndex}-${roleType}-${pos}-unfilled`,
            staffId: 'unfilled',
            role: roleType as 'RN' | 'PCT',
            position: pos,
            label: "UNFILLED",
            hours: hours
          });
        }
      }
    });
  }

  return {
    date: date,
    assignments,
    isClosed
  };
};

const balanceSchedule = (schedule: ScheduleBlock, staffList: Staff[]): DaySchedule[] => {
  const days = [...schedule.days]; // clone days array for mutation
  const weeks = schedule.weeks;

  // We iterate through each week to balance shift counts
  for (let w = 0; w < weeks; w++) {
    const startDayIdx = w * 7;
    const endDayIdx = startDayIdx + 7;

    // Run a few passes to stabilize swaps
    for (let pass = 0; pass < 5; pass++) {
      // 1. Calculate counts for this week based on current state of 'days'
      const counts: Record<string, number> = {};
      staffList.forEach(s => counts[s.id] = 0);

      for (let i = startDayIdx; i < endDayIdx; i++) {
        days[i].assignments.forEach(a => {
          if (a.staffId !== 'unfilled') {
            counts[a.staffId] = (counts[a.staffId] || 0) + 1;
          }
        });
      }

      // 2. Identify Under-Utilized Staff
      const needyStaff = staffList.filter(s => {
        if (s.role !== 'PCT') return false;
        const target = s.preferences.preferThreeDays ? 3 : 4;
        return counts[s.id] < target;
      });

      if (needyStaff.length === 0) break; // All good this week

      // 3. Try to find shifts for needy staff
      for (const poorStaff of needyStaff) {
        const target = poorStaff.preferences.preferThreeDays ? 3 : 4;
        if (counts[poorStaff.id] >= target) continue;

        // Look for a day this person is NOT working, but IS available
        for (let i = startDayIdx; i < endDayIdx; i++) {
          if (getDay(days[i].date) === 6) continue; // Skip Saturdays (too sensitive)

          const dayOfWeek = getDay(days[i].date);
          const dateString = format(days[i].date, 'yyyy-MM-dd');

          // Check if already working
          if (days[i].assignments.some(a => a.staffId === poorStaff.id)) continue;

          // Check availability
          const hasRequestedDay = (poorStaff.requestedDaysOn || []).some(r => r.date === dateString);
          if ((poorStaff.blockedDays || []).includes(dayOfWeek) && !hasRequestedDay) continue;
          if ((poorStaff.unavailableDates || []).includes(dateString)) continue;

          // Look for a swap candidate working on this day
          // Candidate must be a PCT who:
          // 1. Is working
          // 2. Has Met Target OR Wants Extra (but we prioritize taking from those > target first)
          // 3. Isn't Float-Mandated for this day
          const assignments = days[i].assignments.filter(a => a.role === 'PCT');

          for (const assignment of assignments) {
            const richStaffId = assignment.staffId;
            const richStaff = staffList.find(s => s.id === richStaffId);
            if (!richStaff) continue;

            // Check if swap is valid for position constraints
            if (assignment.position === 1 && poorStaff.canOpen === false) continue;
            if (assignment.position === 6 && poorStaff.canClose === false) continue;

            // Check if rich staff is "Rich" enough to give up shift
            const richTarget = richStaff.preferences.preferThreeDays ? 3 : 4;
            const richCount = counts[richStaffId];

            let canSwap = false;

            // If rich staff is OVER target, take it.
            if (richCount > richTarget) canSwap = true;

            // If rich staff is AT target, but doesn't explicitly want extra, 
            // and poor staff is UNDER target, we can arguably take it? 
            // Let's be conservative: Only take if Rich > Target OR (Rich == Target AND Rich prefers fewer/neutral vs Poor who is desperate)
            // Actually, strictly balancing to target is safer.
            if (!canSwap && richCount >= richTarget && richStaff.preferences.wantExtraShifts) {
              // If they want extra, they might be holding a shift that poor staff NEEDS.
              // Priority: Base Needs > Extra Wants.
              canSwap = true;
            }

            if (canSwap) {
              // EXECUTE SWAP
              assignment.staffId = poorStaff.id;
              assignment.label = `${poorStaff.role} ${assignment.position}`; // Reset label just in case name was used
              counts[poorStaff.id]++;
              counts[richStaffId]--;
              break; // Break assignment loop, move to next day for poorStaff if still needed
            }
          }

          if (counts[poorStaff.id] >= target) break; // Met target, stop looking
        }
      }
    }
  }

  return days;
};

// --- RN VALIDATION ---
const validateRNBalance = (days: DaySchedule[], weeks: number, staffList: Staff[]): boolean => {
  const rns = staffList.filter(s => s.role === 'RN');
  if (rns.length === 0) return true;

  for (let w = 0; w < weeks; w++) {
    const startIdx = w * 7;
    const endIdx = startIdx + 7;
    const counts: Record<string, number> = {};
    rns.forEach(r => counts[r.id] = 0);

    for (let i = startIdx; i < endIdx; i++) {
      days[i].assignments.forEach(a => {
        if (a.role === 'RN' && counts[a.staffId] !== undefined) {
          counts[a.staffId]++;
        }
      });
    }

    const values = Object.values(counts);
    const max = Math.max(...values);
    const min = Math.min(...values);

    // Condition: Overworked nurse (>3) AND Underworked nurse (<3)
    // This implies we could theoretically move a shift from max to min
    if (max > 3 && min < 3) {
      return false; // Invalid, regenerate
    }
  }

  return true;
};

// --- Weekend Smoothing ---
const cloneDays = (days: DaySchedule[]): DaySchedule[] => {
  return days.map(d => ({
    ...d,
    date: new Date(d.date),
    assignments: d.assignments.map(a => ({ ...a }))
  }));
};

const findAndExecuteSwap = (
  days: DaySchedule[],
  techA: Staff,
  sourceDayIdx: number,
  weekStartIdx: number,
  weekEndIdx: number,
  allTechs: Staff[]
): boolean => {
  if (sourceDayIdx >= days.length || sourceDayIdx < 0) return true;

  const sourceAssignmentIndex = days[sourceDayIdx].assignments.findIndex(a => a.staffId === techA.id);
  if (sourceAssignmentIndex === -1) return true; // Already off

  const sourceAssignment = days[sourceDayIdx].assignments[sourceAssignmentIndex];
  const sourceDateStr = format(days[sourceDayIdx].date, 'yyyy-MM-dd');
  const sourceDayOfWeek = getDay(days[sourceDayIdx].date);

  const validSwaps: { targetDayIdx: number, bIndex: number, techB: Staff, breaksBlock: boolean }[] = [];

  for (let targetDayIdx = Math.max(0, weekStartIdx); targetDayIdx < Math.min(days.length, weekEndIdx); targetDayIdx++) {
    if (targetDayIdx === sourceDayIdx) continue;

    if (days[targetDayIdx].assignments.some(a => a.staffId === techA.id)) continue;

    const targetDateStr = format(days[targetDayIdx].date, 'yyyy-MM-dd');
    const targetDayOfWeek = getDay(days[targetDayIdx].date);

    const aHasReqTarget = (techA.requestedDaysOn || []).some(r => r.date === targetDateStr);
    if ((techA.blockedDays || []).includes(targetDayOfWeek) && !aHasReqTarget) continue;
    if ((techA.unavailableDates || []).includes(targetDateStr)) continue;

    for (let bIndex = 0; bIndex < days[targetDayIdx].assignments.length; bIndex++) {
      const targetAssignment = days[targetDayIdx].assignments[bIndex];
      if (targetAssignment.role !== 'PCT') continue;
      if (targetAssignment.staffId === 'unfilled') continue;

      const techB = allTechs.find(t => t.id === targetAssignment.staffId);
      if (!techB) continue;
      if (techB.id === techA.id) continue;

      // Don't swap Tech B away from their float day
      if (techB.isFloat && techB.floatDays && techB.floatDays.includes(targetDayOfWeek)) continue;

      // Don't swap Tech A away from their float day
      if (techA.isFloat && techA.floatDays && techA.floatDays.includes(sourceDayOfWeek)) continue;

      if (days[sourceDayIdx].assignments.some(a => a.staffId === techB.id)) continue;

      const bHasReqSource = (techB.requestedDaysOn || []).some(r => r.date === sourceDateStr);
      if ((techB.blockedDays || []).includes(sourceDayOfWeek) && !bHasReqSource) continue;
      if ((techB.unavailableDates || []).includes(sourceDateStr)) continue;

      if (targetAssignment.position === 1 && techA.canOpen === false) continue;
      const isTargetTTS = targetDayOfWeek === 2 || targetDayOfWeek === 4 || targetDayOfWeek === 6;
      if (isTargetTTS && targetAssignment.position === 3 && techA.canClose === false) continue;
      if (!isTargetTTS && targetAssignment.position === 6 && techA.canClose === false) continue;

      if (sourceAssignment.position === 1 && techB.canOpen === false) continue;
      const isSourceTTS = sourceDayOfWeek === 2 || sourceDayOfWeek === 4 || sourceDayOfWeek === 6;
      if (isSourceTTS && sourceAssignment.position === 3 && techB.canClose === false) continue;
      if (!isSourceTTS && sourceAssignment.position === 6 && techB.canClose === false) continue;

      const bOffPrev = sourceDayIdx > 0 && !days[sourceDayIdx - 1].assignments.some(a => a.staffId === techB.id);
      const bOffNext = sourceDayIdx + 1 < days.length && !days[sourceDayIdx + 1].assignments.some(a => a.staffId === techB.id);
      const breaksBlock = bOffPrev || bOffNext;

      validSwaps.push({ targetDayIdx, bIndex, techB, breaksBlock });
    }
  }

  if (validSwaps.length === 0) return false;

  validSwaps.sort((a, b) => (a.breaksBlock === b.breaksBlock ? 0 : a.breaksBlock ? 1 : -1));

  const bestSwap = validSwaps[0];
  const targetAssignment = days[bestSwap.targetDayIdx].assignments[bestSwap.bIndex];

  sourceAssignment.staffId = bestSwap.techB.id;
  sourceAssignment.label = `${bestSwap.techB.role} ${sourceAssignment.position}`;
  targetAssignment.staffId = techA.id;
  targetAssignment.label = `${techA.role} ${targetAssignment.position}`;

  return true;
};

const applyWeekendSmoothing = (
  days: DaySchedule[],
  staffList: Staff[]
): DaySchedule[] => {
  let currentDays = cloneDays(days);
  const techs = staffList.filter(s => s.role === 'PCT');

  for (const tech of techs) {
    for (let i = 0; i < currentDays.length; i++) {
      if (getDay(currentDays[i].date) !== 6) continue; // Saturday

      const satAssignment = currentDays[i].assignments.find(a => a.staffId === tech.id);
      if (!satAssignment) continue;

      const sunIdx = i + 1;
      const monIdx = i + 2;

      const worksSun = sunIdx < currentDays.length && currentDays[sunIdx].assignments.some(a => a.staffId === tech.id);
      const worksMon = monIdx < currentDays.length && currentDays[monIdx].assignments.some(a => a.staffId === tech.id);

      if (!worksSun && !worksMon) continue; // Already has Sun+Mon off

      const backupDays = cloneDays(currentDays);

      const nextWeekStart = sunIdx;
      const nextWeekEnd = Math.min(sunIdx + 7, currentDays.length);

      let sunCleared = !worksSun;
      let monCleared = !worksMon;

      if (worksSun) {
        sunCleared = findAndExecuteSwap(currentDays, tech, sunIdx, nextWeekStart, nextWeekEnd, techs);
      }

      if (worksMon) {
        monCleared = findAndExecuteSwap(currentDays, tech, monIdx, nextWeekStart, nextWeekEnd, techs);
      }

      if (sunCleared && monCleared) {
        // Success! Sun+Mon off achieved.
        continue;
      }

      // If Sun+Mon failed, rollback and try Sat+Sun
      currentDays = cloneDays(backupDays);

      const currentWeekStart = Math.max(0, i - 6);
      const currentWeekEnd = i + 1;

      let satCleared = findAndExecuteSwap(currentDays, tech, i, currentWeekStart, currentWeekEnd, techs);
      let sunCleared2 = !worksSun;

      if (satCleared && worksSun) {
        sunCleared2 = findAndExecuteSwap(currentDays, tech, sunIdx, nextWeekStart, nextWeekEnd, techs);
      }

      if (satCleared && sunCleared2) {
        // Success! Sat+Sun off achieved.
        continue;
      }

      // If both failed, rollback completely
      currentDays = cloneDays(backupDays);
    }
  }

  return currentDays;
};

export const generateSchedule = (
  startDate: Date,
  weeks: number,
  staffList: Staff[],
  constraints: DailyConstraint,
  shiftHours: ShiftHoursConfig,
  lockSaturdays: boolean = false,
  existingSchedule?: ScheduleBlock | null,
  lockRNs: boolean = false,
  lockPCTs: boolean = false,
  regenSalt: number = 0
): ScheduleBlock => {
  const MAX_RETRIES = 20;

  let bestSchedule: ScheduleBlock | null = null;
  // If we can't find a perfect one, we might want to return the "least bad" one, 
  // but simpler to just return the last one if all fail.

  for (let attempt = 0; attempt < MAX_RETRIES; attempt++) {
    const totalDays = weeks * 7;
    let days: DaySchedule[] = [];

    // 1. Initialize Days structure
    for (let i = 0; i < totalDays; i++) {
      const date = addDays(startDate, i);
      const dateString = format(date, 'yyyy-MM-dd');

      let clonedAssignments: Assignment[] = [];

      if (existingSchedule && existingSchedule.days[i]) {
        const oldDay = existingSchedule.days[i];

        oldDay.assignments.forEach(a => {
          let keep = false;
          if (lockSaturdays && getDay(date) === 6) keep = true;
          if (lockRNs && a.role === 'RN') keep = true;
          if (lockPCTs && a.role === 'PCT') keep = true;

          if (keep) {
            if (a.staffId === 'unfilled') {
              clonedAssignments.push({ ...a });
            } else {
              const staffMember = staffList.find(s => s.id === a.staffId);
              const hasRequestedDay = staffMember ? (staffMember.requestedDaysOn || []).some(r => r.date === dateString) : false;
              if (!staffMember || (staffMember.unavailableDates || []).includes(dateString) || ((staffMember.blockedDays || []).includes(getDay(date)) && !hasRequestedDay)) {
                clonedAssignments.push({ ...a, staffId: 'unfilled', label: 'UNFILLED' });
              } else {
                clonedAssignments.push({ ...a });
              }
            }
          }
        });
      }

      days.push({
        date,
        assignments: clonedAssignments,
        isClosed: false
      });
    }

    // 2. Phase 1: Generate Saturdays (if not already preserved)
    const saturdayIndices = [];
    for (let i = 0; i < totalDays; i++) {
      if (getDay(days[i].date) === 6) saturdayIndices.push(i);
    }

    for (const dayIdx of saturdayIndices) {
      const stats = calculateRunningStats(days, staffList, weeks);
      days[dayIdx] = generateDayAssignments(days[dayIdx].date, dayIdx, staffList, constraints, shiftHours, stats, days[dayIdx].assignments);
    }

    // 3. Phase 2: Generate Weekdays
    for (let i = 0; i < totalDays; i++) {
      if (getDay(days[i].date) === 6) continue;
      const stats = calculateRunningStats(days, staffList, weeks);
      days[i] = generateDayAssignments(days[i].date, i, staffList, constraints, shiftHours, stats, days[i].assignments);
    }

    // 4. Phase 3: Balance Schedule (PCTs)
    let balancedDays = balanceSchedule({ startDate, weeks, days }, staffList);

    // 4.5 Phase 4: Weekend Smoothing
    balancedDays = applyWeekendSmoothing(balancedDays, staffList);

    // 5. Validation Check for RNs
    // Only perform this check if we are NOT locking saturdays, because if saturdays are locked, 
    // we might be forced into an invalid state that we can't fix by just regenerating the weekdays blindly.
    // But even with locked saturdays, retrying weekdays might fix the distribution.
    const isValidRN = validateRNBalance(balancedDays, weeks, staffList);

    if (isValidRN || attempt === MAX_RETRIES - 1) {
      return { startDate, weeks, days: balancedDays };
    }
  }

  // Fallback (should be covered by loop return)
  return { startDate, weeks, days: [] };
};

export const regenerateDay = (
  currentSchedule: ScheduleBlock,
  dayIndex: number,
  staffList: Staff[],
  constraints: DailyConstraint,
  shiftHours: ShiftHoursConfig,
  lockRNs: boolean = false,
  lockPCTs: boolean = false
): ScheduleBlock => {
  const newDays = [...currentSchedule.days];

  const dateString = format(newDays[dayIndex].date, 'yyyy-MM-dd');
  let clonedAssignments: Assignment[] = [];
  newDays[dayIndex].assignments.forEach(a => {
    let keep = false;
    if (lockRNs && a.role === 'RN') keep = true;
    if (lockPCTs && a.role === 'PCT') keep = true;

    if (keep) {
      if (a.staffId === 'unfilled') {
        clonedAssignments.push({ ...a });
      } else {
        const staffMember = staffList.find(s => s.id === a.staffId);
        const hasRequestedDay = staffMember ? (staffMember.requestedDaysOn || []).some(r => r.date === dateString) : false;
        if (!staffMember || (staffMember.unavailableDates || []).includes(dateString) || ((staffMember.blockedDays || []).includes(getDay(newDays[dayIndex].date)) && !hasRequestedDay)) {
          clonedAssignments.push({ ...a, staffId: 'unfilled', label: 'UNFILLED' });
        } else {
          clonedAssignments.push({ ...a });
        }
      }
    }
  });

  newDays[dayIndex] = { ...newDays[dayIndex], assignments: clonedAssignments };

  const stats = calculateRunningStats(newDays, staffList, currentSchedule.weeks);

  newDays[dayIndex] = generateDayAssignments(newDays[dayIndex].date, dayIndex, staffList, constraints, shiftHours, stats, clonedAssignments);

  return {
    ...currentSchedule,
    days: newDays
  };
};

export const regenerateWeek = (
  currentSchedule: ScheduleBlock,
  weekIndex: number,
  staffList: Staff[],
  constraints: DailyConstraint,
  shiftHours: ShiftHoursConfig,
  lockSaturdays: boolean = false,
  lockRNs: boolean = false,
  lockPCTs: boolean = false
): ScheduleBlock => {
  const newDays = [...currentSchedule.days];
  const startDayIdx = weekIndex * 7;
  const endDayIdx = startDayIdx + 7;

  // 1. Prepare week: Clear days that need regeneration
  let targetSatIdx = -1;
  for (let i = startDayIdx; i < endDayIdx; i++) {
    if (i >= newDays.length) break;

    const isSat = getDay(newDays[i].date) === 6;
    if (isSat) targetSatIdx = i;

    const dateString = format(newDays[i].date, 'yyyy-MM-dd');
    let clonedAssignments: Assignment[] = [];

    newDays[i].assignments.forEach(a => {
      let keep = false;
      if (isSat && lockSaturdays) keep = true;
      if (lockRNs && a.role === 'RN') keep = true;
      if (lockPCTs && a.role === 'PCT') keep = true;

      if (keep) {
        if (a.staffId === 'unfilled') {
          clonedAssignments.push({ ...a });
        } else {
          const staffMember = staffList.find(s => s.id === a.staffId);
          const hasRequestedDay = staffMember ? (staffMember.requestedDaysOn || []).some(r => r.date === dateString) : false;
          if (!staffMember || (staffMember.unavailableDates || []).includes(dateString) || ((staffMember.blockedDays || []).includes(getDay(newDays[i].date)) && !hasRequestedDay)) {
            clonedAssignments.push({ ...a, staffId: 'unfilled', label: 'UNFILLED' });
          } else {
            clonedAssignments.push({ ...a });
          }
        }
      }
    });

    newDays[i] = { ...newDays[i], assignments: clonedAssignments };
  }

  // 2. Generate Saturday first (if not locked)
  if (targetSatIdx !== -1) {
    const stats = calculateRunningStats(newDays, staffList, currentSchedule.weeks);
    newDays[targetSatIdx] = generateDayAssignments(newDays[targetSatIdx].date, targetSatIdx, staffList, constraints, shiftHours, stats, newDays[targetSatIdx].assignments);
  }

  // 3. Generate Weekdays
  for (let i = startDayIdx; i < endDayIdx; i++) {
    if (i >= newDays.length) break;
    if (getDay(newDays[i].date) === 6) continue; // Skip Saturday

    // Stats will include the Saturday (preserved or newly generated)
    const stats = calculateRunningStats(newDays, staffList, currentSchedule.weeks);
    newDays[i] = generateDayAssignments(newDays[i].date, i, staffList, constraints, shiftHours, stats, newDays[i].assignments);
  }

  // 4. Balance just this week? 
  // Doing a full balance might be overkill/expensive for a single week regen, 
  // but let's do a mini-balance on the relevant days to ensure fairness within the week.
  // We construct a mini-schedule for the balance function
  const tempSchedule = { startDate: currentSchedule.startDate, weeks: currentSchedule.weeks, days: newDays };
  let balancedDays = balanceSchedule(tempSchedule, staffList);

  // 5. Weekend Smoothing
  balancedDays = applyWeekendSmoothing(balancedDays, staffList);

  return { ...currentSchedule, days: balancedDays };
};

export const calculateStats = (schedule: ScheduleBlock, staffList: Staff[]): FairnessStats[] => {
  const statsMap = new Map<string, FairnessStats>();

  staffList.forEach(s => {
    // Initialize weekly breakdown
    const weeklyBreakdown = Array.from({ length: schedule.weeks }, (_, i) => ({
      weekNumber: i + 1,
      shiftCount: 0,
      hours: 0,
      saturdayCount: 0
    }));

    statsMap.set(s.id, {
      staffId: s.id,
      name: s.name,
      role: s.role,
      totalShifts: 0,
      totalHours: 0,
      saturdays: 0,
      pct1Count: 0,
      pct6Count: 0,
      weeklyBreakdown
    });
  });

  schedule.days.forEach(day => {
    const isSat = getDay(day.date) === 6;
    const weekIndex = differenceInCalendarWeeks(day.date, schedule.startDate, { weekStartsOn: 0 });

    day.assignments.forEach(assign => {
      if (assign.staffId === 'unfilled') return;

      const stat = statsMap.get(assign.staffId);
      if (stat) {
        stat.totalShifts++;
        stat.totalHours += (assign.hours || 0);

        if (isSat) stat.saturdays++;
        if (assign.role === 'PCT') {
          if (assign.position === 1) stat.pct1Count++;
          if (assign.position === 6) stat.pct6Count++;
        }

        // Update weekly stats
        if (weekIndex >= 0 && weekIndex < stat.weeklyBreakdown.length) {
          stat.weeklyBreakdown[weekIndex].shiftCount++;
          stat.weeklyBreakdown[weekIndex].hours += (assign.hours || 0);
          if (isSat) {
            stat.weeklyBreakdown[weekIndex].saturdayCount++;
          }
        }
      }
    });
  });

  return Array.from(statsMap.values());
};

// --- Coverage Validation ---
export const validateCoverage = (
  startDate: Date,
  weeks: number,
  staffList: Staff[],
  constraints: DailyConstraint
): CoverageIssue[] => {
  const issues: CoverageIssue[] = [];
  const totalDays = weeks * 7;

  for (let i = 0; i < totalDays; i++) {
    const date = addDays(startDate, i);
    const dayOfWeek = getDay(date).toString();
    const dateStr = format(date, 'yyyy-MM-dd');

    const dayConstraints = constraints[dayOfWeek] || [];
    if (dayConstraints.length === 0) continue; // Closed

    dayConstraints.forEach(req => {
      if (req.count === 0) return;

      const roleStaff = staffList.filter(s => s.role === req.role);

      // Who is available?
      const availableStaff = roleStaff.filter(s => {
        const hasRequestedDay = (s.requestedDaysOn || []).some(r => r.date === dateStr);
        return (!(s.blockedDays || []).includes(Number(dayOfWeek)) || hasRequestedDay) &&
          !(s.unavailableDates || []).includes(dateStr);
      });

      if (availableStaff.length < req.count) {
        // Shortage detected
        const ptoStaff = roleStaff.filter(s => (s.unavailableDates || []).includes(dateStr));
        const blockedStaff = roleStaff.filter(s => {
          const hasRequestedDay = (s.requestedDaysOn || []).some(r => r.date === dateStr);
          return (s.blockedDays || []).includes(Number(dayOfWeek)) && !hasRequestedDay;
        });

        issues.push({
          date,
          role: req.role as 'RN' | 'PCT',
          required: req.count,
          available: availableStaff.length,
          missing: req.count - availableStaff.length,
          staffOnPTO: ptoStaff.map(s => s.name),
          staffBlocked: blockedStaff.map(s => s.name)
        });
      }
    });
  }
  return issues;
};

// --- Swap Logic ---
export const swapShifts = (
  schedule: ScheduleBlock,
  sourceDayIndex: number,
  sourceAssignmentId: string,
  targetDayIndex: number,
  targetAssignmentId: string,
  staffList: Staff[]
): { success: true; schedule: ScheduleBlock } | { success: false; error: string } => {
  if (!schedule || sourceDayIndex < 0 || targetDayIndex < 0 || sourceDayIndex >= schedule.days.length || targetDayIndex >= schedule.days.length) {
    return { success: false, error: 'Invalid schedule or day indices.' };
  }

  const sourceDay = schedule.days[sourceDayIndex];
  const targetDay = schedule.days[targetDayIndex];

  const sourceAssignment = sourceDay.assignments.find(a => a.id === sourceAssignmentId);
  const targetAssignment = targetDay.assignments.find(a => a.id === targetAssignmentId);

  if (!sourceAssignment || !targetAssignment) {
    return { success: false, error: 'Could not find one or both assignments.' };
  }

  if (sourceAssignment.role !== targetAssignment.role) {
    return { success: false, error: 'Cannot swap assignments with different roles.' };
  }

  const staffA = staffList.find(s => s.id === sourceAssignment.staffId);
  const staffB = staffList.find(s => s.id === targetAssignment.staffId);

  // Validate Staff A moving to Target Day
  if (staffA && staffA.id !== 'unfilled') {
    if (sourceDayIndex !== targetDayIndex && targetDay.assignments.some(a => a.staffId === staffA.id && a.id !== targetAssignmentId)) {
      return { success: false, error: `${staffA.name} is already working on ${format(targetDay.date, 'MMM d')}.` };
    }
    const targetDateStr = format(targetDay.date, 'yyyy-MM-dd');
    const targetDayOfWeek = getDay(targetDay.date);

    if ((staffA.unavailableDates || []).includes(targetDateStr)) {
      return { success: false, error: `${staffA.name} has requested ${format(targetDay.date, 'MMM d')} off.` };
    }

    const hasRequestedDay = (staffA.requestedDaysOn || []).some(r => r.date === targetDateStr);
    if ((staffA.blockedDays || []).includes(targetDayOfWeek) && !hasRequestedDay) {
      return { success: false, error: `${staffA.name} cannot work on ${format(targetDay.date, 'EEEE')}s based on constraints.` };
    }

    if (staffA.role === 'PCT') {
      const isTTS = targetDayOfWeek === 2 || targetDayOfWeek === 4 || targetDayOfWeek === 6;
      if (targetAssignment.position === 1 && staffA.canOpen === false) {
        return { success: false, error: `${staffA.name} cannot work an opening shift.` };
      }
      if (isTTS && targetAssignment.position === 3 && staffA.canClose === false) {
        return { success: false, error: `${staffA.name} cannot work a closing shift.` };
      }
      if (!isTTS && targetAssignment.position === 6 && staffA.canClose === false) {
        return { success: false, error: `${staffA.name} cannot work a closing shift.` };
      }
    }
  }

  // Validate Staff B moving to Source Day
  if (staffB && staffB.id !== 'unfilled') {
    if (sourceDayIndex !== targetDayIndex && sourceDay.assignments.some(a => a.staffId === staffB.id && a.id !== sourceAssignmentId)) {
      return { success: false, error: `${staffB.name} is already working on ${format(sourceDay.date, 'MMM d')}.` };
    }
    const sourceDateStr = format(sourceDay.date, 'yyyy-MM-dd');
    const sourceDayOfWeek = getDay(sourceDay.date);

    if ((staffB.unavailableDates || []).includes(sourceDateStr)) {
      return { success: false, error: `${staffB.name} has requested ${format(sourceDay.date, 'MMM d')} off.` };
    }

    const hasRequestedDay = (staffB.requestedDaysOn || []).some(r => r.date === sourceDateStr);
    if ((staffB.blockedDays || []).includes(sourceDayOfWeek) && !hasRequestedDay) {
      return { success: false, error: `${staffB.name} cannot work on ${format(sourceDay.date, 'EEEE')}s based on constraints.` };
    }

    if (staffB.role === 'PCT') {
      const isTTS = sourceDayOfWeek === 2 || sourceDayOfWeek === 4 || sourceDayOfWeek === 6;
      if (sourceAssignment.position === 1 && staffB.canOpen === false) {
        return { success: false, error: `${staffB.name} cannot work an opening shift.` };
      }
      if (isTTS && sourceAssignment.position === 3 && staffB.canClose === false) {
        return { success: false, error: `${staffB.name} cannot work a closing shift.` };
      }
      if (!isTTS && sourceAssignment.position === 6 && staffB.canClose === false) {
        return { success: false, error: `${staffB.name} cannot work a closing shift.` };
      }
    }
  }

  // Execute Swap (Deep cloning for safety)
  const newDays = schedule.days.map(d => ({
    ...d,
    assignments: d.assignments.map(a => ({ ...a }))
  }));

  const newSourceDay = newDays[sourceDayIndex];
  const newTargetDay = newDays[targetDayIndex];

  const newSourceAssignment = newSourceDay.assignments.find(a => a.id === sourceAssignmentId)!;
  const newTargetAssignment = newTargetDay.assignments.find(a => a.id === targetAssignmentId)!;

  // Swap staffId
  const tempStaffId = newSourceAssignment.staffId;
  newSourceAssignment.staffId = newTargetAssignment.staffId;
  newTargetAssignment.staffId = tempStaffId;

  // Swap alert status (optional, but alerts might now be incorrect, so clearing them is safer, or leaving as is until auto-recalculated if we had a function for it)
  // For simplicity, we'll clear alerts on swapped assignments since the user manually forced it, or they might now be valid.
  newSourceAssignment.isAlert = false;
  newSourceAssignment.alertMessage = undefined;
  newTargetAssignment.isAlert = false;
  newTargetAssignment.alertMessage = undefined;

  return {
    success: true,
    schedule: {
      ...schedule,
      days: newDays
    }
  };
};
