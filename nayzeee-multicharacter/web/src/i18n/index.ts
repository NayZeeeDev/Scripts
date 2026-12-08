import en, { type I18nKey } from './en';
import es from './es';
import fr from './fr';
import de from './de';
import ptBR from './ptBR';

/** Built-in languages (Config.Locale). Anything else falls back to English. */
const LANGS: Record<string, Partial<Record<I18nKey, string>>> = { es, fr, de, 'pt-BR': ptBR, pt: ptBR };

let dict: Record<string, string> = { ...en };
let current = 'en';

/** Pick the built-in language, then merge overrides from UiConfig.locale (either the `ui` sub-table or flat keys). */
export function setLocale(locale?: Record<string, unknown>, lang?: string) {
  const code = lang && (LANGS[lang] ? lang : LANGS[lang.split('-')[0].toLowerCase()] ? lang.split('-')[0].toLowerCase() : null);
  current = code || 'en';
  dict = { ...en, ...(code ? (LANGS[code] as Record<string, string>) : {}) };
  if (!locale) return;
  const src = (locale.ui && typeof locale.ui === 'object' ? locale.ui : locale) as Record<string, unknown>;
  for (const [k, v] of Object.entries(src)) if (typeof v === 'string' && k in en) dict[k] = v;
}

/** Active built-in language code ('en' when none matched). */
export const lang = () => current;

export function t(key: I18nKey | string, ...args: (string | number)[]): string {
  let s = dict[key] ?? key;
  for (const a of args) s = s.replace('%s', String(a));
  return s;
}

export type { I18nKey };
