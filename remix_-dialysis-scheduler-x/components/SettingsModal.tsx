import React, { useState, useMemo } from 'react';
import { DailyConstraint, ShiftHoursConfig, ShiftConstraint } from '../types';
import { X, Save, Calendar, Clock, Info, ShieldAlert } from 'lucide-react';
import { format } from 'date-fns';
import { DEFAULT_SHIFT_HOURS } from '../constants';

interface SettingsModalProps {
  isOpen: boolean;
  onClose: () => void;
  startDate: Date;
  constraints: DailyConstraint;
  shiftHours: ShiftHoursConfig;
  onSave: (newStartDate: Date, newConstraints: DailyConstraint, newShiftHours: ShiftHoursConfig) => void;
}

export const SettingsModal: React.FC<SettingsModalProps> = ({ isOpen, onClose, startDate, constraints, shiftHours, onSave }) => {
  const [dateStr, setDateStr] = useState(format(startDate, 'yyyy-MM-dd'));
  const [localConstraints, setLocalConstraints] = useState<DailyConstraint>(() => 
    constraints ? JSON.parse(JSON.stringify(constraints)) : {}
  );
  const [localShiftHours, setLocalShiftHours] = useState<ShiftHoursConfig>(() => 
    shiftHours ? JSON.parse(JSON.stringify(shiftHours)) : JSON.parse(JSON.stringify(DEFAULT_SHIFT_HOURS))
  );
  const [activeTab, setActiveTab] = useState<'schedule' | 'hours' | 'rules'>('schedule');
  const [activeDayTab, setActiveDayTab] = useState('1'); // Mon

  // Reset local state when modal opens
  React.useEffect(() => {
    if (isOpen) {
      setDateStr(format(startDate, 'yyyy-MM-dd'));
      setLocalConstraints(JSON.parse(JSON.stringify(constraints)));
      setLocalShiftHours(shiftHours ? JSON.parse(JSON.stringify(shiftHours)) : JSON.parse(JSON.stringify(DEFAULT_SHIFT_HOURS)));
    }
  }, [isOpen, startDate, constraints, shiftHours]);

  // Calculate max positions needed for configuration
  const maxPositions = useMemo(() => {
    const max = { PCT: 0, RN: 0 };
    if (localConstraints) {
      Object.values(localConstraints).forEach((dayReqs: any) => {
        if (Array.isArray(dayReqs)) {
          dayReqs.forEach((req: ShiftConstraint) => {
            if (req && req.role && typeof req.count === 'number') {
              if (req.count > max[req.role]) {
                max[req.role] = req.count;
              }
            }
          });
        }
      });
    }
    // Ensure at least 6 for PCT and 3 for RN as per initial reqs just in case constraints are low
    return {
      PCT: Math.max(max.PCT, 6),
      RN: Math.max(max.RN, 3)
    };
  }, [localConstraints]);

  if (!isOpen) return null;

  const days = [
    { id: '1', label: 'Monday' },
    { id: '2', label: 'Tuesday' },
    { id: '3', label: 'Wednesday' },
    { id: '4', label: 'Thursday' },
    { id: '5', label: 'Friday' },
    { id: '6', label: 'Saturday' },
    { id: '0', label: 'Sunday' },
  ];

  const handleConstraintChange = (dayId: string, role: 'RN' | 'PCT', val: string) => {
    const num = parseInt(val) || 0;
    setLocalConstraints(prev => {
      const dayConstraints = prev[dayId] ? [...prev[dayId]] : [];
      const roleIndex = dayConstraints.findIndex(c => c.role === role);
      
      if (roleIndex >= 0) {
        dayConstraints[roleIndex] = { ...dayConstraints[roleIndex], count: num };
      } else {
        dayConstraints.push({ role, count: num });
      }
      
      return { ...prev, [dayId]: dayConstraints };
    });
  };

  const handleHourChange = (role: string, position: number, val: string) => {
    const num = parseFloat(val) || 0;
    setLocalShiftHours(prev => ({
      ...prev,
      [role]: {
        ...(prev[role] || {}),
        [position]: num
      }
    }));
  };

  const getCount = (dayId: string, role: 'RN' | 'PCT') => {
    return localConstraints[dayId]?.find(c => c.role === role)?.count || 0;
  };

  const handleSave = () => {
    // Basic validation
    let parsedDate = startDate;
    try {
      parsedDate = new Date(dateStr + 'T00:00:00');
      if (isNaN(parsedDate.getTime())) throw new Error("Invalid date");
    } catch (e) {
      alert("Invalid date format");
      return;
    }

    onSave(parsedDate, localConstraints, localShiftHours);
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-sm">
      <div className="bg-white rounded-xl shadow-2xl max-w-2xl w-full max-h-[90vh] flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-slate-200">
          <h2 className="text-xl font-bold text-slate-800 flex items-center gap-2">
            Global Settings
          </h2>
          <button onClick={onClose} className="p-2 hover:bg-slate-100 rounded-lg text-slate-500">
            <X size={20} />
          </button>
        </div>

        {/* Tab Navigation */}
        <div className="flex border-b border-slate-200 px-4">
          <button 
            onClick={() => setActiveTab('schedule')}
            className={`px-4 py-3 text-sm font-medium border-b-2 transition-colors flex items-center gap-2 ${activeTab === 'schedule' ? 'border-indigo-600 text-indigo-600' : 'border-transparent text-slate-500 hover:text-slate-700'}`}
          >
            <Calendar size={16} />
            Schedule Constraints
          </button>
          <button 
            onClick={() => setActiveTab('hours')}
            className={`px-4 py-3 text-sm font-medium border-b-2 transition-colors flex items-center gap-2 ${activeTab === 'hours' ? 'border-indigo-600 text-indigo-600' : 'border-transparent text-slate-500 hover:text-slate-700'}`}
          >
            <Clock size={16} />
            Shift Hours
          </button>
          <button 
            onClick={() => setActiveTab('rules')}
            className={`px-4 py-3 text-sm font-medium border-b-2 transition-colors flex items-center gap-2 ${activeTab === 'rules' ? 'border-indigo-600 text-indigo-600' : 'border-transparent text-slate-500 hover:text-slate-700'}`}
          >
            <Info size={16} />
            System Rules
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-6 space-y-8">
          {activeTab === 'schedule' && (
            <>
              <section>
                <h3 className="text-sm font-bold text-slate-700 mb-3 flex items-center gap-2">
                  <Calendar size={16} />
                  Schedule Start Date
                </h3>
                <div className="flex gap-2 items-center">
                  <input 
                    type="date" 
                    value={dateStr}
                    onChange={(e) => setDateStr(e.target.value)}
                    className="border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                  <span className="text-xs text-slate-500">
                    Changing this will regenerate the entire schedule.
                  </span>
                </div>
              </section>

              <hr className="border-slate-100" />

              {/* Daily Constraints */}
              <section>
                <div className="flex items-center justify-between mb-3">
                  <h3 className="text-sm font-bold text-slate-700">Daily Staffing Requirements</h3>
                </div>
                
                <div className="flex flex-col md:flex-row gap-4 h-full">
                   {/* Tabs */}
                   <div className="flex md:flex-col gap-1 overflow-x-auto pb-2 md:pb-0 md:w-32 flex-shrink-0 border-b md:border-b-0 md:border-r border-slate-200">
                     {days.map(d => (
                       <button
                         key={d.id}
                         onClick={() => setActiveDayTab(d.id)}
                         className={`px-3 py-2 text-sm text-left rounded-lg transition-colors whitespace-nowrap ${activeDayTab === d.id ? 'bg-indigo-50 text-indigo-700 font-medium' : 'text-slate-600 hover:bg-slate-50'}`}
                       >
                         {d.label}
                       </button>
                     ))}
                   </div>

                   {/* Content */}
                   <div className="flex-1 bg-slate-50 p-4 rounded-lg border border-slate-200">
                      <h4 className="font-semibold text-slate-800 mb-4">{days.find(d => d.id === activeDayTab)?.label} Requirements</h4>
                      
                      <div className="space-y-4">
                        <div>
                          <label className="block text-xs font-semibold text-slate-500 uppercase tracking-wider mb-1">PCT Count</label>
                          <input 
                            type="number" 
                            min="0"
                            value={getCount(activeDayTab, 'PCT')}
                            onChange={(e) => handleConstraintChange(activeDayTab, 'PCT', e.target.value)}
                            className="w-full border border-slate-300 rounded px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:outline-none"
                          />
                        </div>
                        <div>
                          <label className="block text-xs font-semibold text-slate-500 uppercase tracking-wider mb-1">RN Count</label>
                          <input 
                            type="number" 
                            min="0"
                            value={getCount(activeDayTab, 'RN')}
                            onChange={(e) => handleConstraintChange(activeDayTab, 'RN', e.target.value)}
                            className="w-full border border-slate-300 rounded px-3 py-2 focus:ring-2 focus:ring-indigo-500 focus:outline-none"
                          />
                        </div>
                        {getCount(activeDayTab, 'PCT') === 0 && getCount(activeDayTab, 'RN') === 0 && (
                          <div className="text-xs text-amber-600 bg-amber-50 p-2 rounded border border-amber-200">
                            This day will be marked as CLOSED.
                          </div>
                        )}
                      </div>
                   </div>
                </div>
              </section>
            </>
          )}

          {activeTab === 'hours' && (
             <section>
                <div className="flex items-start gap-4 mb-4 bg-blue-50 p-3 rounded-lg border border-blue-100 text-blue-800">
                  <Clock className="mt-0.5 shrink-0" size={18} />
                  <div>
                    <h4 className="text-sm font-bold">Shift Hours Configuration</h4>
                    <p className="text-xs mt-1">
                      Define the credited hours for each position assignment. This calculates the "Total Hours" in the dashboard.
                    </p>
                  </div>
                </div>

                <div className="grid grid-cols-1 md:grid-cols-2 gap-8">
                  {/* PCT Hours */}
                  <div className="space-y-3">
                    <h4 className="font-semibold text-slate-700 flex items-center gap-2">
                       <span className="w-2 h-2 rounded-full bg-blue-400"></span> PCT Positions
                    </h4>
                    <div className="bg-slate-50 rounded-lg border border-slate-200 overflow-hidden">
                      {Array.from({ length: maxPositions.PCT }).map((_, idx) => {
                        const pos = idx + 1;
                        return (
                          <div key={pos} className="flex items-center justify-between p-3 border-b border-slate-200 last:border-0 hover:bg-white transition-colors">
                            <span className="text-sm font-medium text-slate-600">PCT {pos}</span>
                            <div className="flex items-center gap-2">
                              <input 
                                type="number" 
                                step="0.5"
                                value={localShiftHours['PCT']?.[pos] || 0}
                                onChange={(e) => handleHourChange('PCT', pos, e.target.value)}
                                className="w-20 text-right border border-slate-300 rounded px-2 py-1 text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
                              />
                              <span className="text-xs text-slate-400 w-8">hrs</span>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  </div>

                  {/* RN Hours */}
                  <div className="space-y-3">
                    <h4 className="font-semibold text-slate-700 flex items-center gap-2">
                       <span className="w-2 h-2 rounded-full bg-red-400"></span> RN Positions
                    </h4>
                    <div className="bg-slate-50 rounded-lg border border-slate-200 overflow-hidden">
                      {Array.from({ length: maxPositions.RN }).map((_, idx) => {
                        const pos = idx + 1;
                        return (
                          <div key={pos} className="flex items-center justify-between p-3 border-b border-slate-200 last:border-0 hover:bg-white transition-colors">
                            <span className="text-sm font-medium text-slate-600">RN {pos}</span>
                            <div className="flex items-center gap-2">
                              <input 
                                type="number" 
                                step="0.5"
                                value={localShiftHours['RN']?.[pos] || 0}
                                onChange={(e) => handleHourChange('RN', pos, e.target.value)}
                                className="w-20 text-right border border-slate-300 rounded px-2 py-1 text-sm focus:ring-2 focus:ring-indigo-500 outline-none"
                              />
                              <span className="text-xs text-slate-400 w-8">hrs</span>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                </div>
             </section>
          )}

          {activeTab === 'rules' && (
             <section>
                <div className="flex items-start gap-4 mb-6 bg-slate-50 p-4 rounded-lg border border-slate-200">
                  <ShieldAlert className="mt-0.5 shrink-0 text-slate-500" size={20} />
                  <div>
                    <h4 className="text-sm font-bold text-slate-800">Hard-Coded Constraints</h4>
                    <p className="text-xs text-slate-600 mt-1">
                      These are the rules programmed into the scheduling algorithm. They are applied automatically during generation, prioritized in the order listed below (highest priority first).
                    </p>
                  </div>
                </div>

                <div className="space-y-4">
                  {[
                    { title: "1. Staff Availability", desc: "Blocked days (e.g. 'No Tuesdays') and specific Time Off requests are strictly respected. A staff member will never be scheduled on a day they are unavailable.", type: 'hard' },
                    { title: "2. Float Staff Priority", desc: "Staff marked as 'Float' are guaranteed to work on their designated float days if they are available.", type: 'hard' },
                    { title: "3. RN Consecutive Days", desc: "The algorithm heavily penalizes scheduling an RN for 3 days in a row. It attempts to limit blocks to 2 days maximum.", type: 'soft' },
                    { title: "4. PCT Saturday Minimum", desc: "All PCTs must work at least 2 Saturdays per schedule block. If a PCT has fewer than 2, they get massive priority for Saturday shifts.", type: 'hard' },
                    { title: "5. PCT Minimum Days Target", desc: "The algorithm attempts to assign all PCTs 4 days per week (or 3 if 'Prefer 3 Days' is set).", type: 'soft' },
                    { title: "6. PCT Max Shift Limit", desc: "PCTs are strictly limited to 4 days (or 3 if preferred) unless 'Wants Extra Shifts' is checked. If checked, they are preferred for extra shifts only after everyone else meets their minimum.", type: 'hard' },
                    { title: "7. PCT Opener/Closer", desc: "PCT Position 1 is restricted to staff with 'Can Open' skill. PCT Position 6 is restricted to 'Can Close'.", type: 'hard' },
                    { title: "8. RN Saturday Rotation", desc: "If an RN worked the previous Saturday, they are heavily penalized for the next Saturday to ensure rotation.", type: 'soft' },
                  ].map((rule, idx) => (
                    <div key={idx} className="flex gap-4 p-3 border border-slate-100 rounded-lg hover:bg-slate-50 transition-colors">
                       <div className={`mt-1 w-2 h-2 rounded-full shrink-0 ${rule.type === 'hard' ? 'bg-red-500' : 'bg-amber-500'}`} title={rule.type === 'hard' ? 'Hard Constraint' : 'Soft Constraint'} />
                       <div>
                         <h5 className="text-sm font-bold text-slate-800">{rule.title}</h5>
                         <p className="text-xs text-slate-500 mt-1 leading-relaxed">{rule.desc}</p>
                       </div>
                    </div>
                  ))}
                </div>

                <div className="mt-6 flex gap-4 text-xs text-slate-400 justify-center">
                   <span className="flex items-center gap-2"><span className="w-2 h-2 rounded-full bg-red-500"></span> Strict Rule</span>
                   <span className="flex items-center gap-2"><span className="w-2 h-2 rounded-full bg-amber-500"></span> High Priority Preference</span>
                </div>
             </section>
          )}
        </div>

        {/* Footer */}
        <div className="p-4 border-t border-slate-200 bg-slate-50 flex justify-end gap-3 rounded-b-xl">
          <button onClick={onClose} className="px-4 py-2 text-sm font-medium text-slate-600 hover:bg-slate-200 rounded-lg transition-colors">
            Close
          </button>
          <button onClick={handleSave} className="px-6 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-500 rounded-lg shadow-sm transition-colors flex items-center gap-2">
            <Save size={16} />
            Save Settings
          </button>
        </div>
      </div>
    </div>
  );
};