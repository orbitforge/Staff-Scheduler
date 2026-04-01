import React, { useState, useRef } from 'react';
import { Staff, ScheduleBlock } from '../types';
import { X, Download, Upload, FileText, AlertCircle, CheckCircle, Calendar, Trash2, ArrowRight } from 'lucide-react';
import { exportScheduleToCSV, downloadStaffTemplate } from '../services/dataUtils';
import { staffService } from '../services/staffService';
import { format, parse, isValid } from 'date-fns';

interface BulkOperationsModalProps {
  isOpen: boolean;
  onClose: () => void;
  schedule: ScheduleBlock | null;
  staff: Staff[];
  onUpdateStaff: (newStaff: Staff[]) => void;
  onImportFullSchedule?: (jsonString: string) => void;
  onExportFullSchedule?: () => void;
}

export const BulkOperationsModal: React.FC<BulkOperationsModalProps> = ({
  isOpen,
  onClose,
  schedule,
  staff,
  onUpdateStaff,
  onImportFullSchedule,
  onExportFullSchedule
}) => {
  const [importStatus, setImportStatus] = useState<string[]>([]);

  const fileInputRef = useRef<HTMLInputElement>(null);
  const scheduleInputRef = useRef<HTMLInputElement>(null);

  if (!isOpen) return null;

  // --- JSON Logic ---
  const handleJSONUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    const reader = new FileReader();
    reader.onload = async (event) => {
      const text = event.target?.result as string;
      try {
        await staffService.importStaffJson(text);
        const updatedStaff = await staffService.getAllStaff();
        setImportStatus([`Success: Imported ${updatedStaff.length} staff members.`]);
        onUpdateStaff(updatedStaff);
      } catch (error: any) {
        setImportStatus([`Error: ${error.message}`]);
      }
    };
    reader.readAsText(file);
    if (fileInputRef.current) fileInputRef.current.value = '';
  };

  const handleScheduleUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    const reader = new FileReader();
    reader.onload = async (event) => {
      const text = event.target?.result as string;
      if (onImportFullSchedule) {
        onImportFullSchedule(text);
        setImportStatus([`Success: Imported full schedule configuration.`]);
      }
    };
    reader.readAsText(file);
    if (scheduleInputRef.current) scheduleInputRef.current.value = '';
  };

  const handleExportJSON = async () => {
    const jsonString = await staffService.exportStaffJson();
    const blob = new Blob([jsonString], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `staff_roster_export_${format(new Date(), 'yyyy-MM-dd')}.json`;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-sm">
      <div className="bg-white rounded-xl shadow-2xl max-w-2xl w-full max-h-[90vh] flex flex-col">
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-slate-200">
          <h2 className="text-xl font-bold text-slate-800 flex items-center gap-2">
            Import / Export
          </h2>
          <button onClick={onClose} className="p-2 hover:bg-slate-100 rounded-lg text-slate-500">
            <X size={20} />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-6 space-y-6">

          {/* Export Section */}
          <section>
            <h3 className="text-sm font-bold text-slate-700 mb-3 flex items-center gap-2">
              <Download size={18} />
              Export Schedule
            </h3>
            <div className="bg-slate-50 p-4 rounded-lg border border-slate-200 flex items-center justify-between">
              <div>
                <p className="text-sm text-slate-600">Download the current schedule as a CSV file.</p>
              </div>
              <button
                onClick={() => schedule ? exportScheduleToCSV(schedule, staff) : alert('No schedule generated yet.')}
                disabled={!schedule}
                className="px-4 py-2 bg-indigo-600 hover:bg-indigo-500 text-white rounded-lg text-sm font-medium transition-colors flex items-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
              >
                <FileText size={16} />
                Download CSV
              </button>
            </div>
          </section>

          <hr className="border-slate-100" />

          {/* Import Section */}
          <section>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-sm font-bold text-slate-700 flex items-center gap-2">
                <Calendar size={18} />
                Staff Roster & Time-Off (JSON)
              </h3>
            </div>

            {/* Content Area */}
            <div className="bg-slate-50 p-4 rounded-lg border border-slate-200">
              <div className="flex flex-col gap-4">
                <p className="text-sm text-slate-600">Import or export the entire staff roster, including preferences and requested days off in JSON format.</p>
                <div className="flex gap-2">
                  <button onClick={() => downloadStaffTemplate()} className="flex-1 px-3 py-2 bg-white border border-slate-300 rounded-lg text-sm text-slate-700 hover:text-indigo-600">Download Template</button>
                  <button onClick={handleExportJSON} className="flex-1 px-3 py-2 bg-white border border-slate-300 rounded-lg text-sm text-slate-700 hover:text-indigo-600">Export Current Roster</button>
                </div>
                <div className="relative mt-2">
                  <input type="file" accept=".json" ref={fileInputRef} onChange={handleJSONUpload} className="hidden" id="json-upload" />
                  <label htmlFor="json-upload" className="w-full px-3 py-6 bg-white border-2 border-dashed border-slate-300 hover:border-indigo-400 text-slate-500 hover:text-indigo-600 rounded-lg text-sm font-medium transition-colors flex flex-col items-center justify-center gap-2 cursor-pointer">
                    <Upload size={24} />
                    Click to Upload Roster JSON
                  </label>
                </div>
              </div>
            </div>

            {/* Full Schedule Content Area */}
            <div className="bg-slate-50 p-4 rounded-lg border border-slate-200 mt-6">
              <div className="flex flex-col gap-4">
                <h3 className="text-sm font-bold text-slate-700 flex items-center gap-2">
                  <Calendar size={18} />
                  Full 6-Week Schedule (JSON)
                </h3>
                <p className="text-sm text-slate-600">Import or export the entire configured schedule block, including locked assignments and start dates.</p>
                <div className="flex gap-2">
                  <button
                    onClick={() => schedule && onExportFullSchedule ? onExportFullSchedule() : alert('No schedule generated yet.')}
                    disabled={!schedule}
                    className="flex-1 px-3 py-2 bg-indigo-50 border border-indigo-200 rounded-lg text-sm text-indigo-700 hover:bg-indigo-100 disabled:opacity-50"
                  >
                    Export Configured Schedule
                  </button>
                </div>
                <div className="relative mt-2">
                  <input type="file" accept=".json" ref={scheduleInputRef} onChange={handleScheduleUpload} className="hidden" id="schedule-upload" />
                  <label htmlFor="schedule-upload" className="w-full px-3 py-6 bg-white border-2 border-dashed border-indigo-300 hover:border-indigo-500 text-indigo-500 hover:text-indigo-600 rounded-lg text-sm font-medium transition-colors flex flex-col items-center justify-center gap-2 cursor-pointer">
                    <Upload size={24} />
                    Click to Upload Configured Schedule
                  </label>
                </div>
              </div>
            </div>

            {/* Status Feedback */}
            {importStatus.length > 0 && (
              <div className="mt-4 p-4 bg-slate-100 rounded-lg border border-slate-200 max-h-40 overflow-y-auto">
                <h5 className="text-xs font-bold text-slate-600 uppercase mb-2">System Messages</h5>
                <ul className="space-y-1">
                  {importStatus.map((msg, idx) => (
                    <li key={idx} className={`text-xs flex items-start gap-2 ${msg.startsWith('Success') ? 'text-emerald-600 font-medium' : 'text-red-600'}`}>
                      {msg.startsWith('Success') ? <CheckCircle size={12} className="mt-0.5" /> : <AlertCircle size={12} className="mt-0.5" />}
                      {msg}
                    </li>
                  ))}
                </ul>
              </div>
            )}
          </section>

        </div>
      </div>
    </div>
  );
};
