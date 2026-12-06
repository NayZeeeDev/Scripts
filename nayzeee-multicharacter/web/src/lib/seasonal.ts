// Seasonal / holiday helpers (contract §11): month windows, availability, colour maths and the
// unit shapes shared by the card art (SVG) and the lobby overlay (canvas Path2D).
import type { SeasonInfo, ThemeDef, UiConfig } from './types';
import { t } from '../i18n';

const MONTH_KEYS = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const DAYS = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

export const monthShort = (m: number) => t(`month_${MONTH_KEYS[(m - 1 + 12) % 12]}`).toUpperCase();

export function holidayMonth(th?: ThemeDef | null): number | undefined {
  const h = th?.holiday;
  const m = typeof h === 'number' ? h : h && typeof h === 'object' ? Number(h.month) : NaN;
  return m >= 1 && m <= 12 ? Math.floor(m) : undefined;
}

export const isHoliday = (th?: ThemeDef | null) => holidayMonth(th) !== undefined;

function md(s: string | undefined, month: number, fallbackDay: number): [number, number] {
  const m = /^(\d{1,2})-(\d{1,2})$/.exec(s || '');
  return m ? [Number(m[1]), Number(m[2])] : [month, fallbackDay];
}

/** "DEC 1 – 31" / "NOV 28 – JAN 2" */
export function holidayWindow(th: ThemeDef): string {
  const month = holidayMonth(th);
  if (!month) return '';
  const h = typeof th.holiday === 'object' && th.holiday ? th.holiday : undefined;
  const [fm, fd] = md(th.holidayFrom || h?.from, month, 1);
  const [tm, td] = md(th.holidayTo || h?.to, month, DAYS[month - 1] === 29 ? 28 : DAYS[month - 1]);
  return fm === tm ? `${monthShort(fm)} ${fd} – ${td}` : `${monthShort(fm)} ${fd} – ${monthShort(tm)} ${td}`;
}

/** Pickable right now? Non-holiday themes always are; holidays follow LobbyPayload.season.available. */
export function themeAvailable(th: ThemeDef, season?: SeasonInfo | null): boolean {
  if (!isHoliday(th)) return true;
  if (!season || !Array.isArray(season.available)) return true;
  return season.available.includes(th.id);
}

export function decorOf(cfg: UiConfig | null | undefined, themeId?: string): string | undefined {
  if (!cfg || !themeId) return undefined;
  return cfg.themes.find((x) => x.id === themeId)?.decor || undefined;
}

// ── colour ────────────────────────────────────────────────────────────────
export function hexRgb(hex?: string): [number, number, number] {
  let h = (hex || '#888888').replace('#', '');
  if (h.length === 3) h = h.split('').map((c) => c + c).join('');
  const n = parseInt(h.slice(0, 6), 16);
  return Number.isFinite(n) ? [(n >> 16) & 255, (n >> 8) & 255, n & 255] : [136, 136, 136];
}
export function mix(a: string, b: string, k: number): string {
  const x = hexRgb(a); const y = hexRgb(b);
  const c = x.map((v, i) => Math.round(v + (y[i] - v) * k));
  return `#${c.map((v) => v.toString(16).padStart(2, '0')).join('')}`;
}
export function rgba(hex: string, a: number): string {
  const [r, g, b] = hexRgb(hex);
  return `rgba(${r},${g},${b},${a})`;
}
export function luminance(hex: string): number {
  const [r, g, b] = hexRgb(hex);
  return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
}

// ── seeded random (stable art per theme) ─────────────────────────────────────
export function seeded(seed: string) {
  let h = 1779033703 ^ seed.length;
  for (let i = 0; i < seed.length; i++) { h = Math.imul(h ^ seed.charCodeAt(i), 3432918353); h = (h << 13) | (h >>> 19); }
  let a = h >>> 0;
  const next = () => {
    a |= 0; a = (a + 0x6d2b79f5) | 0;
    let r = Math.imul(a ^ (a >>> 15), 1 | a);
    r = (r + Math.imul(r ^ (r >>> 7), 61 | r)) ^ r;
    return ((r ^ (r >>> 14)) >>> 0) / 4294967296;
  };
  return {
    next,
    range: (lo: number, hi: number) => lo + (hi - lo) * next(),
    pick: <T,>(arr: T[]): T => arr[Math.floor(next() * arr.length) % arr.length],
  };
}

