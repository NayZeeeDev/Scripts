// Client-side registration rules shared by Create, the lobby rename and the admin rename.
// Mirrors server/validate.lua; the server re-checks everything.
import { t } from '../i18n';
import type { UiConfig } from './types';

export function regOpts(cfg: UiConfig) {
  const r = cfg.registration || ({} as UiConfig['registration']);
  const obj = <T extends object>(v: unknown, d: T): T & { enabled: boolean } =>
    v === false ? { ...d, enabled: false } : v && typeof v === 'object' ? { ...d, enabled: true, ...(v as object) } : { ...d, enabled: v !== undefined ? !!v : true };
  return {
    nameMin: r.nameMin ?? 2, nameMax: r.nameMax ?? 16, minAge: r.minAge ?? 18, maxAge: r.maxAge ?? 90,
    height: obj(r.height, { min: 150, max: 210, default: 175 }),
    nationality: obj(r.nationality, { required: true, default: '' }),
    backstory: { ...obj(r.backstory, { required: false, min: 20, max: 600 }), enabled: r.backstory ? (r.backstory as { enabled: boolean }).enabled !== false : false },
    genders: r.genders?.length ? r.genders : ['m', 'f'],
    blacklist: (r.blacklist || []).map((x) => x.toLowerCase()),
  };
}

export type RegOpts = ReturnType<typeof regOpts>;

export const capitalize = (s: string) => s.replace(/(^|[\s\-'])(\p{L})(\p{L}*)/gu, (_, a: string, b: string, c: string) => a + b.toUpperCase() + c.toLowerCase());

const NAME_RE = /^[A-Za-z][A-Za-z\s'-]*$/; // same rule as the server (server/validate.lua)

/** First / last name rule → error text or undefined */
export function nameError(v: string, R: RegOpts): string | undefined {
  const s = v.trim();
  if (!s) return t('v_required');
  if (s.length < R.nameMin) return t('v_min', R.nameMin);
  if (s.length > R.nameMax) return t('v_max', R.nameMax);
  if (!NAME_RE.test(s)) return t('v_letters');
  if (R.blacklist.some((b) => s.toLowerCase().includes(b))) return t('v_blacklist');
  return undefined;
}
