import { useEffect, useState } from 'react';
import { supabase } from '../lib/supabase';
import { AuditLog } from '../types/database.types';
import { Navbar } from '../components/layout/Navbar';
import { History, Clock, AlertCircle, ChevronRight, CheckCircle2, Search, TrendingUp } from 'lucide-react';

export function AuditPage() {
  const [auditLogs, setAuditLogs] = useState<AuditLog[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedLog, setSelectedLog] = useState<AuditLog | null>(null);

  useEffect(() => {
    loadAuditLogs();
  }, []);

  const loadAuditLogs = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase
        .from('audit_log')
        .select('*, poi:pois(name, name_ar), actor:user_profiles(full_name, role)')
        .order('created_at', { ascending: false })
        .limit(100);

      if (error) throw error;
      setAuditLogs(data as any);
    } catch (error) {
      console.error('Error loading audit logs:', error);
    } finally {
      setLoading(false);
    }
  };

  const formatDate = (dateString: string) => {
    return new Date(dateString).toLocaleString('en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    });
  };

  const getActionColor = (action: string) => {
    switch (action) {
      case 'created':
        return 'bg-emerald-50 text-emerald-600';
      case 'updated':
        return 'bg-amber-50 text-amber-600';
      case 'deleted':
        return 'bg-red-50 text-red-600';
      case 'verified':
        return 'bg-blue-50 text-blue-600';
      default:
        return 'bg-slate-50 text-slate-600';
    }
  };

  const renderStateValue = (value: any): string => {
    if (value === null || value === undefined) return 'N/A';
    if (typeof value === 'object') return JSON.stringify(value, null, 2);
    return String(value);
  };

  const getChangedFields = (beforeState: any, afterState: any): string[] => {
    if (!beforeState || !afterState) return [];
    const changed: string[] = [];
    Object.keys(afterState).forEach(key => {
      if (JSON.stringify(beforeState[key]) !== JSON.stringify(afterState[key])) {
        changed.push(key);
      }
    });
    return changed;
  };

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center">
        <div className="text-center">
          <div className="inline-block animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
          <p className="mt-4 text-gray-600">Loading audit logs...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-slate-50">
      <Navbar />

      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div className="mb-8 flex justify-between items-start">
          <div>
            <div className="flex items-center gap-3 mb-2">
              <div className="bg-blue-600 p-2 rounded-lg text-white">
                <History size={24} />
              </div>
              <div>
                <h1 className="text-3xl font-bold text-slate-900 leading-tight">
                  Audit Authority
                </h1>
                <p className="text-sm text-slate-500 font-medium">
                  Riyadh 2026 Directory Oversight
                </p>
              </div>
            </div>
          </div>
          <div className="flex gap-4 items-center">
            <div className="text-right">
              <span className="text-xs font-semibold text-slate-400 block">System Confidence</span>
              <span className="text-lg font-bold text-emerald-600 flex items-center gap-1">
                <TrendingUp size={16} />
                98.4%
              </span>
            </div>
            <button className="bg-slate-100 p-2 rounded-full hover:bg-slate-200 transition-colors">
              <Search size={18} />
            </button>
          </div>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
          <div className="lg:col-span-4 space-y-4">
            <h2 className="text-sm font-bold text-slate-400 uppercase tracking-widest mb-4">
              Recent Transactions
            </h2>
            {auditLogs.length === 0 ? (
              <div className="bg-white rounded-xl shadow-sm border border-slate-200 p-8 text-center">
                <AlertCircle className="w-12 h-12 text-slate-400 mx-auto mb-3" />
                <p className="text-slate-600">No audit logs found</p>
              </div>
            ) : (
              auditLogs.map((log) => (
                <div
                  key={log.id}
                  onClick={() => setSelectedLog(log)}
                  className={`p-4 rounded-xl border transition-all cursor-pointer ${
                    selectedLog?.id === log.id
                      ? 'bg-white border-blue-500 shadow-md ring-1 ring-blue-500'
                      : 'bg-white border-slate-200 hover:border-slate-300'
                  }`}
                >
                  <div className="flex justify-between items-start mb-2">
                    <span className={`px-2 py-0.5 rounded text-[10px] font-bold uppercase ${getActionColor(log.action)}`}>
                      {log.action}
                    </span>
                    <span className="text-[10px] text-slate-400 font-mono">
                      #{log.id.slice(0, 8)}
                    </span>
                  </div>
                  {log.poi && (
                    <h3 className="font-bold text-sm mb-1 truncate">
                      {log.poi.name}
                    </h3>
                  )}
                  {log.poi?.name_ar && (
                    <p className="text-xs text-slate-500 mb-2 truncate">{log.poi.name_ar}</p>
                  )}
                  <div className="flex items-center gap-2 text-xs text-slate-500">
                    <Clock size={12} />
                    <span>{new Date(log.created_at).toLocaleDateString()}</span>
                    <span className="text-slate-300">•</span>
                    <span className="truncate">{log.actor?.full_name || 'System'}</span>
                  </div>
                </div>
              ))
            )}
          </div>

          <div className="lg:col-span-8">
            {selectedLog ? (
              <div className="bg-white rounded-2xl border border-slate-200 shadow-sm overflow-hidden sticky top-24">
                <div className="p-6 border-b border-slate-100 flex justify-between items-center bg-slate-50/50">
                  <div>
                    <p className="text-xs font-bold text-blue-600 mb-1 uppercase tracking-wider">
                      Transaction Inspector
                    </p>
                    <h2 className="text-xl font-bold">Revision Analysis</h2>
                  </div>
                  <button className="flex items-center gap-2 bg-emerald-600 text-white px-4 py-2 rounded-lg text-sm font-bold shadow-lg shadow-emerald-100 hover:bg-emerald-700 transition-all">
                    <CheckCircle2 size={16} />
                    Approve Change
                  </button>
                </div>

                <div className="p-6 space-y-8">
                  <div className="flex items-start gap-4 p-4 bg-slate-50 rounded-xl border border-slate-100">
                    <div className="w-10 h-10 bg-blue-100 rounded-full flex items-center justify-center text-blue-600 font-bold">
                      {(selectedLog.actor?.full_name || 'S').charAt(0).toUpperCase()}
                    </div>
                    <div className="flex-1">
                      <p className="text-xs text-slate-500 font-medium">Modified By</p>
                      <p className="font-bold">{selectedLog.actor?.full_name || 'System'}</p>
                      <p className="text-xs text-slate-400 mt-1">{formatDate(selectedLog.created_at)}</p>
                      {(selectedLog as any).reason && (
                        <div className="mt-2 flex items-center gap-2 text-amber-600 bg-amber-50 px-2 py-1 rounded text-[10px] font-bold">
                          <AlertCircle size={12} /> {(selectedLog as any).reason}
                        </div>
                      )}
                    </div>
                  </div>

                  {selectedLog.action === 'created' ? (
                    <div className="p-4 bg-emerald-50/30 rounded-xl border-2 border-emerald-100">
                      <h4 className="text-xs font-bold text-emerald-600 uppercase tracking-widest mb-4 text-center">
                        New POI Created
                      </h4>
                      {selectedLog.after_state && Object.entries(selectedLog.after_state).map(([key, val]) => {
                        if (['id', 'created_at', 'updated_at', 'location'].includes(key)) return null;
                        return (
                          <div key={key} className="mb-3 last:mb-0">
                            <label className="block text-[10px] font-bold text-emerald-600 uppercase">
                              {key.replace(/_/g, ' ')}
                            </label>
                            <p className="text-sm font-medium text-slate-800 break-words">
                              {renderStateValue(val)}
                            </p>
                          </div>
                        );
                      })}
                    </div>
                  ) : (
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4 relative">
                      <div className="hidden md:flex absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-10 w-8 h-8 bg-white border border-slate-200 rounded-full items-center justify-center shadow-sm">
                        <ChevronRight size={16} className="text-slate-400" />
                      </div>

                      <div className="space-y-4">
                        <h4 className="text-xs font-bold text-slate-400 uppercase tracking-widest text-center">
                          Previous State
                        </h4>
                        <div className="p-4 bg-slate-50 rounded-xl border-2 border-dashed border-slate-200 opacity-60">
                          {selectedLog.before_state && Object.entries(selectedLog.before_state).map(([key, val]) => {
                            if (['id', 'created_at', 'updated_at', 'location'].includes(key)) return null;
                            const changed = getChangedFields(selectedLog.before_state, selectedLog.after_state).includes(key);
                            return (
                              <div key={key} className="mb-3 last:mb-0">
                                <label className={`block text-[10px] font-bold uppercase ${changed ? 'text-red-500' : 'text-slate-400'}`}>
                                  {key.replace(/_/g, ' ')}
                                </label>
                                <p className={`text-sm font-medium break-words ${changed ? 'text-red-600' : 'text-slate-600'}`}>
                                  {renderStateValue(val)}
                                </p>
                              </div>
                            );
                          })}
                        </div>
                      </div>

                      <div className="space-y-4">
                        <h4 className="text-xs font-bold text-blue-400 uppercase tracking-widest text-center">
                          Current State
                        </h4>
                        <div className="p-4 bg-blue-50/30 rounded-xl border-2 border-blue-100">
                          {selectedLog.after_state && Object.entries(selectedLog.after_state).map(([key, val]) => {
                            if (['id', 'created_at', 'updated_at', 'location'].includes(key)) return null;
                            const changed = getChangedFields(selectedLog.before_state, selectedLog.after_state).includes(key);
                            return (
                              <div key={key} className="mb-3 last:mb-0">
                                <label className={`block text-[10px] font-bold uppercase ${changed ? 'text-blue-600' : 'text-blue-400'}`}>
                                  {key.replace(/_/g, ' ')}
                                </label>
                                <p className={`text-sm font-bold break-words ${changed ? 'text-blue-700' : 'text-slate-800'}`}>
                                  {renderStateValue(val)}
                                </p>
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    </div>
                  )}

                  {selectedLog.poi && (
                    <div className="pt-4 border-t border-slate-100 text-center">
                      <p className="text-[10px] text-slate-400 uppercase font-bold tracking-tight">
                        POI UID: {selectedLog.poi_id?.slice(0, 18)}...
                      </p>
                    </div>
                  )}
                </div>
              </div>
            ) : (
              <div className="h-full flex flex-col items-center justify-center text-slate-400 border-2 border-dashed border-slate-200 rounded-2xl min-h-[400px]">
                <History size={48} className="mb-4 opacity-20" />
                <p className="font-medium">Select a transaction from the sidebar to inspect revisions</p>
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