// ── unit shapes (centred on 0,0, roughly -1..1) ─────────────────────────────
export const SHAPES = {
  heart: 'M0 0.82C-0.95 0.12-1.05-0.42-0.78-0.72C-0.5-1.02-0.12-0.9 0-0.56C0.12-0.9 0.5-1.02 0.78-0.72C1.05-0.42 0.95 0.12 0 0.82Z',
  /** Heart-shaped clover leaf, tip at the origin, lobes pointing up */
  leaf: 'M0 0C-0.62-0.32-0.7-0.78-0.46-0.96C-0.26-1.1-0.06-1.02 0-0.84C0.06-1.02 0.26-1.1 0.46-0.96C0.7-0.78 0.62-0.32 0 0Z',
  /** Sakura petal with the notched tip */
  petal: 'M0-0.72L0.2-1C0.7-0.58 0.6 0.42 0 1C-0.6 0.42-0.7-0.58-0.2-1Z',
  maple:
    'M0-1L0.15-0.64L0.38-0.76L0.31-0.3L0.64-0.5L0.57-0.27L0.92-0.21L0.67 0L0.8 0.13L0.39 0.17L0.45 0.36L0.07 0.25L0.035 0.98L-0.035 0.98L-0.07 0.25L-0.45 0.36L-0.39 0.17L-0.8 0.13L-0.67 0L-0.92-0.21L-0.57-0.27L-0.64-0.5L-0.31-0.3L-0.38-0.76L-0.15-0.64Z',
  bat:
    'M0-0.1C0.03-0.17 0.05-0.2 0.07-0.3L0.11-0.17C0.22-0.22 0.38-0.32 0.55-0.31C0.71-0.29 0.85-0.39 1-0.33C0.9-0.22 0.86-0.08 0.88 0.05C0.76-0.03 0.66 0 0.6 0.09C0.5 0 0.4 0.02 0.32 0.13C0.22 0.05 0.12 0.09 0.06 0.17L0 0.26L-0.06 0.17C-0.12 0.09-0.22 0.05-0.32 0.13C-0.4 0.02-0.5 0-0.6 0.09C-0.66 0-0.76-0.03-0.88 0.05C-0.86-0.08-0.9-0.22-1-0.33C-0.85-0.39-0.71-0.29-0.55-0.31C-0.38-0.32-0.22-0.22-0.11-0.17L-0.07-0.3C-0.05-0.2-0.03-0.17 0-0.1Z',
  /** 4-point glint */
  glint: 'M0-1C0.07-0.25 0.25-0.07 1 0C0.25 0.07 0.07 0.25 0 1C-0.07 0.25-0.25 0.07-1 0C-0.25-0.07-0.07-0.25 0-1Z',
  /** Wheat grain */
  grain: 'M0-1C0.42-0.62 0.42 0.5 0 1C-0.42 0.5-0.42-0.62 0-1Z',
};

/** Shamrock (3 heart leaves + curled stem) as one path, scale 1 ≈ radius 1 */
export function shamrockPath(leaves = 3): string {
  const parts: string[] = [];
  const angles = leaves === 3 ? [0, 1.9, -1.9] : [Math.PI / 4, -Math.PI / 4, (3 * Math.PI) / 4, (-3 * Math.PI) / 4];
  for (const a of angles) parts.push(transformPath(SHAPES.leaf, 0.62, a));
  parts.push('M-0.05 0.05C0.02 0.4 0.12 0.7 0.34 0.98L0.4 0.94C0.2 0.66 0.11 0.4 0.06 0.04Z');
  return parts.join('');
}

/** Rotate + scale an absolute M/L/C/Z path (as used in SHAPES) */
export function transformPath(d: string, s: number, a: number, dx = 0, dy = 0): string {
  const cos = Math.cos(a); const sin = Math.sin(a);
  return d.replace(/(-?\d*\.?\d+)[ ,]?(-?\d*\.?\d+)/g, (_m, xs: string, ys: string) => {
    const x = parseFloat(xs) * s; const y = parseFloat(ys) * s;
    return `${(x * cos - y * sin + dx).toFixed(3)} ${(x * sin + y * cos + dy).toFixed(3)} `;
  });
}
