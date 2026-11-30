/*
 * core/router.js — in-app navigation between view modules.
 *
 * VIEW MODULE CONVENTION (js/views/*.js and js/views/dashboard/*.js)
 *   export default {
 *     name: 'home',                         // route name (§8.5), unique
 *     title: () => t('nav.home', 'Home'),   // string or (params) => string; phone top bar + document title
 *     icon: 'house',                        // Font Awesome solid name without "fa-"
 *     section: 'browse',                    // 'browse' | 'creator' | 'account' | 'staff' | 'dev'
 *     account: true,                        // optional; true = needs an account (me), else → onboarding.
 *                                           // Default true for dash*, profile, wallet; false for the rest.
 *     layout: { flush: true },              // optional; see ctx.setLayout
 *     render(params, ctx) { ... }           // build the page; may be async
 *   };
 *   A module may also export an ARRAY of such views (all are registered when the file loads).
 *
 * render(params, ctx) may append into ctx.el and/or return a Node, an array of Nodes, a string, or a Promise of those
 * (returned content is appended to ctx.el). While an async render is pending for more than ~150 ms a spinner shows.
 * Errors thrown by render show an error state.
 *
 * ctx
 *   name, params       the route
 *   el                 the content element (cleared before render; padded scroll content of the main area)
 *   scroller           the scrolling element around el (reset to the top on every navigation)
 *   device             'laptop' | 'tablet' | 'phone' at render time (the view is re-rendered when it changes)
 *   setTitle(text)     change the title after render (e.g. once a channel name is known)
 *   setRail(node, { width })  show `node` in the right rail (laptop/tablet; default width 360). Returns false on phone,
 *                      where there is no rail: render chat inline instead. setRail(null) hides it. Cleared on leave.
 *   setLayout({ flush, wide, bleed })  flush: no padding around el (edge-to-edge players/banners);
 *                      wide: no max-width; bleed: el fills the main area height (no outer scroll). Reset on leave.
 *   onLeave(fn)        run fn when the route is left or re-rendered (pass store/bus/onMessage "off" functions here)
 *   alive()            false once the route was left: check after every await before touching the DOM
 *   signal             AbortSignal aborted on leave (pass to fetch)
 *   navigate(name, params), back(), replace(name, params), refresh()
 *
 * API: register(viewOrArray), navigate(name, params, { replace }), back(), canBack(), current(), onRoute(fn),
 *      refresh(), mount(outlet), setGuard(fn), resolve(name), ROUTE_FILES.
 * Route params conventions: watch { streamId, stream? }, channel { handle } (or { id }), search { q },
 * browse { category?, server? }, onboarding { next?, nextParams? }, shop { shop }.
 */
import { h, icon, clear, append } from './dom.js';
import { t } from './i18n.js';
import * as bus from './bus.js';
import * as store from './store.js';

/** Route name → file under js/views/. */
export const ROUTE_FILES = {
  home: 'home.js',
  browse: 'browse.js',
  following: 'following.js',
  search: 'search.js',
  channel: 'channel.js',
  watch: 'watch.js',
  onboarding: 'onboarding.js',
  profile: 'profile.js',
  wallet: 'wallet.js',
  settings: 'settings.js',
  shop: 'shop.js',
  admin: 'admin.js',
  _kitchen: '_kitchen.js',
  dash: 'dashboard/stream.js',
  'dash-analytics': 'dashboard/analytics.js',
  'dash-community': 'dashboard/community.js',
  'dash-earnings': 'dashboard/earnings.js',
  'dash-interactions': 'dashboard/interactions.js',
};

const views = new Map();
const loads = new Map();
const listeners = new Set();
const stack = [];
let outlet = null;
let guard = null;
let cur = null;
let token = 0;

export function register(def) {
  (Array.isArray(def) ? def : [def]).forEach((v) => {
    if (v && typeof v === 'object' && v.name && typeof v.render === 'function') views.set(String(v.name), v);
  });
}

/** Load (once) and return the view for `name`, or null when its module is missing. */
export async function resolve(name) {
  if (views.has(name)) return views.get(name);
  const file = ROUTE_FILES[name];
  if (!file) return null;
  if (!loads.has(file)) {
    loads.set(file, import('../views/' + file)
      .then((m) => { register(m && m.default); return true; })
      .catch((err) => { console.warn('[pulse] view "' + name + '" (views/' + file + ') could not be loaded:', err && err.message ? err.message : err); return false; }));
  }
  await loads.get(file);
  return views.get(name) || null;
}

/**
 * Guard runs before every render: fn(name, params, view) → null (go on) | { redirect, params } | { render: () => Node, title }.
 */
export function setGuard(fn) {
  guard = typeof fn === 'function' ? fn : null;
}

/**
 * outlet = { el, scroller, onTitle(text), onRail(node, opts) → bool, onLayout(layout) }. Re-renders the current route.
 */
export function mount(o) {
  outlet = o || null;
  if (cur && outlet) go(cur.name, cur.params, null, { silent: true });
}

export function current() {
  return cur ? { name: cur.name, params: cur.params, view: cur.view } : null;
}

export function canBack() {
  return stack.length > 0;
}

