import React, { useState, useEffect, useMemo, useRef } from 'react';
import { useLiveQuery } from 'dexie-react-hooks';
import { staffService } from './services/staffService';
import {
  DEFAULT_CONSTRAINTS,
  DEFAULT_START_DATE,
  DEFAULT_WEEKS,
  DEFAULT_SHIFT_HOURS
} from './constants';
import {
  generateSchedule,
  calculateStats,
  regenerateDay,
  regenerateWeek,
  validateCoverage,
  swapShifts
} from './services/schedulerUtils';
import { exportFullScheduleJSON, parseFullScheduleJSON } from './services/dataUtils';
import { settingsService } from './services/settingsService';
import { scheduleService } from './services/scheduleService';
import { Staff, ScheduleBlock, DailyConstraint, ShiftHoursConfig, CoverageIssue } from './types';
import { StatsPanel } from './components/StatsPanel';
import { StaffEditor } from './components/StaffEditor';
import { SettingsModal } from './components/SettingsModal';
import { BulkOperationsModal } from './components/BulkOperationsModal';
import { Calendar, RefreshCw, ChevronLeft, ChevronRight, Menu, Grid, List, Settings, Plus, RotateCcw, Lock, Download, AlertCircle } from 'lucide-react';
import { format, addWeeks, isSameDay, addDays, getDay } from 'date-fns';

