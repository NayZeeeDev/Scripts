/*
 * core/bus.js — tiny in-page event bus.
 *
 *   const off = on('chat', (msg) => ...);  once('booth:done', fn);  emit('nav', { name: 'watch', params: { streamId } });
 *
 * Known events (contract, §8.4): chat, event, live:state, live:stats, watch:state, me, points, nav, mini:open {stream},
 * booth:done {url, kind}, booth:cancel.
 * `nav` is a navigation REQUEST: emit('nav', { name, params, opts }) makes the router navigate (lets modules that do not
 * import the router change the view). emit('nav:back') goes back. Listen to route changes with router.onRoute().
 * on('*', fn) receives every event as fn(payload, eventName).
 */

const map = new Map();

export function on(evt, fn) {
  if (typeof fn !== 'function') return () => {};
  let set = map.get(evt);
  if (!set) { set = new Set(); map.set(evt, set); }
  set.add(fn);
  return () => off(evt, fn);
}

export function off(evt, fn) {
  const set = map.get(evt);
  if (set) { set.delete(fn); if (!set.size) map.delete(evt); }
}

export function once(evt, fn) {
  const offFn = on(evt, (payload, name) => { offFn(); fn(payload, name); });
  return offFn;
}

export function emit(evt, payload) {
  const run = (set) => {
    if (!set) return;
    Array.from(set).forEach((fn) => {
      try { fn(payload, evt); } catch (err) { console.error('[pulse] bus handler for "' + evt + '" failed', err); }
    });
  };
  run(map.get(evt));
  if (evt !== '*') run(map.get('*'));
}