export function onRoute(fn) {
  if (typeof fn !== 'function') return () => {};
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function sameParams(a, b) {
  try { return JSON.stringify(a || {}) === JSON.stringify(b || {}); } catch (e) { return false; }
}

export function navigate(name, params, opts) {
  if (!name) return Promise.resolve();
  const p = params && typeof params === 'object' ? params : {};
  const o = opts || {};
  const prev = cur ? { name: cur.name, params: cur.params } : null;
  if (prev && !o.replace && !(prev.name === name && sameParams(prev.params, p))) {
    stack.push(prev);
    if (stack.length > 60) stack.shift();
  }
  return go(String(name), p, prev, o);
}

export function back() {
  const prev = stack.pop();
  const from = cur ? { name: cur.name, params: cur.params } : null;
  if (prev) { go(prev.name, prev.params, from, {}); return true; }
  go('home', {}, from, {});
  return false;
}

export function refresh() {
  if (cur) return go(cur.name, cur.params, null, { silent: true });
  return Promise.resolve();
}

function leave() {
  if (!cur) return;
  const r = cur;
  r.dead = true;
  try { if (r.ctrl) r.ctrl.abort(); } catch (e) { /* ignore */ }
  r.leave.splice(0).forEach((fn) => {
    try { fn(); } catch (err) { console.error('[pulse] onLeave failed', err); }
  });
}

function titleOf(view, params) {
  if (!view) return '';
  try { return typeof view.title === 'function' ? String(view.title(params) || '') : String(view.title || ''); } catch (e) { return ''; }
}

function stateBox(iconName, title, body, tone) {
  return h('div.empty.route-state', { class: tone ? 'tone-' + tone : '' },
    h('div.empty-tile', icon(iconName)),
    h('b.empty-title', title),
    body ? h('p.empty-body', body) : null);
}

function loadingBox() {
  return h('div.route-loading', { attrs: { 'aria-busy': 'true' } }, h('span.spin', { attrs: { role: 'status' } }));
}

async function go(name, params, prev, opts) {
  leave();
  const my = ++token;
  const ctrl = typeof AbortController === 'function' ? new AbortController() : null;
  const route = { name, params, view: null, leave: [], ctrl, dead: false };
  cur = route;
  if (!opts.silent) {
    Array.from(listeners).forEach((fn) => {
      try { fn({ name, params }, prev); } catch (err) { console.error('[pulse] onRoute listener failed', err); }
    });
  }
  const o = outlet;
  if (!o) return;
  clear(o.el);
  o.onRail(null);
  o.onLayout({});
  try { o.scroller.scrollTop = 0; } catch (e) { /* ignore */ }

  let spinner = null;
  const spinTimer = setTimeout(() => {
    if (my === token && !o.el.firstChild) { spinner = loadingBox(); o.el.appendChild(spinner); }
  }, 150);
  const done = () => { clearTimeout(spinTimer); if (spinner && spinner.parentNode) spinner.parentNode.removeChild(spinner); spinner = null; };

  const view = await resolve(name);
  if (my !== token) { clearTimeout(spinTimer); return; }
  route.view = view;

  if (guard) {
    let g = null;
    try { g = guard(name, params, view); } catch (err) { console.error('[pulse] route guard failed', err); }
    if (g && g.redirect && g.redirect !== name) { done(); navigate(g.redirect, g.params || {}, { replace: true }); return; }
    if (g && typeof g.render === 'function') {
      done();
      clear(o.el);
      append(o.el, g.render());
      o.onTitle(g.title || titleOf(view, params));
      return;
    }
  }

  if (!view) {
    done();
    clear(o.el);
    o.el.appendChild(stateBox('person-digging', t('router.missing_title', 'This page is not ready yet'),
      t('router.missing_body', 'It will show up here once it is installed.')));
    o.onTitle(name === '_kitchen' ? 'Kitchen' : '');
    return;
  }

  o.onTitle(titleOf(view, params));
  if (view.layout) o.onLayout(view.layout);

  const ctx = {
    name,
    params,
    el: o.el,
    scroller: o.scroller,
    device: store.get('device'),
    signal: ctrl ? ctrl.signal : undefined,
    setTitle: (text) => { if (!route.dead) o.onTitle(String(text == null ? '' : text)); },
    setRail: (node, ropts) => (route.dead ? false : o.onRail(node || null, ropts || {})),
    setLayout: (l) => { if (!route.dead) o.onLayout(l || {}); },
    onLeave: (fn) => { if (typeof fn === 'function') { if (route.dead) { try { fn(); } catch (e) { /* ignore */ } } else route.leave.push(fn); } },
    alive: () => !route.dead && my === token,
    navigate: (n, p, op) => navigate(n, p, op),
    back: () => back(),
    replace: (n, p) => navigate(n, p, { replace: true }),
    refresh: () => refresh(),
  };

  try {
    const out = await view.render(params, ctx);
    if (my !== token) return;
    done();
    if (out != null) append(o.el, out);
  } catch (err) {
    console.error('[pulse] view "' + name + '" failed to render', err);
    if (my !== token) return;
    done();
    clear(o.el);
    o.el.appendChild(stateBox('triangle-exclamation', t('router.error_title', 'This page hit a problem'),
      (err && err.message) ? String(err.message) : t('router.error_body', 'Try again in a moment.'), 'red'));
  }
}

bus.on('nav', (p) => {
  if (p && p.name) navigate(p.name, p.params || {}, p.opts || {});
});
bus.on('nav:back', () => back());
