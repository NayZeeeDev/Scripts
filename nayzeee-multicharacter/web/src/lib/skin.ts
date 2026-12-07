// Interface colour resolution (contract §14 / §15): holiday palette > personal colour > server accent,
// plus the HSL maths that derives a full hi/base/lo set from one picked colour.
import type { Settings, ThemeDef, UiConfig, View } from './types';
import { hexToRgb, resolveAccent } from './format';
import { luminance } from './seasonal';

export type Triplet = [string, string, string];

// ── HSL ────────────────────────────────────────────────────────────────────
export function hexToHsl(hex: string): [number, number, number] | null {
  const rgb = hexToRgb(hex);
  if (!rgb) return null;
  const [r, g, b] = rgb.split(' ').map((v) => Number(v) / 255);
  const max = Math.max(r, g, b); const min = Math.min(r, g, b);
  const l = (max + min) / 2;
  let h = 0; let s = 0;
  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    h = max === r ? (g - b) / d + (g < b ? 6 : 0) : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    h *= 60;
  }
  return [h, s * 100, l * 100];
}

export function hslToRgb(h: number, s: number, l: number): string {
  s = Math.max(0, Math.min(100, s)) / 100; l = Math.max(0, Math.min(100, l)) / 100;
  const k = (n: number) => (n + h / 30) % 12;
  const a = s * Math.min(l, 1 - l);
  const f = (n: number) => l - a * Math.max(-1, Math.min(k(n) - 3, Math.min(9 - k(n), 1)));
  return `${Math.round(f(0) * 255)} ${Math.round(f(8) * 255)} ${Math.round(f(4) * 255)}`;
}

export const rgbToHex = (rgb: string) => `#${rgb.split(' ').map((v) => Number(v).toString(16).padStart(2, '0')).join('')}`;

/** One picked colour → [hi, base, lo]: base kept in a usable lightness band, hi lighter, lo darker */
export function deriveFromBase(hex: string): Triplet | null {
  const hsl = hexToHsl(hex);
  if (!hsl) return null;
  const [h, s, l0] = hsl;
  const l = Math.max(34, Math.min(76, l0));
  return [hslToRgb(h, Math.min(100, s + 6), Math.min(90, l + 14)), hslToRgb(h, s, l), hslToRgb(h, s, Math.max(14, l - 17))];
}

/** Theme palette → [hi, base, lo] (palette[0] high, palette[1] base, darker low) */
export function holidayAccent(palette?: string[] | null): Triplet | null {
  const p = (palette || []).filter((x) => typeof x === 'string' && hexToRgb(x));
  if (!p.length) return null;
  const hi = p[0];
  let base = p[1] || p[0];
  // a near-white / near-black base makes unreadable accent text: fall back to a deeper hi
  const lum = luminance(base);
  if (lum > 0.82 || lum < 0.1) base = rgbToHex(deriveFromBase(hi)![1]);
  const d = deriveFromBase(base)!;
  const bh = hexToHsl(base)!;
  return [hexToRgb(hi)!, hexToRgb(base)!, hslToRgb(bh[0], bh[1], Math.max(12, bh[2] - 16)) || d[2]];
}

/** Hex colour list of a personal preset / custom pick (for swatches + the preview) */
export function personalAccent(cfg: UiConfig | null | undefined, s: Settings): Triplet | null {
  const pc = cfg?.ui?.personalColors;
  if (!pc || pc.enabled === false) return null;
  if (s.accentMode === 'preset' && s.accentPreset && pc.presets?.[s.accentPreset]) return resolveAccent(pc.presets[s.accentPreset]);
  if (s.accentMode === 'custom' && pc.custom !== false && s.accentHex) return deriveFromBase(s.accentHex);
  return null;
}

/** Views that wear the holiday skin */
const SKIN_VIEWS: View[] = ['lobby', 'spawn'];

/** The holiday theme whose skin is active right now (contract §14), or undefined */
export function skinTheme(cfg: UiConfig | null | undefined, s: Settings, view: View, themeId?: string): ThemeDef | undefined {
  if (!cfg || cfg.ui?.holidaySkin === false || s.holidaySkin === false || !themeId || !SKIN_VIEWS.includes(view)) return undefined;
  const th = cfg.themes.find((x) => x.id === themeId);
  return th?.decor ? th : undefined;
}

export type AccentSource = 'holiday' | 'personal' | 'server';

/** Final accent: holiday (unless the player keeps their own colour) > personal > server */
export function computeAccent(cfg: UiConfig, s: Settings, holiday?: ThemeDef): { rgb: Triplet; source: AccentSource } {
  const personal = personalAccent(cfg, s);
  const hol = holiday ? holidayAccent(holiday.palette as string[]) : null;
  if (hol && !(personal && s.personalOverHoliday)) return { rgb: hol, source: 'holiday' };
  if (personal) return { rgb: personal, source: 'personal' };
  return { rgb: resolveAccent(cfg.ui?.accent, cfg.ui?.accents), source: 'server' };
}

export function applyAccentVars([hi, base, lo]: Triplet) {
  const r = document.documentElement.style;
  r.setProperty('--accent-hi', hi);
  r.setProperty('--accent', base);
  r.setProperty('--accent-lo', lo);
}

/** Presets sorted by hue (Lua tables carry no order), greys last */
export function sortedPresets(presets?: Record<string, string[]>): [string, string[]][] {
  const list = Object.entries(presets || {}).filter(([, v]) => Array.isArray(v) && v.length >= 2);
  const key = (v: string[]) => {
    const hsl = hexToHsl(v[1]) || [0, 0, 50];
    return hsl[1] < 22 || hsl[2] > 84 ? 1000 + hsl[2] : (hsl[0] + 20) % 360;
  };
  return list.sort((a, b) => key(a[1]) - key(b[1]));
}
