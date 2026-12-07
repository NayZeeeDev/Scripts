// Shared admin building blocks — same faux-glass / chamfer / micro-label language as the lobby.
import type { CSSProperties, ReactNode } from 'react';
import { Minus, Plus } from 'lucide-react';
import { cue } from '../../lib/audio';
import { cx } from '../../components/ui';
import { relTime } from '../../lib/format';

export type Tone = 'ok' | 'warn' | 'bad' | 'accent' | 'muted' | 'love' | 'info';

const TONE: Record<Tone, string> = {
  ok: 'bg-ok/15 text-ok ring-ok/30',
  warn: 'bg-warn/15 text-warn ring-warn/30',
  bad: 'bg-bad/15 text-bad ring-bad/30',
  accent: 'bg-accent/15 text-accent-hi ring-accent/35',
  muted: 'bg-white/[.06] text-fg-2 ring-white/10',
  love: 'bg-love/15 text-love ring-love/30',
  info: 'bg-[#7fb2ff]/15 text-[#a9c9ff] ring-[#7fb2ff]/30',
};

export function Chip({ tone = 'muted', children, dot, className }: { tone?: Tone; children: ReactNode; dot?: boolean; className?: string }) {
  return (
    <span className={cx('inline-flex items-center gap-[5px] h-[19px] px-[7px] micro text-[8px] tracking-[.14em] ring-1 ring-inset whitespace-nowrap', TONE[tone], className)}>
      {dot && <span className="w-[5px] h-[5px] rounded-full bg-current" />}
      {children}
    </span>
  );
}

export function Stat({ label, value, sub, icon, tone, className, style }: {
  label: string; value: ReactNode; sub?: ReactNode; icon?: ReactNode; tone?: 'accent' | 'ok' | 'warn' | 'love'; className?: string; style?: CSSProperties;
}) {
  const bar = tone === 'ok' ? 'bg-ok' : tone === 'warn' ? 'bg-warn' : tone === 'love' ? 'bg-love' : 'bg-accent';
  return (
    <div className={cx('relative glass-dark cut cut-sm px-4 pt-3 pb-[14px] overflow-hidden a-up', className)} style={style}>
      <span className={cx('absolute left-0 top-0 h-[2px] w-[38%]', bar)} />
      <div className="flex items-center justify-between">
        <span className="micro text-[8px] text-fg-3">{label}</span>
        {icon && <span className="text-fg-4">{icon}</span>}
      </div>
      <div className="display text-[44px] text-fg leading-none mt-[10px]">{value}</div>
      {sub && <div className="micro text-[8px] text-fg-3 mt-[7px] normal-case tracking-[.06em]">{sub}</div>}
    </div>
  );
}

export function Card({ title, right, code, children, className, pad = true }: {
  title?: ReactNode; right?: ReactNode; code?: string; children: ReactNode; className?: string; pad?: boolean;
}) {
  return (
    <div className={cx('glass-dark relative', pad && 'p-4', className)}>
      {title && (
        <div className={cx('flex items-center gap-2', pad ? 'mb-3' : 'px-4 pt-4 pb-3')}>
          <span className="w-[3px] h-[12px] bg-accent shadow-[0_0_10px_rgb(var(--accent)/.6)]" />
          <span className="label text-[12px] text-fg">{title}</span>
          {code && <span className="micro text-[8px] text-fg-4 ml-1">{code}</span>}
          <span className="flex-1" />
          {right}
        </div>
      )}
      {children}
    </div>
  );
}

export function Empty({ icon, title, sub }: { icon?: ReactNode; title: string; sub?: string }) {
  return (
    <div className="flex flex-col items-center justify-center text-center py-12 a-fade">
      {icon && <div className="w-[50px] h-[50px] rounded-full grid place-items-center bg-white/[.04] text-fg-3 mb-3">{icon}</div>}
      <div className="label text-[13px] text-fg-2">{title}</div>
      {sub && <div className="text-[12px] text-fg-3 mt-1 max-w-[340px]">{sub}</div>}
    </div>
  );
}

export function Spinner({ className }: { className?: string }) {
  return <span className={cx('inline-block w-[14px] h-[14px] rounded-full border-2 border-white/15 border-t-accent a-spin', className)} />;
}

/** Header cells: [label, width class] */
export function THead({ cols }: { cols: [ReactNode, string][] }) {
  return (
    <div className="flex items-center gap-3 px-4 h-[30px] border-b border-white/[.06] bg-black/20">
      {cols.map(([l, w], i) => <div key={i} className={cx('micro text-[8px] text-fg-3', w)}>{l}</div>)}
    </div>
  );
}

export function TRow({ children, onClick, active, className }: { children: ReactNode; onClick?: () => void; active?: boolean; className?: string }) {
  return (
    <div onClick={onClick} onMouseEnter={() => onClick && cue('hover')}
      className={cx('relative flex items-center gap-3 px-4 min-h-[46px] border-b border-white/[.04] transition-colors',
        onClick && 'cursor-pointer', active ? 'bg-accent/[.12]' : 'hover:bg-white/[.035]', className)}>
      {active && <span className="absolute left-0 top-0 bottom-0 w-[3px] bg-accent" />}
      {children}
    </div>
  );
}

export function FieldLabel({ children, hint }: { children: ReactNode; hint?: ReactNode }) {
  return (
    <div className="flex items-baseline justify-between mb-[6px]">
      <span className="label text-[10px] text-fg-2 tracking-[.2em]">{children}</span>
      {hint && <span className="micro text-[8px] text-fg-4">{hint}</span>}
    </div>
  );
}

/** Compact number field with − / + steppers */
export function NumField({ value, onChange, min, max, step = 1, className, width = 132 }: {
  value: number; onChange: (v: number) => void; min?: number; max?: number; step?: number; className?: string; width?: number;
}) {
  const clamp = (v: number) => Math.max(min ?? -Infinity, Math.min(max ?? Infinity, v));
  return (
    <div className={cx('flex items-center h-[40px] rounded-[4px] border border-white/[.08] bg-black/30', className)} style={{ width }}>
      <button onClick={() => { cue('tick'); onChange(clamp(value - step)); }} className="w-[34px] h-full grid place-items-center text-fg-3 hover:text-fg"><Minus size={14} /></button>
      <input className="flex-1 min-w-0 h-full bg-transparent text-center font-mono text-[14px] text-fg" value={value}
        onChange={(e) => { const n = Number(e.target.value); if (Number.isFinite(n)) onChange(clamp(n)); }} />
      <button onClick={() => { cue('tick'); onChange(clamp(value + step)); }} className="w-[34px] h-full grid place-items-center text-fg-3 hover:text-fg"><Plus size={14} /></button>
    </div>
  );
}

export function KV({ k, v, mono, className }: { k: string; v: ReactNode; mono?: boolean; className?: string }) {
  return (
    <div className={cx('min-w-0', className)}>
      <div className="micro text-[8px] text-fg-3">{k}</div>
      <div className={cx('mt-[4px] truncate', mono ? 'font-mono text-[12px] text-fg-2' : 'text-[14px] text-fg font-medium')}>{v ?? '—'}</div>
    </div>
  );
}

export const stageTone = (s?: string): Tone =>
  s === 'playing' ? 'ok' : s === 'select' || s === 'lobby' ? 'accent' : s === 'create' ? 'info' : s === 'spawning' ? 'warn' : s === 'start' ? 'love' : 'muted';

export const timeAgo = (ts?: number | null): string => (ts ? relTime(ts) : '—');
