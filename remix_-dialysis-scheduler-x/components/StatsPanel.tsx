import React, { useState } from 'react';
import { FairnessStats, CoverageIssue } from '../types';
import { AlertTriangle, UserX, Calendar, CheckCircle } from 'lucide-react';
import { format } from 'date-fns';

interface StatsPanelProps {
  stats: FairnessStats[];
  coverageIssues?: CoverageIssue[];
}

export const StatsPanel: React.FC<StatsPanelProps> = ({ stats, coverageIssues = [] }) => {
  const [activeTab, setActiveTab] = useState<'stats' | 'alerts'>('stats');
  const [viewRole, setViewRole] = useState<'ALL' | 'PCT' | 'RN'>('ALL');
  const [viewMetric, setViewMetric] = useState<'count' | 'hours'>('count');

  const filteredStats = viewRole === 'ALL' ? stats : stats.filter(s => s.role === viewRole);

  return (
    <div className="bg-white p-6 rounded-xl shadow-sm border border-slate-200 h-full overflow-y-auto flex flex-col">
      <div className="flex flex-col gap-4 mb-6">
        <div className="flex justify-between items-center">
          <h2 className="text-lg font-bold text-slate-800">Dashboard</h2>
          <div className="flex bg-slate-100 p-1 rounded-lg">
             <button
                onClick={() => setActiveTab('stats')}
                className={`px-3 py-1.5 text-xs font-semibold rounded-md transition-all ${activeTab === 'stats' ? 'bg-white text-slate-800 shadow-sm' : 'text-slate-500'}`}
             >
                Stats
             </button>
             <button
                onClick={() => setActiveTab('alerts')}
                className={`px-3 py-1.5 text-xs font-semibold rounded-md transition-all flex items-center gap-1 ${activeTab === 'alerts' ? 'bg-white text-red-600 shadow-sm' : 'text-slate-500'}`}
             >
                Alerts
                {coverageIssues.length > 0 && <span className="bg-red-500 text-white text-[9px] px-1.5 rounded-full">{coverageIssues.length}</span>}
             </button>
          </div>
        </div>
        
        {activeTab === 'stats' && (
          <div className="flex justify-between items-center animate-in fade-in">
             {/* Role Filter */}
             <div className="flex bg-slate-100 p-1 rounded-lg">
              {(['ALL', 'PCT', 'RN'] as const).map(role => (
                <button
                  key={role}
                  onClick={() => setViewRole(role)}
                  className={`px-3 py-1 text-xs font-semibold rounded-md transition-all ${viewRole === role ? 'bg-white text-slate-800 shadow-sm' : 'text-slate-500 hover:text-slate-700'}`}
                >
                  {role}
                </button>
              ))}
            </div>

            {/* Metric Toggle */}
            <div className="flex bg-slate-100 p-1 rounded-lg border border-slate-200">
               <button
                 onClick={() => setViewMetric('count')}
                 className={`px-3 py-1 text-xs font-semibold rounded-md transition-all ${viewMetric === 'count' ? 'bg-white text-indigo-600 shadow-sm' : 'text-slate-500 hover:text-slate-700'}`}
               >
                 # Shifts
               </button>
               <button
                 onClick={() => setViewMetric('hours')}
                 className={`px-3 py-1 text-xs font-semibold rounded-md transition-all ${viewMetric === 'hours' ? 'bg-white text-indigo-600 shadow-sm' : 'text-slate-500 hover:text-slate-700'}`}
               >
                 Hrs
               </button>
            </div>
          </div>
        )}
      </div>
      
      {activeTab === 'stats' ? (
        <div className="space-y-8 animate-in slide-in-from-right-2 fade-in">
          {/* Weekly Breakdown Table */}
          <div>
             <h3 className="text-sm font-semibold text-slate-500 uppercase tracking-wider mb-2">
               {viewMetric === 'count' ? 'Weekly Shift Counts' : 'Weekly Hours'}
             </h3>
             <div className="overflow-x-auto border rounded-lg border-slate-200">
              <table className="min-w-full text-xs text-left">
                <thead className="bg-slate-50 text-slate-500 font-semibold">
                  <tr>
                    <th className="px-3 py-2 sticky left-0 bg-slate-50 z-10 border-r border-slate-200">Staff</th>
                    <th className="px-2 py-2 text-center border-r border-slate-100">Sat</th>
                    {filteredStats[0]?.weeklyBreakdown.map(w => (
                      <th key={w.weekNumber} className="px-2 py-2 text-center min-w-[30px]">W{w.weekNumber}</th>
                    ))}
                    <th className="px-2 py-2 text-center font-bold border-l border-slate-100">
                      {viewMetric === 'count' ? 'Tot' : 'Hrs'}
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {filteredStats.map(s => {
                    // Visual indicator for PCT minimum sat requirement
                    const satDeficit = s.role === 'PCT' && s.saturdays < 2;

                    return (
                      <tr key={s.staffId} className="hover:bg-slate-50/50">
                        <td className="px-3 py-2 font-medium sticky left-0 bg-white border-r border-slate-200 text-slate-700 flex items-center gap-2">
                           <span className={`w-2 h-2 rounded-full ${s.role === 'PCT' ? 'bg-blue-400' : 'bg-red-400'}`}></span>
                           {s.name}
                        </td>
                        <td className={`px-2 py-2 text-center font-semibold border-r border-slate-100 ${
                          satDeficit ? 'text-red-600 bg-red-50' : 
                          s.saturdays > 2 ? 'text-amber-600' : 'text-slate-600'
                        }`}>
                          {s.saturdays}
                        </td>
                        {s.weeklyBreakdown.map(w => (
                          <td key={w.weekNumber} className="px-2 py-2 text-center text-slate-500">
                            {viewMetric === 'count' ? (
                              <>
                                {w.shiftCount}
                                {w.saturdayCount > 0 && <span className="ml-0.5 text-[9px] text-amber-500 align-top">●</span>}
                              </>
                            ) : (
                              <span className={w.hours > 40 ? 'text-amber-600 font-medium' : ''}>
                                {w.hours > 0 ? w.hours.toFixed(1).replace(/\.0$/, '') : '-'}
                              </span>
                            )}
                          </td>
                        ))}
                        <td className="px-2 py-2 text-center font-bold text-slate-800 border-l border-slate-100">
                          {viewMetric === 'count' ? s.totalShifts : s.totalHours.toFixed(1).replace(/\.0$/, '')}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
             </div>
             <div className="mt-1 text-[10px] text-slate-400 text-right">
               ● indicates Saturday shift in that week
             </div>
          </div>
        </div>
      ) : (
        <div className="space-y-4 animate-in slide-in-from-right-2 fade-in">
           {coverageIssues.length === 0 ? (
             <div className="flex flex-col items-center justify-center py-10 text-slate-400 text-center">
               <CheckCircle size={48} className="mb-4 text-emerald-400" />
               <h3 className="font-semibold text-slate-600">No Coverage Issues</h3>
               <p className="text-sm mt-1">All daily requirements are met based on current staff availability.</p>
             </div>
           ) : (
             <>
               <div className="p-3 bg-red-50 border border-red-100 rounded-lg text-sm text-red-800 flex gap-2">
                 <AlertTriangle size={20} className="shrink-0" />
                 <div>
                   <span className="font-bold">Critical Coverage Gaps Detected.</span>
                   <p className="mt-1 text-xs opacity-90">
                     The following days have insufficient available staff to meet the requirements. This is usually caused by too many PTO requests on the same day.
                   </p>
                 </div>
               </div>
               
               <div className="space-y-3">
                 {coverageIssues.map((issue, idx) => (
                   <div key={idx} className="border border-slate-200 rounded-lg p-3 bg-white shadow-sm hover:border-red-200 transition-colors">
                     <div className="flex justify-between items-start mb-2">
                        <div className="flex items-center gap-2">
                          <Calendar size={16} className="text-slate-400" />
                          <span className="font-bold text-slate-700">{format(issue.date, 'MMM d, yyyy')}</span>
                          <span className="text-xs font-normal text-slate-500">({format(issue.date, 'EEE')})</span>
                        </div>
                        <span className={`px-2 py-0.5 rounded text-[10px] font-bold ${issue.role === 'RN' ? 'bg-red-100 text-red-700' : 'bg-blue-100 text-blue-700'}`}>
                          {issue.role}
                        </span>
                     </div>
                     
                     <div className="flex gap-4 text-xs text-slate-600 mb-3 bg-slate-50 p-2 rounded">
                        <div className="text-center">
                          <span className="block text-[10px] uppercase text-slate-400">Required</span>
                          <span className="font-bold">{issue.required}</span>
                        </div>
                        <div className="text-center">
                          <span className="block text-[10px] uppercase text-slate-400">Available</span>
                          <span className="font-bold">{issue.available}</span>
                        </div>
                        <div className="text-center">
                          <span className="block text-[10px] uppercase text-slate-400">Shortage</span>
                          <span className="font-bold text-red-600">-{issue.missing}</span>
                        </div>
                     </div>

                     {issue.staffOnPTO.length > 0 && (
                       <div className="text-xs">
                         <div className="flex items-center gap-1 text-red-600 font-semibold mb-1">
                           <UserX size={12} />
                           Denied PTO Warning
                         </div>
                         <p className="text-slate-500 leading-relaxed">
                           <span className="font-medium text-slate-700">{issue.staffOnPTO.length}</span> staff requested off. 
                           Granting all requests causes this shortage. Consider denying requests for:
                         </p>
                         <div className="mt-1 flex flex-wrap gap-1">
                           {issue.staffOnPTO.map(name => (
                             <span key={name} className="px-1.5 py-0.5 bg-red-50 text-red-700 rounded border border-red-100">
                               {name}
                             </span>
                           ))}
                         </div>
                       </div>
                     )}
                     
                     {issue.staffOnPTO.length === 0 && issue.staffBlocked.length > 0 && (
                        <div className="mt-2 text-xs text-slate-400 italic">
                          Shortage caused by recurring blocked days (e.g. no Tuesdays).
                        </div>
                     )}
                   </div>
                 ))}
               </div>
             </>
           )}
        </div>
      )}
    </div>
  );
};
