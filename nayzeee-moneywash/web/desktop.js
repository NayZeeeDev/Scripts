/* The desktop of the laptop: apps, taskbar, gadgets. Used by the pages (ops.js) and by the picture on the idle laptop (screen.html),
   so both show the same thing while the camera glides in. */
'use strict';

const deskIcon = (name, cls) => `<i class="fa-solid fa-${name}${cls ? ' ' + cls : ''}"></i>`;
/* page, label, icon, what it is for */
const APPS = [
  ['home', 'Overview', 'gauge-high', 'Washers, power, storage and room at a glance'], ['production', 'Production', 'soap', 'Washers, shift presets, batch queue and detergent'], ['storage', 'Storage', 'vault', 'Dirty and clean cash, drop contracts'],
  ['assets', 'Assets', 'boxes-stacked', 'Move, store, sell and check your machines'], ['supply', 'Supply', 'cart-shopping', 'Wallet, new equipment, supplies and shipments'], ['skills', 'Skills', 'diagram-project', 'Upgrades for the whole facility'],
  ['team', 'Team', 'users', 'Members, roles and permissions'], ['activity', 'Activity', 'clock-rotate-left', 'Who did what, and where the money went'], ['facility', 'Facility', 'warehouse', 'Security, door camera, readiness and purge'],
];
const deskBadge = (b) => (b ? `<em class="${b === '!' ? 'hot' : ''}">${b}</em>` : '');
const wallClock = () => { const d = new Date(); return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0'); };
const gadgetRow = (a, b, cls) => `<div class="kv"><span>${a}</span><b class="${cls || ''}">${b}</b></div>`;

/** o = { badges, gadgets: html } */
const desktopHtml = (o) => `<div class="desk"><div class="icons">${APPS.map((a) => `<button data-do="go" data-x="${a[0]}" data-tip="${a[3]}"><span class="app-i">${deskIcon(a[2])}${deskBadge(o.badges[a[0]])}</span><span>${a[1]}</span></button>`).join('')}</div><aside class="gadgets">${o.gadgets}</aside></div>`;
/** o = { badges, page, tray: html } */
const taskbarHtml = (o) => `<nav class="task"><button class="${o.page ? '' : 'on'}" data-do="go" data-x="" data-tip="Desktop">${deskIcon('grip')}</button><hr>${APPS.map((a) => `<button class="${o.page === a[0] ? 'on' : ''}" data-do="go" data-x="${a[0]}" data-tip="${a[1]}">${deskIcon(a[2])}${deskBadge(o.badges[a[0]])}</button>`).join('')}<span class="grow"></span>${o.tray}
  <span class="tray" data-tip="Your time">${deskIcon('clock', 'mute')}<span class="n" data-now="1">${wallClock()}</span></span><button class="tray off" data-do="close" data-tip="Leave the laptop (Esc)">${deskIcon('power-off')}</button></nav>`;
const clockGadget = (label, sub) => `<div class="gad"><span class="lab">${label}</span><b class="n clock" data-now="1">${wallClock()}</b><span class="mute">${sub}</span></div>`;
setInterval(() => { const t = wallClock(); document.querySelectorAll('[data-now]').forEach((e) => { if (e.textContent !== t) e.textContent = t; }); }, 1000);
