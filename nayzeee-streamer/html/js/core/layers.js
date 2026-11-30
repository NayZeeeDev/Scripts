/*
 * core/layers.js — design scale and the overlay layers (#modal-root, #toast-root).
 *
 * The UI is designed at 1920×1080. `--s` = min(innerWidth/1920, innerHeight/1080) is set on :root and device frames are
 * scaled with transform: scale(var(--s)). In fill mode (?frame=phone) --s is 1 and nothing is scaled.
 * Overlays (modals, toasts, menus, tooltips) live outside the scaled frame, so they read scale() and the screen rectangle
 * of the open device: syncLayers() writes --scr-x/--scr-y/--scr-w/--scr-h/--scr-r (viewport px) on both layer roots;
 * modals and toasts position themselves inside that rectangle and scale their content by --s.
 */

export const DESIGN_W = 1920;
export const DESIGN_H = 1080;

let s = 1;
let fill = false;
let screenEl = null;
let posEl = null;
let screenRadius = 0;

export function scale() {
  return s;
}

export function isFill() {
  return fill;
}

/** Compute --s now. Called on resize by main.js. */
export function applyScale() {
  s = fill ? 1 : Math.min(window.innerWidth / DESIGN_W, window.innerHeight / DESIGN_H) || 1;
  document.documentElement.style.setProperty('--s', String(Math.round(s * 10000) / 10000));
  syncLayers();
  return s;
}

export function setFill(on) {
  fill = !!on;
  document.documentElement.classList.toggle('fill', fill);
  applyScale();
}

/**
 * Register the device screen element (`screen`) and its positioned, scaled (not animated) wrapper (`pos`).
 * Pass nulls when the app is closed so overlays use the whole viewport.
 */
export function setScreen(screen, pos, radius) {
  screenEl = screen || null;
  posEl = pos || null;
  screenRadius = radius || 0;
  syncLayers();
}

export function modalRoot() {
  return document.getElementById('modal-root') || document.body;
}

export function toastRoot() {
  return document.getElementById('toast-root') || document.body;
}

/** The open device screen in viewport px: { x, y, w, h, r } (whole viewport when no screen). */
export function screenRect() {
  if (screenEl && posEl && screenEl.isConnected) {
    if (fill) {
      const r = screenEl.getBoundingClientRect();
      return { x: r.left, y: r.top, w: r.width, h: r.height, r: 0 };
    }
    const pr = posEl.getBoundingClientRect();
    let x = 0; let y = 0; let n = screenEl;
    while (n && n !== posEl) { x += n.offsetLeft; y += n.offsetTop; n = n.offsetParent; }
    if (n === posEl) {
      return { x: pr.left + x * s, y: pr.top + y * s, w: screenEl.offsetWidth * s, h: screenEl.offsetHeight * s, r: screenRadius * s };
    }
    const r = screenEl.getBoundingClientRect();
    return { x: r.left, y: r.top, w: r.width, h: r.height, r: screenRadius * s };
  }
  return { x: 0, y: 0, w: window.innerWidth, h: window.innerHeight, r: 0 };
}

export function syncLayers() {
  const r = screenRect();
  [document.getElementById('modal-root'), document.getElementById('toast-root')].forEach((el) => {
    if (!el) return;
    el.style.setProperty('--scr-x', r.x + 'px');
    el.style.setProperty('--scr-y', r.y + 'px');
    el.style.setProperty('--scr-w', r.w + 'px');
    el.style.setProperty('--scr-h', r.h + 'px');
    el.style.setProperty('--scr-r', r.r + 'px');
  });
}
