/*
 * core/i18n.js — every user-visible string goes through t().
 *
 *   t('area.key', 'English fallback', { name: 'Tlay' })   → "Hello Tlay" for 'Hello {name}'
 *
 * The locale table comes from the init payload (`locale`, i.e. Locales[x].ui in locales/<lang>.lua). Keys may be flat
 * (`['area.key'] = '...'`) or nested (`area = { key = '...' }`); both are looked up. Missing keys fall back to the English
 * text given in the call, so the JS always works without a locale file.
 * {brand}, {currency} and {points} are filled from the init payload's brand when the call does not pass them.
 */

let table = {};
let lang = 'en';
const brand = { brand: 'Pulse', currency: 'Sparks', points: 'Charge' };

/** Replace the active string table. `code` is an optional BCP 47 language tag used for number/date formatting. */
export function setLocale(tbl, code) {
  table = tbl && typeof tbl === 'object' && !Array.isArray(tbl) ? tbl : {};
  if (code) lang = String(code);
  try { document.documentElement.lang = lang; } catch (e) { /* no document */ }
}

/** Brand names used for {brand}, {currency} and {points}. */
export function setBrand(b) {
  if (!b || typeof b !== 'object') return;
  if (b.name) brand.brand = String(b.name);
  if (b.currency) brand.currency = String(b.currency);
  if (b.points) brand.points = String(b.points);
}

export function getBrand() {
  return { name: brand.brand, currency: brand.currency, points: brand.points };
}

export function getLang() {
  return lang;
}

/** Raw lookup without fallback. Returns undefined when the key is missing. */
export function lookup(key) {
  if (!key) return undefined;
  const k = String(key);
  if (Object.prototype.hasOwnProperty.call(table, k) && typeof table[k] === 'string') return table[k];
  let cur = table;
  const parts = k.split('.');
  for (let i = 0; i < parts.length; i++) {
    if (cur && typeof cur === 'object' && Object.prototype.hasOwnProperty.call(cur, parts[i])) cur = cur[parts[i]];
    else return undefined;
  }
  return typeof cur === 'string' ? cur : undefined;
}

export function interpolate(str, vars) {
  return String(str).replace(/\{(\w+)\}/g, (m, k) => {
    if (vars && vars[k] != null) return String(vars[k]);
    if (Object.prototype.hasOwnProperty.call(brand, k)) return brand[k];
    return m;
  });
}

/** Translate `key`; `fallback` is the English text; `vars` fills {name} placeholders. */
export function t(key, fallback, vars) {
  let s = lookup(key);
  if (s == null) s = fallback != null ? String(fallback) : String(key);
  return interpolate(s, vars);
}

// English text for codes the UI raises itself, used when the locale table has no `errors` entry.
const ERRORS = {
  network: 'Pulse can\'t be reached right now. Try again soon.',
  not_configured: 'Network not configured. Ask staff to set the server key.',
  unauthorized: 'This server is not connected to the network.',
  rate_limited: 'Slow down a little.',
  internal: 'Something went wrong. Try again.',
  bad_request: 'That did not work.',
  not_found: 'Not found.',
  forbidden: 'You are not allowed to do that.',
  no_account: 'Create your channel first.',
  banned: 'You are banned.',
  insufficient_sparks: 'Not enough {currency}.',
  insufficient_points: 'Not enough points.',
  offline: 'This channel is offline.',
  busy: 'Busy. Try again in a moment.',
  unknown: 'Something went wrong.',
};

/** Human text for an error code (gateway or Lua). */
export function errorText(code, fallback) {
  const c = String(code || 'unknown');
  const s = lookup('errors.' + c);
  if (s) return interpolate(s);
  if (fallback) return interpolate(fallback);
  if (ERRORS[c]) return interpolate(ERRORS[c]);
  return t('errors.unknown', ERRORS.unknown);
}
