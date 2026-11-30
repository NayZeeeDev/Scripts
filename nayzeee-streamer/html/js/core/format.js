/*
 * core/format.js — numbers, money, durations and dates.
 *
 *   num(1234) '1.2K'  num(3400000) '3.4M'  int(12345) '12,345'  money(4500) '$4,500'  duration(3725) '1:02:05'
 *   uptime(startedAt) '1:02:05'  ago(iso) '5m ago'  date(iso) 'Nov 30'  date(iso, { year: true }) 'Nov 30, 2026'
 *   time(iso) '14:05'  minutes(135) '2h 15m'  pct(0.123) '12%'  signed(5) '+5'
 */
import { t } from './i18n.js';

let currency = '$';
let numLocale = 'en-US';

export function setCurrency(symbol) {
  if (symbol != null && symbol !== '') currency = String(symbol);
}

export function getCurrency() {
  return currency;
}

export function setNumberLocale(code) {
  try { new Intl.NumberFormat(code); numLocale = code; } catch (e) { /* keep */ }
}

function toNum(n) {
  const v = Number(n);
  return Number.isFinite(v) ? v : 0;
}

function short(v) {
  const a = Math.abs(v);
  if (a >= 100) return String(Math.round(v));
  const r = Math.round(v * 10) / 10;
  return String(r).replace(/\.0$/, '');
}

/** Compact count: 999, 1.2K, 12.3K, 123K, 1.2M, 3.4B. */
export function num(n) {
  const v = toNum(n);
  const a = Math.abs(v);
  if (a < 1000) return String(Math.round(v));
  if (a < 999950) return short(v / 1e3) + 'K';
  if (a < 999950000) return short(v / 1e6) + 'M';
  return short(v / 1e9) + 'B';
}

/** Full integer with grouping: 12,345. */
export function int(n) {
  try { return Math.round(toNum(n)).toLocaleString(numLocale); } catch (e) { return String(Math.round(toNum(n))); }
}

/** Money in the server currency: $4,500. decimals defaults to 0 (2 when the value has cents). */
export function money(n, opts) {
  const v = toNum(n);
  const o = opts || {};
  const dec = o.decimals != null ? o.decimals : (Math.round(v) === v ? 0 : 2);
  let s;
  try { s = Math.abs(v).toLocaleString(numLocale, { minimumFractionDigits: dec, maximumFractionDigits: dec }); } catch (e) { s = Math.abs(v).toFixed(dec); }
  return (v < 0 ? '-' : '') + (o.symbol != null ? o.symbol : currency) + s;
}

function pad(n) {
  return n < 10 ? '0' + n : String(n);
}

/** Seconds → h:mm:ss (or m:ss under an hour). */
export function duration(seconds) {
  let s = Math.max(0, Math.floor(toNum(seconds)));
  const hh = Math.floor(s / 3600); s -= hh * 3600;
  const mm = Math.floor(s / 60); const ss = s - mm * 60;
  return hh > 0 ? hh + ':' + pad(mm) + ':' + pad(ss) : mm + ':' + pad(ss);
}

function ms(iso) {
  if (iso == null || iso === '') return NaN;
  if (typeof iso === 'number') return iso;
  if (iso instanceof Date) return iso.getTime();
  return Date.parse(iso);
}

/** Time since `startedAt` (ISO, ms or Date) as h:mm:ss. */
export function uptime(startedAt, now) {
  const start = ms(startedAt);
  if (!Number.isFinite(start)) return '0:00';
  return duration(((now || Date.now()) - start) / 1000);
}

/** Relative time: just now, 5m ago, 3h ago, 2d ago, 3w ago, then a date. Future times read "in 5m". */
export function ago(iso, now) {
  const at = ms(iso);
  if (!Number.isFinite(at)) return '';
  const diff = ((now || Date.now()) - at) / 1000;
  const a = Math.abs(diff);
  const future = diff < 0;
  let n; let key; let fb;
  if (a < 45) return future ? t('time.soon', 'soon') : t('time.just_now', 'just now');
  if (a < 3600) { n = Math.max(1, Math.round(a / 60)); key = 'm'; fb = '{n}m'; }
  else if (a < 86400) { n = Math.round(a / 3600); key = 'h'; fb = '{n}h'; }
  else if (a < 86400 * 7) { n = Math.round(a / 86400); key = 'd'; fb = '{n}d'; }
  else if (a < 86400 * 35) { n = Math.round(a / (86400 * 7)); key = 'w'; fb = '{n}w'; }
  else return date(at, { year: new Date(at).getFullYear() !== new Date().getFullYear() });
  const unit = t('time.unit_' + key, fb, { n });
  return future ? t('time.in', 'in {t}', { t: unit }) : t('time.ago', '{t} ago', { t: unit });
}

/** Short date: 'Nov 30' (+ year with { year: true }, + time with { time: true }). */
export function date(iso, opts) {
  const at = ms(iso);
  if (!Number.isFinite(at)) return '';
  const o = opts || {};
  const f = { month: 'short', day: 'numeric' };
  if (o.year) f.year = 'numeric';
  if (o.weekday) f.weekday = 'short';
  if (o.time) { f.hour = '2-digit'; f.minute = '2-digit'; f.hour12 = false; }
  try { return new Intl.DateTimeFormat(numLocale, f).format(new Date(at)); } catch (e) { return new Date(at).toDateString(); }
}

/** 24 h clock: '14:05'. */
export function time(iso) {
  const at = ms(iso);
  if (!Number.isFinite(at)) return '';
  const d = new Date(at);
  return pad(d.getHours()) + ':' + pad(d.getMinutes());
}

/** Minutes → '2h 15m' / '45m' / '3d 4h'. */
export function minutes(min) {
  const m = Math.max(0, Math.round(toNum(min)));
  if (m < 60) return t('time.minutes', '{n}m', { n: m });
  const hTotal = Math.floor(m / 60);
  if (hTotal < 48) {
    const rest = m - hTotal * 60;
    return rest ? t('time.hours_minutes', '{h}h {m}m', { h: hTotal, m: rest }) : t('time.hours', '{n}h', { n: hTotal });
  }
  const d = Math.floor(hTotal / 24);
  const hh = hTotal - d * 24;
  return hh ? t('time.days_hours', '{d}d {h}h', { d, h: hh }) : t('time.days', '{n}d', { n: d });
}

/** Ratio → percent text. pct(0.123) '12%', pct(0.123, 1) '12.3%'. */
export function pct(ratio, digits) {
  const v = toNum(ratio) * 100;
  const d = digits || 0;
  return (Math.round(v * Math.pow(10, d)) / Math.pow(10, d)).toFixed(d) + '%';
}

/** +5 / -3 / 0 with grouping. */
export function signed(n) {
  const v = Math.round(toNum(n));
  return (v > 0 ? '+' : v < 0 ? '-' : '') + int(Math.abs(v));
}
