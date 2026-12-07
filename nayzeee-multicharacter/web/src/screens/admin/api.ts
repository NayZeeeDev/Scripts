// Admin protocol (contract §17): every request is post('admin', { action, data }) → { ok, msg?, data? }.
import { useCallback, useEffect, useRef, useState } from 'react';
import { post } from '../../lib/nui';
import { useStore } from '../../lib/store';
import { cue } from '../../lib/audio';
import { t } from '../../i18n';

export interface Reply<T = unknown> { ok: boolean; msg?: string; data?: T; errors?: Record<string, string> }

/** One admin call; a failure toasts its message (unless quiet) */
export async function adminCall<T = unknown>(action: string, data: Record<string, unknown> = {}, quiet = false): Promise<Reply<T>> {
  const r = await post<Reply<T>>('admin', { action, data });
  const reply: Reply<T> = r && typeof r === 'object' ? r : { ok: false, msg: t('adm_failed') };
  if (!reply.ok && !quiet) { cue('error'); useStore.getState().toast('error', reply.msg || t('adm_failed')); }
  return reply;
}

/** Write action: toasts success msg (or a fallback) */
export async function adminDo<T = unknown>(action: string, data: Record<string, unknown> = {}, okText?: string): Promise<Reply<T>> {
  const r = await adminCall<T>(action, data);
  if (r.ok) { cue('confirm'); if (r.msg || okText) useStore.getState().toast('success', r.msg || okText!); }
  return r;
}

/** Load-on-mount query with reload() */
export function useAdmin<T>(action: string, data?: Record<string, unknown>, enabled = true) {
  const [res, setRes] = useState<T | null>(null);
  const [loading, setLoading] = useState(false);
  const key = JSON.stringify(data || {});
  const seq = useRef(0);
  const load = useCallback(async () => {
    if (!enabled) return;
    const n = ++seq.current;
    setLoading(true);
    const r = await adminCall<T>(action, data || {});
    if (n !== seq.current) return;
    setLoading(false);
    if (r.ok) setRes((r.data ?? null) as T | null);
  }, [action, key, enabled]);
  useEffect(() => { load(); }, [load]);
  return { data: res, loading, reload: load, set: setRes };
}

/** Leading + trailing throttle: at most one call every `ms`, the last value always goes out */
export function throttle<A extends unknown[]>(fn: (...a: A) => void, ms: number) {
  let last = 0; let timer: number | undefined; let pending: A | null = null;
  const run = () => { last = performance.now(); timer = undefined; if (pending) { const a = pending; pending = null; fn(...a); } };
  const call = (...a: A) => {
    pending = a;
    const wait = ms - (performance.now() - last);
    if (wait <= 0 && timer === undefined) run();
    else if (timer === undefined) timer = window.setTimeout(run, Math.max(0, wait));
  };
  call.flush = () => { if (timer !== undefined) { window.clearTimeout(timer); run(); } };
  call.cancel = () => { window.clearTimeout(timer); timer = undefined; pending = null; };
  return call;
}

export function useDebounced<T>(v: T, ms: number): T {
  const [d, setD] = useState(v);
  useEffect(() => { const i = window.setTimeout(() => setD(v), ms); return () => window.clearTimeout(i); }, [v, ms]);
  return d;
}

// ── shapes ──────────────────────────────────────────────────────────────────
export interface SeasonNow { month: number; day?: number; active?: string | null; available?: string[] | Record<string, boolean> }
export interface Overview { online: number; inLobby: number; playing: number; stages?: Record<string, number>; characters: number; links: number; codes: number; beds: number; season?: SeasonNow; override?: string | null }
export interface PlayerRow { id: number; name: string; license?: string; stage: string; char?: { id: string; name: string } | null; ping?: number }
export interface CharRow { id: string; name: string; owner?: string; slot?: number; job?: string | { label?: string }; disabled?: boolean; online?: boolean; onlineId?: number; lastPlayed?: number; playtime?: number; avatar?: string | null }
export interface LinkRow { id: number; type: 'squad' | 'couple'; other?: { id: string; name: string; avatar?: string | null; online?: boolean } }
export interface CharDetail extends CharRow {
  firstname?: string; lastname?: string; dob?: string; gender?: string; nationality?: string; height?: number; backstory?: string; phone?: string;
  job?: { name?: string; label?: string; grade?: number; gradeLabel?: string } | string;
  cash?: number; bank?: number; favorite?: boolean; createdAt?: number; renamedAt?: number | null; renameAvailableAt?: number | null;
  prefs?: Record<string, unknown>; links?: LinkRow[] | { links?: LinkRow[] };
}
export interface SlotInfo { owner?: string; online?: boolean | number; name?: string; base: number; source?: string; extra: number; total: number; max?: number; sources?: Record<string, number | null | undefined> }
export interface CodeRow { code: string; slots: number; uses: number; used?: number; createdAt?: number; createdBy?: string }
export interface Vec { x: number; y: number; z: number }
export interface BedRow { model: string; label?: string; offset?: Vec | null; heading?: number | null; source: 'config' | 'custom'; author?: string; updatedAt?: number; inConfig?: boolean }
export interface SeasonData { now: SeasonNow; override?: string | null; themes: { id: string; label: string; month: number }[] }
export interface DoctorRow { level: 'ok' | 'warn' | 'error'; text: string }
export interface ArchiveRow { id: number; charId: string; originalId: string; owner: string; name: string; slot?: number; job?: string; deletedBy?: string; deletedAt: number; purgeAt: number }
export interface ArchiveData { enabled: boolean; days: number; rows: ArchiveRow[] }
export interface LogRow { id: number; admin: string; action: string; target?: string; details?: unknown; at: number }

export const jobLabel = (j: CharRow['job'] | CharDetail['job']) => (typeof j === 'string' ? j : j?.label) || t('unemployed');
export const availList = (a?: SeasonNow['available']) => (Array.isArray(a) ? a : a ? Object.keys(a).filter((k) => a[k]) : []);
