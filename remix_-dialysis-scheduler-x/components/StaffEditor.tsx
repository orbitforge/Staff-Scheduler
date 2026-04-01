import React, { useState } from 'react';
import { Staff } from '../types';
import { X, Plus, Trash2, Calendar as CalendarIcon, CheckSquare, Square, Anchor, Award, ArrowRight } from 'lucide-react';
import { format, parseISO, eachDayOfInterval, isValid, isAfter, isBefore } from 'date-fns';

interface StaffEditorProps {
  staff: Staff;
  onSave: (updatedStaff: Staff) => void;
  onDelete: (staffId: string) => void;
  onClose: () => void;
}

export const StaffEditor: React.FC<StaffEditorProps> = ({ staff, onSave, onDelete, onClose }) => {
  const [name, setName] = useState(staff.name);
  const [role, setRole] = useState(staff.role);
  const [color, setColor] = useState(staff.color);
  const [blockedDays, setBlockedDays] = useState<number[]>(staff.blockedDays || []);
  const [unavailableDates, setUnavailableDates] = useState<string[]>(staff.unavailableDates || []);
  const [requestedDaysOn, setRequestedDaysOn] = useState<{ date: string, preference: 'open' | 'close' | 'any' }[]>(staff.requestedDaysOn || []);

  // Date Input State
  const [dateMode, setDateMode] = useState<'single' | 'range'>('single');
  const [singleDate, setSingleDate] = useState('');
  const [rangeStart, setRangeStart] = useState('');
  const [rangeEnd, setRangeEnd] = useState('');

  // Requested Days On State
  const [reqDate, setReqDate] = useState('');
  const [reqPref, setReqPref] = useState<'open' | 'close' | 'any'>('any');

  const addRequestedDayOn = () => {
    if (reqDate) {
      const exists = requestedDaysOn.some(r => r.date === reqDate);
      if (!exists) {
        setRequestedDaysOn(prev => [...prev, { date: reqDate, preference: reqPref }].sort((a, b) => a.date.localeCompare(b.date)));
      }
      setReqDate('');
      setReqPref('any');
    }
  };

  const removeRequestedDayOn = (date: string) => {
    setRequestedDaysOn(prev => prev.filter(r => r.date !== date));
  };

  // Qualifications (PCT)
  const [canOpen, setCanOpen] = useState(staff.canOpen !== false);
  const [canClose, setCanClose] = useState(staff.canClose !== false);

  // Preferences
  const [maximizeSaturdays, setMaximizeSaturdays] = useState(staff.preferences?.maximizeSaturdays || false);
  const [wantExtraShifts, setWantExtraShifts] = useState(staff.preferences?.wantExtraShifts || false);
  const [preferThreeDays, setPreferThreeDays] = useState(staff.preferences?.preferThreeDays || false);
  const [preferFourDaysInARow, setPreferFourDaysInARow] = useState(staff.preferences?.preferFourDaysInARow || false);
  const [maxTwoConsecutive, setMaxTwoConsecutive] = useState(staff.preferences?.maxTwoConsecutive || false);

  // Float
  const [isFloat, setIsFloat] = useState(staff.isFloat || false);
  const [floatDays, setFloatDays] = useState<number[]>(staff.floatDays || []);

  const daysOfWeek = [
    { id: 0, label: 'Sun' },
    { id: 1, label: 'Mon' },
    { id: 2, label: 'Tue' },
    { id: 3, label: 'Wed' },
    { id: 4, label: 'Thu' },
    { id: 5, label: 'Fri' },
    { id: 6, label: 'Sat' },
  ];

  const toggleDay = (dayId: number) => {
    setBlockedDays(prev =>
      prev.includes(dayId) ? prev.filter(d => d !== dayId) : [...prev, dayId]
    );
  };

  const toggleFloatDay = (dayId: number) => {
    setFloatDays(prev =>
      prev.includes(dayId) ? prev.filter(d => d !== dayId) : [...prev, dayId]
    );
  };

  const addDates = () => {
    let newDatesToAdd: string[] = [];

    if (dateMode === 'single') {
      if (singleDate && !unavailableDates.includes(singleDate)) {
        newDatesToAdd.push(singleDate);
        setSingleDate('');
      }
    } else {
      // Range Mode
      if (rangeStart && rangeEnd) {
        const start = parseISO(rangeStart);
        const end = parseISO(rangeEnd);

        if (isValid(start) && isValid(end) && !isBefore(end, start)) {
          const interval = eachDayOfInterval({ start, end });
          const formattedInterval = interval.map(d => format(d, 'yyyy-MM-dd'));
          newDatesToAdd = formattedInterval.filter(d => !unavailableDates.includes(d));

          setRangeStart('');
          setRangeEnd('');
        }
      }
    }

    if (newDatesToAdd.length > 0) {
      setUnavailableDates(prev => [...prev, ...newDatesToAdd].sort());
    }
  };

  const removeDate = (date: string) => {
    setUnavailableDates(prev => prev.filter(d => d !== date));
  };

  const handleSave = () => {
    if (!name.trim()) return;

    let finalUnavailableDates = [...unavailableDates];

    // Auto-add pending dates
    if (dateMode === 'single' && singleDate && !finalUnavailableDates.includes(singleDate)) {
      finalUnavailableDates.push(singleDate);
    } else if (dateMode === 'range' && rangeStart && rangeEnd) {
      const start = parseISO(rangeStart);
      const end = parseISO(rangeEnd);
      if (isValid(start) && isValid(end) && !isBefore(end, start)) {
        const interval = eachDayOfInterval({ start, end });
        const formattedInterval = interval.map(d => format(d, 'yyyy-MM-dd'));
        const newDates = formattedInterval.filter(d => !finalUnavailableDates.includes(d));
        finalUnavailableDates = [...finalUnavailableDates, ...newDates];
      }
    }

    finalUnavailableDates.sort();

    onSave({
      ...staff,
      name,
      role,
      color,
      blockedDays,
      unavailableDates: finalUnavailableDates,
      isFloat,
      floatDays: isFloat ? floatDays : [],
      canOpen,
      canClose,
      preferences: {
        maximizeSaturdays,
        wantExtraShifts,
        preferThreeDays,
        preferFourDaysInARow,
        maxTwoConsecutive
      },
      requestedDaysOn
    });
  };

  const handleDelete = () => {
    if (confirm(`Are you sure you want to remove ${staff.name} from the staff list?`)) {
      onDelete(staff.id);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
      <div className="bg-white rounded-xl shadow-2xl max-w-lg w-full max-h-[90vh] flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-slate-200">
          <div className="flex items-center gap-3">
            <div className={`w-4 h-4 rounded-full ${staff.color.split(' ')[0]}`}></div>
            <div>
              <h2 className="text-xl font-bold text-slate-800">{staff.name || 'New Staff'}</h2>
              <p className="text-xs text-slate-500 font-medium">Edit Details</p>
            </div>
          </div>
          <button onClick={onClose} className="p-2 hover:bg-slate-100 rounded-lg text-slate-500">
            <X size={20} />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-6 space-y-6">
          {/* Basic Info */}
          <section className="grid grid-cols-2 gap-4">
            <div className="col-span-2 sm:col-span-1">
              <label className="block text-xs font-semibold text-slate-500 uppercase tracking-wider mb-1">Name</label>
              <input
                type="text"
                value={name}
                onChange={e => setName(e.target.value)}
                className="w-full border border-slate-300 rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                placeholder="Staff Name"
              />
            </div>
            <div className="col-span-2 sm:col-span-1">
              <label className="block text-xs font-semibold text-slate-500 uppercase tracking-wider mb-1">Role</label>
              <select
                value={role}
                onChange={e => setRole(e.target.value as 'RN' | 'PCT')}
                className="w-full border border-slate-300 rounded px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
              >
                <option value="PCT">PCT</option>
                <option value="RN">RN</option>
              </select>
            </div>
            <div className="col-span-2">
              <label className="block text-xs font-semibold text-slate-500 uppercase tracking-wider mb-2">Color Label</label>
              <div className="flex flex-wrap gap-2">
                {[
                  'bg-blue-100 text-blue-900 border-blue-300',
                  'bg-emerald-100 text-emerald-900 border-emerald-300',
                  'bg-purple-100 text-purple-900 border-purple-300',
                  'bg-amber-100 text-amber-900 border-amber-300',
                  'bg-pink-100 text-pink-900 border-pink-300',
                  'bg-cyan-100 text-cyan-900 border-cyan-300',
                  'bg-rose-100 text-rose-900 border-rose-300',
                  'bg-violet-100 text-violet-900 border-violet-300',
                  'bg-orange-100 text-orange-900 border-orange-300',
                  'bg-teal-100 text-teal-900 border-teal-300',
                  'bg-red-100 text-red-900 border-red-300',
                  'bg-slate-100 text-slate-900 border-slate-300'
                ].map(c => (
                  <button
                    key={c}
                    onClick={() => setColor(c)}
                    className={`w-8 h-8 rounded-full border-2 transition-transform ${c.split(' ')[0]} ${color === c ? 'scale-110 border-slate-800 shadow-md' : 'border-transparent hover:scale-105'}`}
                    title="Select color"
                  />
                ))}
              </div>
            </div>
          </section>

          {/* PCT Qualifications */}
          {role === 'PCT' && (
            <section className="bg-indigo-50 p-4 rounded-lg border border-indigo-100">
              <div className="flex items-center gap-2 mb-3">
                <Award size={18} className="text-indigo-600" />
                <h3 className="font-semibold text-indigo-900">Skills & Qualifications</h3>
              </div>
              <div className="space-y-2">
                <button
                  onClick={() => setCanOpen(!canOpen)}
                  className="w-full flex items-center gap-2 px-3 py-2 bg-white/50 hover:bg-white rounded-md transition-colors text-left"
                >
                  <div className={canOpen ? 'text-indigo-600' : 'text-slate-400'}>
                    {canOpen ? <CheckSquare size={18} /> : <Square size={18} />}
                  </div>
                  <span className="text-sm text-indigo-900">Can Open (Assign to PCT 1)</span>
                </button>
                <button
                  onClick={() => setCanClose(!canClose)}
                  className="w-full flex items-center gap-2 px-3 py-2 bg-white/50 hover:bg-white rounded-md transition-colors text-left"
                >
                  <div className={canClose ? 'text-indigo-600' : 'text-slate-400'}>
                    {canClose ? <CheckSquare size={18} /> : <Square size={18} />}
                  </div>
                  <span className="text-sm text-indigo-900">Can Close (Assign to PCT 6)</span>
                </button>
              </div>
            </section>
          )}

          {/* Float Staff Configuration */}
          <section className="p-4 bg-sky-50 rounded-lg border border-sky-100">
            <div className="flex items-center justify-between mb-3">
              <div className="flex items-center gap-2">
                <Anchor size={18} className="text-sky-600" />
                <h3 className="font-semibold text-sky-900">Float Staff</h3>
              </div>
              <button
                onClick={() => setIsFloat(!isFloat)}
                className={`w-12 h-6 rounded-full p-1 transition-colors ${isFloat ? 'bg-sky-600' : 'bg-slate-300'}`}
              >
                <div className={`w-4 h-4 bg-white rounded-full transition-transform ${isFloat ? 'translate-x-6' : ''}`} />
              </button>
            </div>

            {isFloat && (
              <div className="mt-3 animate-in fade-in slide-in-from-top-2">
                <p className="text-xs text-sky-700 mb-2">Select the days this float staff member covers. The schedule will prioritize them for these days.</p>
                <div className="flex gap-1.5 flex-wrap">
                  {daysOfWeek.map(day => {
                    const isSelected = floatDays.includes(day.id);
                    return (
                      <button
                        key={day.id}
                        onClick={() => toggleFloatDay(day.id)}
                        className={`
                           w-8 h-8 rounded text-xs font-bold transition-all
                           ${isSelected
                            ? 'bg-sky-500 text-white shadow-sm scale-105'
                            : 'bg-white text-slate-500 border border-sky-200 hover:bg-sky-100'}
                         `}
                      >
                        {day.label.charAt(0)}
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </section>

          {/* Recurring Constraints (Unavailable) */}
          <section>
            <h3 className="text-sm font-bold text-slate-700 mb-3 flex items-center gap-2">
              Recurring Unavailable Days
            </h3>
            <div className="flex gap-2">
              {daysOfWeek.map(day => {
                const isBlocked = blockedDays.includes(day.id);
                const isFloatDay = isFloat && floatDays.includes(day.id);
                if (isFloatDay) return null; // Don't allow blocking days they are marked to float on

                return (
                  <button
                    key={day.id}
                    onClick={() => toggleDay(day.id)}
                    className={`
                      w-10 h-10 rounded-lg text-sm font-semibold transition-all
                      ${isBlocked
                        ? 'bg-red-100 text-red-700 border-2 border-red-300'
                        : 'bg-slate-50 text-slate-600 border border-slate-200 hover:bg-slate-100'}
                    `}
                  >
                    {day.label.charAt(0)}
                  </button>
                );
              })}
            </div>
          </section>

          {/* Preferences */}
          <section className="space-y-3">
            <h3 className="text-sm font-bold text-slate-700">Preferences</h3>

            <button
              onClick={() => setMaximizeSaturdays(!maximizeSaturdays)}
              className="w-full flex items-start gap-3 p-3 bg-slate-50 rounded-lg border border-slate-200 hover:border-indigo-300 transition-colors text-left"
            >
              <div className={`mt-0.5 ${maximizeSaturdays ? 'text-indigo-600' : 'text-slate-400'}`}>
                {maximizeSaturdays ? <CheckSquare size={20} /> : <Square size={20} />}
              </div>
              <div>
                <h4 className="text-sm font-semibold text-slate-800">Prefer More Saturdays</h4>
                <p className="text-xs text-slate-500 mt-0.5">
                  Willing to work more Saturdays than others.
                </p>
              </div>
            </button>

            <button
              onClick={() => setWantExtraShifts(!wantExtraShifts)}
              className="w-full flex items-start gap-3 p-3 bg-slate-50 rounded-lg border border-slate-200 hover:border-indigo-300 transition-colors text-left"
            >
              <div className={`mt-0.5 ${wantExtraShifts ? 'text-indigo-600' : 'text-slate-400'}`}>
                {wantExtraShifts ? <CheckSquare size={20} /> : <Square size={20} />}
              </div>
              <div>
                <h4 className="text-sm font-semibold text-slate-800">Wants Extra Shifts</h4>
                <p className="text-xs text-slate-500 mt-0.5">
                  Allows schedule to assign more than 4 days if needed.
                </p>
              </div>
            </button>

            <button
              onClick={() => setPreferThreeDays(!preferThreeDays)}
              className="w-full flex items-start gap-3 p-3 bg-slate-50 rounded-lg border border-slate-200 hover:border-indigo-300 transition-colors text-left"
            >
              <div className={`mt-0.5 ${preferThreeDays ? 'text-indigo-600' : 'text-slate-400'}`}>
                {preferThreeDays ? <CheckSquare size={20} /> : <Square size={20} />}
              </div>
              <div>
                <h4 className="text-sm font-semibold text-slate-800">Prefer Max 3 Days/Week</h4>
                <p className="text-xs text-slate-500 mt-0.5">
                  Strong preference to stay at 3 days per week.
                </p>
              </div>
            </button>

            <button
              onClick={() => setPreferFourDaysInARow(!preferFourDaysInARow)}
              className="w-full flex items-start gap-3 p-3 bg-slate-50 rounded-lg border border-slate-200 hover:border-indigo-300 transition-colors text-left"
            >
              <div className={`mt-0.5 ${preferFourDaysInARow ? 'text-indigo-600' : 'text-slate-400'}`}>
                {preferFourDaysInARow ? <CheckSquare size={20} /> : <Square size={20} />}
              </div>
              <div>
                <h4 className="text-sm font-semibold text-slate-800">Prefer 4 Days in a Row</h4>
                <p className="text-xs text-slate-500 mt-0.5">
                  Group shifts sequentially without breaks.
                </p>
              </div>
            </button>

            <button
              onClick={() => setMaxTwoConsecutive(!maxTwoConsecutive)}
              className="w-full flex items-start gap-3 p-3 bg-slate-50 rounded-lg border border-slate-200 hover:border-indigo-300 transition-colors text-left"
            >
              <div className={`mt-0.5 ${maxTwoConsecutive ? 'text-indigo-600' : 'text-slate-400'}`}>
                {maxTwoConsecutive ? <CheckSquare size={20} /> : <Square size={20} />}
              </div>
              <div>
                <h4 className="text-sm font-semibold text-slate-800">Max 2 Days in a Row</h4>
                <p className="text-xs text-slate-500 mt-0.5">
                  Prefer not to work more than 2 consecutive shifts.
                </p>
              </div>
            </button>
          </section>

          {/* Requested Dates Off */}
          <section>
            <h3 className="text-sm font-bold text-slate-700 mb-3 flex items-center gap-2">
              <CalendarIcon size={16} />
              Requested Days Off (PTO)
            </h3>

            {/* Mode Toggle */}
            <div className="flex bg-slate-100 p-1 rounded-lg mb-3">
              <button
                onClick={() => setDateMode('single')}
                className={`flex-1 py-1.5 text-xs font-semibold rounded-md transition-all ${dateMode === 'single' ? 'bg-white shadow text-indigo-600' : 'text-slate-500'}`}
              >
                Single Date
              </button>
              <button
                onClick={() => setDateMode('range')}
                className={`flex-1 py-1.5 text-xs font-semibold rounded-md transition-all ${dateMode === 'range' ? 'bg-white shadow text-indigo-600' : 'text-slate-500'}`}
              >
                Date Range
              </button>
            </div>

            <div className="flex gap-2 mb-3 items-end">
              {dateMode === 'single' ? (
                <div className="flex-1">
                  <label className="text-[10px] uppercase font-bold text-slate-400 mb-1 block">Date</label>
                  <input
                    type="date"
                    value={singleDate}
                    onChange={(e) => setSingleDate(e.target.value)}
                    className="w-full border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                  />
                </div>
              ) : (
                <>
                  <div className="flex-1">
                    <label className="text-[10px] uppercase font-bold text-slate-400 mb-1 block">Start</label>
                    <input
                      type="date"
                      value={rangeStart}
                      onChange={(e) => setRangeStart(e.target.value)}
                      className="w-full border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                    />
                  </div>
                  <div className="pb-3 text-slate-400">
                    <ArrowRight size={16} />
                  </div>
                  <div className="flex-1">
                    <label className="text-[10px] uppercase font-bold text-slate-400 mb-1 block">End</label>
                    <input
                      type="date"
                      value={rangeEnd}
                      onChange={(e) => setRangeEnd(e.target.value)}
                      className="w-full border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                    />
                  </div>
                </>
              )}

              <button
                onClick={addDates}
                disabled={dateMode === 'single' ? !singleDate : (!rangeStart || !rangeEnd)}
                className="bg-slate-800 text-white h-[38px] px-4 rounded-lg hover:bg-slate-700 disabled:opacity-50 transition-colors flex items-center justify-center"
              >
                <Plus size={18} />
              </button>
            </div>

            {unavailableDates.length > 0 ? (
              <div className="grid grid-cols-2 gap-2 max-h-40 overflow-y-auto pr-1">
                {unavailableDates.map(date => (
                  <div key={date} className="flex items-center justify-between p-2 bg-slate-50 rounded border border-slate-200 text-sm">
                    <span className="text-slate-600">{format(parseISO(date), 'MMM d, yyyy')}</span>
                    <button onClick={() => removeDate(date)} className="text-red-400 hover:text-red-600">
                      <Trash2 size={14} />
                    </button>
                  </div>
                ))}
              </div>
            ) : (
              <p className="text-xs text-slate-400 italic">No specific dates added.</p>
            )}
          </section>

          {/* Requested Days On */}
          <section>
            <h3 className="text-sm font-bold text-slate-700 mb-3 flex items-center gap-2">
              <CalendarIcon size={16} />
              Requested Days to Work
            </h3>

            <div className="flex gap-2 mb-3 items-end">
              <div className="flex-1">
                <label className="text-[10px] uppercase font-bold text-slate-400 mb-1 block">Date</label>
                <input
                  type="date"
                  value={reqDate}
                  onChange={(e) => setReqDate(e.target.value)}
                  className="w-full border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                />
              </div>
              <div className="flex-1">
                <label className="text-[10px] uppercase font-bold text-slate-400 mb-1 block">Preference</label>
                <select
                  value={reqPref}
                  onChange={(e) => setReqPref(e.target.value as 'open' | 'close' | 'any')}
                  className="w-full border border-slate-300 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-indigo-500"
                >
                  <option value="any">Any Shift</option>
                  <option value="open">Open (Pos 1)</option>
                  <option value="close">Close (Pos 6)</option>
                </select>
              </div>
              <button
                onClick={addRequestedDayOn}
                disabled={!reqDate}
                className="bg-slate-800 text-white h-[38px] px-4 rounded-lg hover:bg-slate-700 disabled:opacity-50 transition-colors flex items-center justify-center"
              >
                <Plus size={18} />
              </button>
            </div>

            {requestedDaysOn.length > 0 ? (
              <div className="grid grid-cols-1 gap-2 max-h-40 overflow-y-auto pr-1">
                {requestedDaysOn.map(req => (
                  <div key={req.date} className="flex items-center justify-between p-2 bg-slate-50 rounded border border-slate-200 text-sm">
                    <div className="flex items-center gap-2">
                      <span className="text-slate-600 font-medium">{format(parseISO(req.date), 'MMM d, yyyy')}</span>
                      <span className={`text-[10px] px-2 py-0.5 rounded-full font-bold uppercase tracking-wider ${req.preference === 'open' ? 'bg-emerald-100 text-emerald-700' :
                        req.preference === 'close' ? 'bg-amber-100 text-amber-700' :
                          'bg-slate-200 text-slate-600'
                        }`}>
                        {req.preference}
                      </span>
                    </div>
                    <button onClick={() => removeRequestedDayOn(req.date)} className="text-red-400 hover:text-red-600">
                      <Trash2 size={14} />
                    </button>
                  </div>
                ))}
              </div>
            ) : (
              <p className="text-xs text-slate-400 italic">No specific dates requested to work.</p>
            )}
          </section>
        </div>

        {/* Footer */}
        <div className="p-4 border-t border-slate-200 bg-slate-50 flex justify-between gap-3 rounded-b-xl">
          <button onClick={handleDelete} className="px-4 py-2 text-sm font-medium text-red-600 hover:bg-red-50 rounded-lg transition-colors flex items-center gap-2">
            <Trash2 size={16} />
            Delete Staff
          </button>
          <div className="flex gap-2">
            <button onClick={onClose} className="px-4 py-2 text-sm font-medium text-slate-600 hover:bg-slate-200 rounded-lg transition-colors">
              Cancel
            </button>
            <button onClick={handleSave} className="px-6 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-500 rounded-lg shadow-sm transition-colors">
              Save Changes
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};