function App() {
  // State
  const staff = useLiveQuery(() => staffService.getAllStaff()) || [];
  const [constraints, setConstraints] = useState<DailyConstraint>(DEFAULT_CONSTRAINTS);
  const [shiftHours, setShiftHours] = useState<ShiftHoursConfig>(DEFAULT_SHIFT_HOURS);
  const [startDate, setStartDate] = useState<Date>(DEFAULT_START_DATE);
  // Remove manual schedule state, use memo instead
  const [viewWeek, setViewWeek] = useState(0); // Index of the week currently viewing
  const [isSidebarOpen, setIsSidebarOpen] = useState(true);
  const [viewMode, setViewMode] = useState<'calendar' | 'grid'>('calendar');
  const [lockSaturdays, setLockSaturdays] = useState(false);
  const [lockRNs, setLockRNs] = useState(false);
  const [lockPCTs, setLockPCTs] = useState(false);
  const [swapSource, setSwapSource] = useState<{ dayIndex: number, assignmentId: string } | null>(null);
  const [swapError, setSwapError] = useState<string | null>(null);
  const [regenSalt, setRegenSalt] = useState(0);
  const [manualSchedule, setManualSchedule] = useState<ScheduleBlock | null>(null);
  const [isInitializing, setIsInitializing] = useState(true);
  const isImportingRef = useRef(false);

  // Modals
  const [editingStaff, setEditingStaff] = useState<Staff | null>(null);
  const [isSettingsOpen, setIsSettingsOpen] = useState(false);
  const [isBulkOpsOpen, setIsBulkOpsOpen] = useState(false);

  // Load from Local DB on mount
  useEffect(() => {
    const loadSavedData = async () => {
      try {
        const [savedSettings, savedSchedule] = await Promise.all([
          settingsService.getSettings(),
          scheduleService.getSavedSchedule()
        ]);

        if (savedSettings) {
          setStartDate(new Date(savedSettings.startDate));
          setConstraints(savedSettings.constraints);
          setShiftHours(savedSettings.shiftHours);
        }

        if (savedSchedule) {
          // Parse dates back to Date objects
          const parsedSchedule = {
            ...savedSchedule.schedule,
            startDate: new Date(savedSchedule.schedule.startDate),
            days: savedSchedule.schedule.days.map(d => ({ ...d, date: new Date(d.date) }))
          };
          setManualSchedule(parsedSchedule);
        }
      } catch (error) {
        console.error("Failed to load saved data", error);
      } finally {
        setIsInitializing(false);
      }
    };
    loadSavedData();
  }, []);

  // Initial Generation & Global constraints logic
  const generatedSchedule = useMemo(() => {
    if (isInitializing) return null;
    return generateSchedule(startDate, DEFAULT_WEEKS, staff, constraints, shiftHours, false, null, false, false, 0);
  }, [startDate, staff, constraints, shiftHours, isInitializing]);

  // Sync manualSchedule when global inputs change (only if not initializing/importing to avoid wiping saved schedule)
  useEffect(() => {
    if (!isInitializing && !isImportingRef.current && generatedSchedule) {
      setManualSchedule(null);
      // If global settings change, clear saved schedule as it's no longer valid for the new params
      scheduleService.clearSavedSchedule();
    }
    // Reset the importing flag after the effect runs
    if (isImportingRef.current) {
      isImportingRef.current = false;
    }
  }, [generatedSchedule, isInitializing]);

  // Auto-save manual schedule when it changes
  useEffect(() => {
    if (manualSchedule) {
      scheduleService.saveScheduleLocally(manualSchedule);
    }
  }, [manualSchedule]);

  const currentSchedule = manualSchedule || generatedSchedule;

  const coverageIssues = useMemo(() => {
    return validateCoverage(startDate, DEFAULT_WEEKS, staff, constraints);
  }, [startDate, staff, constraints]);

  const regenerate = () => {
    const newSchedule = generateSchedule(
      startDate,
      DEFAULT_WEEKS,
      staff,
      constraints,
      shiftHours,
      lockSaturdays,
      currentSchedule,
      lockRNs,
      lockPCTs,
      regenSalt + 1
    );
    setManualSchedule(newSchedule);
    setRegenSalt(s => s + 1);
    setSwapSource(null);
  };

  const handleRegenerateDay = (dayIndex: number) => {
    if (!currentSchedule) return;
    const newSchedule = regenerateDay(currentSchedule, dayIndex, staff, constraints, shiftHours, lockRNs, lockPCTs);
    setManualSchedule(newSchedule);
  };

  const handleRegenerateWeek = (weekIndex: number) => {
    if (!currentSchedule) return;
    const newSchedule = regenerateWeek(currentSchedule, weekIndex, staff, constraints, shiftHours, lockSaturdays, lockRNs, lockPCTs);
    setManualSchedule(newSchedule);
  };

  const stats = useMemo(() => {
    if (!currentSchedule) return [];
    return calculateStats(currentSchedule, staff);
  }, [currentSchedule, staff]);

  // --- Handlers ---

  const handleAssignmentClick = (dayIndex: number, assignmentId: string) => {
    if (!currentSchedule) return;
    setSwapError(null);

    if (!swapSource) {
      setSwapSource({ dayIndex, assignmentId });
      return;
    }

    if (swapSource.dayIndex === dayIndex && swapSource.assignmentId === assignmentId) {
      setSwapSource(null);
      return;
    }

    const result = swapShifts(currentSchedule, swapSource.dayIndex, swapSource.assignmentId, dayIndex, assignmentId, staff);
    if (result.success === true) {
      setManualSchedule(result.schedule);
      setSwapSource(null);
    } else if (result.success === false) {
      setSwapError(result.error);
      setSwapSource(null);
      setTimeout(() => setSwapError(null), 5000);
    }
  };

  const handleUpdateStaff = async (updatedStaff: Staff) => {
    const exists = await staffService.getStaffById(updatedStaff.id);
    if (exists) {
      await staffService.updateStaff(updatedStaff);
    } else {
      await staffService.addStaff(updatedStaff);
    }
    setEditingStaff(null);
  };

  const handleDeleteStaff = async (staffId: string) => {
    await staffService.deleteStaff(staffId);
    setEditingStaff(null);
  }

  const handleBulkStaffUpdate = async (newStaffList: Staff[]) => {
    await staffService.clearStaff();
    await staffService.bulkPutStaff(newStaffList);
    setIsBulkOpsOpen(false);
  }

  const handleAddStaff = () => {
    const newStaff: Staff = {
      id: `new-${Date.now()}`,
      name: '',
      role: 'PCT',
      color: 'bg-slate-100 text-slate-800 border-slate-300',
      unavailableDates: [],
      blockedDays: [],
      isFloat: false,
      floatDays: [],
      preferences: {}
    };
    // Assign a random color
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
    newStaff.color = colors[Math.floor(Math.random() * colors.length)];

    setEditingStaff(newStaff);
  };

  const handleSaveSettings = async (newStartDate: Date, newConstraints: DailyConstraint, newShiftHours: ShiftHoursConfig) => {
    setStartDate(newStartDate);
    setConstraints(newConstraints);
    setShiftHours(newShiftHours);

    // Save to local DB
    await settingsService.saveSettings({
      startDate: newStartDate.toISOString(),
      constraints: newConstraints,
      shiftHours: newShiftHours
    });

    // regenerate triggers via useEffect
  };

  // Derived state for current view
  const currentWeekStart = currentSchedule ? addWeeks(currentSchedule.startDate, viewWeek) : new Date();
  const currentWeekDays = currentSchedule
    ? currentSchedule.days.slice(viewWeek * 7, (viewWeek + 1) * 7)
    : [];

  const handlePrevWeek = () => setViewWeek(p => Math.max(0, p - 1));
  const handleNextWeek = () => setViewWeek(p => Math.min(DEFAULT_WEEKS - 1, p + 1));

  return (
    <div className="flex h-screen bg-slate-50 overflow-hidden relative">
      {/* Sidebar Navigation */}
      <div className={`fixed inset-y-0 left-0 z-30 bg-slate-900 text-slate-300 transition-all duration-300 ease-in-out ${isSidebarOpen ? 'w-72 translate-x-0' : 'w-0 -translate-x-full lg:translate-x-0'} lg:relative flex flex-col overflow-hidden`}>
        <div className="p-6 border-b border-slate-800 flex items-center justify-between shrink-0">
          <div className="flex items-center gap-2 font-bold text-white text-lg">
            <Calendar className="text-indigo-500" />
            <span>DialysisPro</span>
          </div>
          <button
            onClick={() => setIsSidebarOpen(false)}
            className="text-slate-500 hover:text-white transition-colors lg:hidden"
          >
            <ChevronLeft size={20} />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-4 space-y-6">
          <div>
            <div className="flex items-center justify-between mb-3">
              <h3 className="text-xs font-semibold text-slate-500 uppercase tracking-wider">Staff List</h3>
              <button onClick={handleAddStaff} className="text-[10px] bg-indigo-600 hover:bg-indigo-500 text-white px-2 py-1 rounded flex items-center gap-1 transition-colors">
                <Plus size={10} /> Add
              </button>
            </div>
            <div className="space-y-2">
              {staff.map(s => {
                const hasConstraints = s.blockedDays.length > 0 || s.unavailableDates.length > 0;
                const hasPrefs = s.preferences.maximizeSaturdays || s.preferences.wantExtraShifts;
                return (
                  <button
                    key={s.id}
                    onClick={() => setEditingStaff(s)}
                    className="w-full flex items-center gap-3 p-2 rounded hover:bg-slate-800 transition-colors text-left group border border-transparent hover:border-slate-700"
                  >
                    <div className={`w-3 h-3 rounded-full shadow-sm flex-shrink-0 ${s.color.split(' ')[0]}`} />
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center justify-between">
                        <span className="text-sm font-medium text-slate-200 truncate">{s.name}</span>
                        <span className="text-[10px] text-slate-500 ml-2">{s.role}</span>
                      </div>
                      <div className="flex gap-1 mt-1 flex-wrap">
                        {s.isFloat && <span className="text-[10px] text-sky-400 bg-sky-900/30 px-1 rounded">Float</span>}
                        {hasConstraints && <span className="text-[10px] text-red-400 bg-red-900/30 px-1 rounded">Cstr</span>}
                        {hasPrefs && <span className="text-[10px] text-indigo-400 bg-indigo-900/30 px-1 rounded">Pref</span>}
                      </div>
                    </div>
                  </button>
                )
              })}
            </div>
          </div>

          <div className="pt-4 border-t border-slate-800 space-y-2">
            <button
              onClick={() => setIsSettingsOpen(true)}
              className="w-full flex items-center justify-between p-2 rounded hover:bg-slate-800 transition-colors text-slate-400 hover:text-white"
            >
              <div className="flex items-center gap-2 text-sm font-medium">
                <Settings size={16} />
                <span>Global Settings</span>
              </div>
            </button>

            <button
              onClick={() => setIsBulkOpsOpen(true)}
              className="w-full flex items-center justify-between p-2 rounded hover:bg-slate-800 transition-colors text-slate-400 hover:text-white"
            >
              <div className="flex items-center gap-2 text-sm font-medium">
                <Download size={16} />
                <span>Import / Export</span>
              </div>
            </button>
          </div>
        </div>

        <div className="p-4 border-t border-slate-800 space-y-3">
          {/* Lock Checkboxes */}
          <div className="space-y-2">
            <button
              onClick={() => setLockSaturdays(!lockSaturdays)}
              className="w-full flex items-center justify-between p-2 bg-slate-800/50 rounded hover:bg-slate-800 border border-slate-700 hover:border-indigo-500/50 transition-colors"
            >
              <div className="flex items-center gap-2 text-sm text-slate-300">
                <div className={`w-4 h-4 rounded border flex items-center justify-center transition-colors ${lockSaturdays ? 'bg-indigo-600 border-indigo-600' : 'border-slate-500'}`}>
                  {lockSaturdays && <div className="w-2 h-2 bg-white rounded-sm" />}
                </div>
                <span>Lock Saturdays</span>
              </div>
              {lockSaturdays && <Lock size={14} className="text-indigo-400" />}
            </button>

            <button
              onClick={() => setLockRNs(!lockRNs)}
              className="w-full flex items-center justify-between p-2 bg-slate-800/50 rounded hover:bg-slate-800 border border-slate-700 hover:border-indigo-500/50 transition-colors"
            >
              <div className="flex items-center gap-2 text-sm text-slate-300">
                <div className={`w-4 h-4 rounded border flex items-center justify-center transition-colors ${lockRNs ? 'bg-indigo-600 border-indigo-600' : 'border-slate-500'}`}>
                  {lockRNs && <div className="w-2 h-2 bg-white rounded-sm" />}
                </div>
                <span>Lock RN Shifts</span>
              </div>
              {lockRNs && <Lock size={14} className="text-indigo-400" />}
            </button>

            <button
              onClick={() => setLockPCTs(!lockPCTs)}
              className="w-full flex items-center justify-between p-2 bg-slate-800/50 rounded hover:bg-slate-800 border border-slate-700 hover:border-indigo-500/50 transition-colors"
            >
              <div className="flex items-center gap-2 text-sm text-slate-300">
                <div className={`w-4 h-4 rounded border flex items-center justify-center transition-colors ${lockPCTs ? 'bg-indigo-600 border-indigo-600' : 'border-slate-500'}`}>
                  {lockPCTs && <div className="w-2 h-2 bg-white rounded-sm" />}
                </div>
                <span>Lock PCT Shifts</span>
              </div>
              {lockPCTs && <Lock size={14} className="text-indigo-400" />}
            </button>
          </div>

          <button
            onClick={regenerate}
            className="w-full flex items-center justify-center gap-2 bg-indigo-600 hover:bg-indigo-500 text-white py-2.5 px-4 rounded-lg transition-colors font-medium text-sm shadow-lg shadow-indigo-900/20"
          >
            <RefreshCw size={16} />
            Regenerate All
          </button>
        </div>
      </div>

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0 overflow-hidden relative">
        {/* Swap Error Toast */}
        {swapError && (
          <div className="absolute top-4 left-1/2 -translate-x-1/2 z-50 bg-red-100 text-red-800 px-4 py-3 rounded-lg shadow-lg border border-red-200 flex items-center gap-3 font-medium text-sm animate-in slide-in-from-top fade-in">
            <AlertCircle size={18} className="text-red-600 flex-shrink-0" />
            <span>{swapError}</span>
            <button onClick={() => setSwapError(null)} className="ml-2 opacity-50 hover:opacity-100 transition-opacity">
              &times;
            </button>
          </div>
        )}

        {/* Header */}
        <header className="bg-white border-b border-slate-200 shadow-sm z-10 flex items-center justify-between px-6 py-4">
          <div className="flex items-center gap-4">
            <button
              onClick={() => setIsSidebarOpen(!isSidebarOpen)}
              className="text-slate-500 hover:text-slate-800 p-2 hover:bg-slate-100 rounded-lg transition-colors"
              title={isSidebarOpen ? "Collapse Sidebar" : "Expand Sidebar"}
            >
              <Menu size={20} />
            </button>
            <h1 className="text-2xl font-bold text-slate-800">Schedule Builder</h1>
          </div>

          <div className="flex items-center gap-4 bg-slate-100 rounded-lg p-1">
            {viewMode === 'calendar' ? (
              <>
                <button onClick={handlePrevWeek} disabled={viewWeek === 0} className="p-2 hover:bg-white rounded-md disabled:opacity-30 transition-all text-slate-600 hover:text-indigo-600">
                  <ChevronLeft size={20} />
                </button>
                <div className="px-4 font-semibold text-slate-700 w-48 text-center select-none flex flex-col items-center">
                  <span>Week {viewWeek + 1}</span>
                  <span className="text-xs font-normal text-slate-500">{format(currentWeekStart, 'MMM d')} - {format(addDays(currentWeekStart, 6), 'MMM d')}</span>
                </div>
                <button onClick={handleNextWeek} disabled={viewWeek === DEFAULT_WEEKS - 1} className="p-2 hover:bg-white rounded-md disabled:opacity-30 transition-all text-slate-600 hover:text-indigo-600">
                  <ChevronRight size={20} />
                </button>
              </>
            ) : (
              <div className="px-4 font-semibold text-slate-700 select-none flex items-center gap-2">
                <Grid size={18} className="text-indigo-600" />
                <span>6-Week Master View</span>
              </div>
            )}
          </div>

          <div className="flex gap-4 items-center">
            <div className="flex bg-slate-100 p-1 rounded-lg border border-slate-200">
              <button
                onClick={() => setViewMode('calendar')}
                className={`p-2 rounded-md transition-all flex items-center gap-2 text-sm font-medium ${viewMode === 'calendar' ? 'bg-white shadow text-indigo-600' : 'text-slate-500 hover:text-slate-700'}`}
              >
                <List size={18} />
              </button>
              <button
                onClick={() => setViewMode('grid')}
                className={`p-2 rounded-md transition-all flex items-center gap-2 text-sm font-medium ${viewMode === 'grid' ? 'bg-white shadow text-indigo-600' : 'text-slate-500 hover:text-slate-700'}`}
              >
                <Grid size={18} />
              </button>
            </div>
          </div>
        </header>

        {/* Dashboard Content */}
        <main className="flex-1 overflow-hidden p-6 flex flex-col relative z-0">
          {viewMode === 'calendar' ? (
            <div className="grid grid-cols-1 xl:grid-cols-3 gap-6 h-full overflow-hidden">
              {/* Calendar View - Spans 2 cols */}
              <div className="xl:col-span-2 bg-white rounded-xl shadow-sm border border-slate-200 flex flex-col h-full overflow-hidden">
                <div className="p-4 border-b border-slate-200 flex justify-between items-center bg-slate-50/50">
                  <div className="flex items-center gap-4">
                    <h2 className="font-semibold text-slate-800 flex items-center gap-2">
                      <Calendar size={18} className="text-slate-400" />
                      Weekly Calendar
                    </h2>
                    <button
                      onClick={() => handleRegenerateWeek(viewWeek)}
                      className="text-[10px] bg-white border border-slate-200 hover:border-indigo-300 hover:text-indigo-600 px-2 py-1 rounded shadow-sm flex items-center gap-1 transition-all"
                      title="Reshuffle assignments for this week only"
                    >
                      <RotateCcw size={10} />
                      {lockSaturdays ? 'Reshuffle Weekdays' : 'Reshuffle Week'}
                    </button>
                  </div>
                  <div className="flex gap-4 text-xs font-medium">
                    <span className="flex items-center gap-1.5"><span className="w-2.5 h-2.5 rounded-full bg-blue-400"></span> PCT</span>
                    <span className="flex items-center gap-1.5"><span className="w-2.5 h-2.5 rounded-full bg-red-400"></span> RN</span>
                    {lockSaturdays && <span className="flex items-center gap-1 text-indigo-600"><Lock size={10} /> Saturdays Locked</span>}
                    {lockRNs && <span className="flex items-center gap-1 text-indigo-600"><Lock size={10} /> RNs Locked</span>}
                    {lockPCTs && <span className="flex items-center gap-1 text-indigo-600"><Lock size={10} /> PCTs Locked</span>}
                  </div>
                </div>

                <div className="flex-1 overflow-auto">
                  <div className="grid grid-cols-7 min-w-[800px] h-full divide-x divide-slate-200">
                    {/* Headers */}
                    {['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].map((d, i) => (
                      <div key={d} className={`bg-slate-50 py-3 text-center text-xs font-bold text-slate-500 uppercase tracking-wider border-b border-slate-200 ${i === 0 || i === 6 ? 'bg-slate-100/50' : ''}`}>
                        {d}
                      </div>
                    ))}

                    {/* Days */}
                    {currentWeekDays.map((day, idx) => {
                      const isToday = isSameDay(day.date, new Date());
                      // Calculate actual day index from total currentSchedule
                      const dayIndex = viewWeek * 7 + idx;
                      const isSat = getDay(day.date) === 6;

                      return (
                        <div key={idx} className={`flex flex-col p-2 ${day.isClosed ? 'bg-slate-50 pattern-diagonal-lines opacity-75' : 'bg-white'} min-h-[300px] group/day relative`}>
                          <div className="flex items-center justify-between mb-2">
                            <button
                              onClick={() => handleRegenerateDay(dayIndex)}
                              className={`opacity-0 group-hover/day:opacity-100 text-slate-400 hover:text-indigo-600 transition-opacity p-1 ${isSat && lockSaturdays ? 'hidden' : ''}`}
                              title="Reshuffle this day"
                            >
                              <RotateCcw size={12} />
                            </button>
                            <div className={`text-right text-sm font-medium ${isToday ? 'bg-indigo-600 text-white w-7 h-7 rounded-full flex items-center justify-center shadow-md' : 'text-slate-400'}`}>
                              {isSat && lockSaturdays && <Lock size={8} className="inline mr-1 -mt-0.5 text-slate-300" />}
                              {format(day.date, 'd')}
                            </div>
                          </div>

                          <div className="space-y-1.5 flex-1">
                            {day.isClosed ? (
                              <div className="h-full flex flex-col items-center justify-center text-slate-300 gap-2">
                                <div className="w-12 h-0.5 bg-slate-200"></div>
                                <span className="text-sm font-medium italic">Closed</span>
                                <div className="w-12 h-0.5 bg-slate-200"></div>
                              </div>
                            ) : (
                              <>
                                {/* Group by role for visual clarity */}
                                {['RN', 'PCT'].map((role, idx) => {
                                  const roleAssigns = day.assignments.filter(a => a.role === role);

                                  // Custom sort order
                                  const pctOrder = [1, 6, 2, 4, 3, 5];
                                  const rnOrder = [1, 2];

                                  roleAssigns.sort((a, b) => {
                                    const orderA = role === 'PCT' ? pctOrder.indexOf(a.position) : rnOrder.indexOf(a.position);
                                    const orderB = role === 'PCT' ? pctOrder.indexOf(b.position) : rnOrder.indexOf(b.position);

                                    const finalA = orderA === -1 ? 99 : orderA;
                                    const finalB = orderB === -1 ? 99 : orderB;

                                    return finalA - finalB;
                                  });

                                  if (roleAssigns.length === 0) return null;
                                  return (
                                    <React.Fragment key={role}>
                                      {idx > 0 && day.assignments.some(a => a.role === 'RN') && <div className="w-full h-px bg-slate-300 my-2"></div>}
                                      <div className="space-y-1 mb-2 last:mb-0">
                                        {roleAssigns.map(assign => {
                                          const s = staff.find(st => st.id === assign.staffId);
                                          const isUnfilled = assign.staffId === 'unfilled';
                                          return (
                                            <div
                                              key={assign.id}
                                              onClick={() => handleAssignmentClick(dayIndex, assign.id)}
                                              className={`
                                                   text-xs px-2 py-1.5 rounded-md border shadow-sm flex justify-between items-center transition-all hover:scale-[1.02] cursor-pointer
                                                   ${isUnfilled ? 'bg-red-50 border-red-200 text-red-800 border-dashed' : s?.color}
                                                   ${assign.isAlert ? 'ring-2 ring-red-500 ring-offset-1' : ''}
                                                   ${swapSource?.assignmentId === assign.id ? 'ring-2 ring-indigo-500 ring-offset-2 scale-[1.02] z-10' : ''}
                                                 `}
                                              title={assign.alertMessage}
                                            >
                                              <span className="font-bold tracking-tight flex items-center gap-1">
                                                {assign.isAlert && <AlertCircle size={12} className="text-red-500" />}
                                                {assign.label}
                                              </span>
                                              <span className="opacity-90 font-medium truncate ml-2 max-w-[80px]">{s?.name || 'OPEN'}</span>
                                            </div>
                                          );
                                        })}
                                      </div>
                                    </React.Fragment>
                                  )
                                })}
                              </>
                            )}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                </div>
              </div>

              {/* Right Panel: Stats & Alerts (Full Height) */}
              <div className="flex flex-col gap-6 h-full overflow-hidden">
                <div className="flex-1 h-full">
                  <StatsPanel stats={stats} coverageIssues={coverageIssues} />
                </div>
              </div>
            </div>
          ) : (
            // GRID VIEW
            <div className="flex-1 bg-white rounded-xl shadow-sm border border-slate-200 overflow-hidden flex flex-col">
              <div className="overflow-auto flex-1">
                <table className="border-collapse w-full">
                  <thead>
                    <tr>
                      <th className="sticky left-0 top-0 z-20 bg-slate-50 border-b border-r border-slate-200 p-3 text-left text-xs font-bold text-slate-500 uppercase w-48 shadow-sm">
                        Staff Member
                      </th>
                      {currentSchedule?.days.map((day, i) => (
                        <th key={i} className={`sticky top-0 z-10 bg-slate-50 border-b border-slate-200 p-2 text-center text-xs font-semibold text-slate-500 whitespace-nowrap min-w-[60px] ${getDay(day.date) === 0 ? 'bg-slate-100 border-l border-slate-300' : ''}`}>
                          {format(day.date, 'EEE')}<br />
                          <span className="text-slate-400 font-normal">{format(day.date, 'M/d')}</span>
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {staff.map(s => (
                      <tr key={s.id} className="hover:bg-slate-50/50">
                        <td className="sticky left-0 z-10 bg-white border-b border-r border-slate-200 p-2 text-sm font-medium text-slate-700 shadow-[2px_0_5px_-2px_rgba(0,0,0,0.1)]">
                          <div className="flex items-center gap-2">
                            <span className={`w-2.5 h-2.5 rounded-full ${s.color.split(' ')[0]}`}></span>
                            {s.name} <span className="text-xs text-slate-400 font-normal ml-1">({s.role})</span>
                          </div>
                        </td>
                        {currentSchedule?.days.map((day, i) => {
                          const assignment = day.assignments.find(a => a.staffId === s.id);
                          const isClosed = day.isClosed;
                          const dayOfWeek = getDay(day.date);

                          // BORDER LOGIC
                          let borderClass = '';
                          if (assignment) {
                            const isTTS = dayOfWeek === 2 || dayOfWeek === 4 || dayOfWeek === 6;
                            if (assignment.role === 'PCT' && assignment.position === 1) {
                              borderClass = 'border-2 border-emerald-500';
                            } else if (assignment.role === 'PCT' && assignment.position === 6 && !isTTS) {
                              borderClass = 'border-2 border-red-500';
                            } else if (assignment.role === 'PCT' && assignment.position === 3 && isTTS) {
                              borderClass = 'border-2 border-red-500';
                            } else if (assignment.role === 'RN' && assignment.position === 1) {
                              borderClass = 'border-2 border-emerald-500';
                            }
                          }

                          const isPTO = !assignment && !isClosed && (s.unavailableDates || []).includes(format(day.date, 'yyyy-MM-dd'));

                          return (
                            <td
                              key={i}
                              className={`
                                border-b border-slate-100 p-1 text-center text-xs h-12
                                ${dayOfWeek === 0 ? 'bg-slate-100/50 border-l border-slate-200' : ''}
                                ${isClosed && dayOfWeek !== 0 ? 'bg-slate-50/50' : ''}
                              `}
                            >
                              {assignment ? (
                                <div
                                  onClick={() => handleAssignmentClick(i, assignment.id)}
                                  className={`
                                     inline-flex items-center justify-center px-1.5 py-1 rounded text-[10px] font-bold shadow-sm whitespace-nowrap w-full h-full cursor-pointer transition-all
                                     ${s.color}
                                     ${borderClass}
                                     ${assignment.isAlert ? 'ring-2 ring-red-500 ring-offset-1' : ''}
                                     ${swapSource?.assignmentId === assignment.id ? 'ring-2 ring-indigo-500 ring-offset-2 scale-[1.05] z-10' : ''}
                                   `}
                                  title={assignment.alertMessage}>
                                  {assignment.isAlert && <AlertCircle size={10} className="text-red-500 mr-1" />}
                                  {assignment.label}
                                </div>
                              ) : isPTO ? (
                                <div className="inline-flex items-center justify-center px-1.5 py-1 rounded text-[10px] font-bold shadow-sm whitespace-nowrap w-full h-full bg-slate-200 text-slate-500 border border-slate-300">
                                  RO
                                </div>
                              ) : (
                                isClosed ? <span className="text-slate-300 text-[10px] italic"></span> :
                                  <span className="text-slate-200">-</span>
                              )}
                            </td>
                          );
                        })}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </main>
      </div>

      {/* Staff Editor Modal */}
      {editingStaff && (
        <StaffEditor
          staff={editingStaff}
          onSave={handleUpdateStaff}
          onDelete={handleDeleteStaff}
          onClose={() => setEditingStaff(null)}
        />
      )}

      {/* Global Settings Modal */}
      <SettingsModal
        isOpen={isSettingsOpen}
        onClose={() => setIsSettingsOpen(false)}
        startDate={startDate}
        constraints={constraints}
        shiftHours={shiftHours}
        onSave={handleSaveSettings}
      />

      <BulkOperationsModal
        isOpen={isBulkOpsOpen}
        onClose={() => setIsBulkOpsOpen(false)}
        schedule={currentSchedule}
        staff={staff}
        onUpdateStaff={handleBulkStaffUpdate}
        onImportFullSchedule={(jsonString) => {
          const { schedule, errors } = parseFullScheduleJSON(jsonString);
          if (schedule) {
            // Set flag BEFORE state updates so the clearing useEffect skips
            isImportingRef.current = true;
            setStartDate(schedule.startDate);
            setManualSchedule(schedule);
            scheduleService.saveScheduleLocally(schedule);
          }
          if (errors.length > 0) {
            alert(errors.join('\n'));
          } else {
            setIsBulkOpsOpen(false);
          }
        }}
        onExportFullSchedule={() => {
          if (currentSchedule) {
            exportFullScheduleJSON(currentSchedule);
          }
        }}
      />
    </div>
  );
}

export default App;
