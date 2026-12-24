/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · Chain Studio
   Left: the chain sidebar. Right: Fit (neck + hand), Look, Icon, Convert.
   The character stands between the panels; drag to orbit, scroll to zoom.
   ═══════════════════════════════════════════════════════════ */
'use strict';

const SD = {
  on: false, d: null, tab: 'fit', search: '', move: 0.005, rot: 5,
  kit: null, prog: null, icon: null, shots: [], owners: null, lk: { key: null, forSale: true, craftable: true },
};
H['studio:owners'] = (d) => { SD.owners = d; if (SD.on && SD.tab === 'look') sdRight(); };
const sdRoot = $('#studio');

const MOVES = [[0.001, '1mm'], [0.005, '5mm'], [0.01, '1cm'], [0.05, '5cm']];
const ROTS = [[1, '1°'], [5, '5°'], [15, '15°'], [45, '45°']];
const ANGLES = [['Top', 180, 85], ['¾', 200, 55], ['Front', 180, 12], ['Side', 270, 20]];
const CHROMA = [['green', '#00b140'], ['magenta', '#ff00ff'], ['blue', '#0047bb']];

const cur = () => SD.d && arr(SD.d.chains).find((c) => c.key === SD.d.current);
const n4 = (v) => (+v || 0).toFixed(4);
const n2 = (v) => (+v || 0).toFixed(2);

/* ─────────────── open / close ─────────────── */
H['studio:open'] = (d) => {
  SD.on = true;
  SD.d = d;
  SD.search = '';
  SD.icon = d.icon || null;
  sdRoot.hidden = false;
  document.body.classList.add('studio-on');
  sdRender();
};
H['studio:refresh'] = (d) => {
  if (!SD.on) return;
  SD.d = d;
  if (d.icon) SD.icon = d.icon;
  // someone is typing in the right panel (name, price, owner): don't wipe it, refresh the list only
  const a = document.activeElement;
  if (a && /INPUT|TEXTAREA/.test(a.tagName) && $('#sdRight').contains(a)) return sdLeft();
  sdRender();
};
H['studio:close'] = () => {
  dismissModal();
  SD.on = false;
  sdRoot.hidden = true;
  document.body.classList.remove('studio-on');
  $('#root').classList.remove('shooting');
};
H['studio:tune'] = (d) => {
  if (!SD.on || !SD.d) return;
  SD.d.tune = d.tune;
  sdValues();
};
H['studio:kit'] = (d) => {
  if (d.kind === 'status') { SD.kit = d.status; if (!SD.kit.running) SD.prog = null; }
  else if (d.kind === 'start') { SD.prog = { i: 0, n: 0, label: d.mode === 'scan' ? 'Checking…' : 'Starting…', mode: d.mode }; if (SD.kit) SD.kit.running = d.mode; }
  else if (d.kind === 'progress') SD.prog = { i: d.i, n: d.n, label: d.label || d.key, mode: SD.prog && SD.prog.mode };
  else if (d.kind === 'done') { SD.prog = null; SD.kit = d.status || SD.kit; S.v = Date.now(); }
  if (SD.on && SD.tab === 'convert') sdRight();
};

/* icon studio */
H['icon:state'] = (d) => {
  const was = SD.icon && SD.icon.active;
  SD.icon = d;
  $('#sdGuide').hidden = !d.active;
  if (!SD.on) return;
  if (was !== d.active || SD.tab === 'icon') sdRight();
};
H['icon:hide'] = () => $('#root').classList.add('shooting');
H['icon:show'] = () => $('#root').classList.remove('shooting');
H['icon:saved'] = (d) => { if (d.ok) { S.v = Date.now(); if (SD.on) sdLeft(); } };
window.addEventListener('nzc:icon', (e) => {
  SD.shots.unshift({ name: e.detail.name, png: e.detail.png });
  SD.shots = SD.shots.slice(0, 8);
  if (SD.on && SD.tab === 'icon') sdRight();
});

/* ─────────────── render ─────────────── */
function sdRender() { sdLeft(); sdRight(); }

/* sidebar: the chains, plus the status that used to sit in the header */
function sdLeft() {
  const d = SD.d;
  const prev = $('.sd-list', $('#sdLeft'));
  const top = prev ? prev.scrollTop : 0;
  const all = arr(d.chains);
  const q = SD.search.trim().toLowerCase();
  const rows = all.filter((c) => !q || c.label.toLowerCase().includes(q) || c.key.toLowerCase().includes(q));
  const fitted = all.filter((c) => c.fitted && (c.fitted.worn || c.fitted.auto)).length;
  const busy = SD.icon && SD.icon.batch;
  $('#sdLeft').innerHTML = `<div class="win sd-in">
    <div class="sd-group"><span class="lbl">Chains</span><span class="badge">${all.length}</span></div>
    <label class="inp">${icon('search')}<input id="sdSearch" placeholder="Search chains" value="${esc(SD.search)}"></label>
    <div class="sd-list">${rows.length ? rows.map((c) => {
      const v0 = arr(c.variants)[0] || {};
      return `<button class="sd-row ${c.key === d.current ? 'on' : ''}" data-sd="pick" data-v="${esc(c.key)}" ${busy ? 'disabled' : ''}>
        <span class="th">${chainImg(v0.prop, 'gem')}</span>
        <span class="sd-rt"><b>${esc(c.label)}</b><span>${c.origin === 'server' ? 'Clothing pack' : c.origin === 'config' ? 'config.lua' : 'Converted'} · ${arr(c.variants).length} texture${arr(c.variants).length === 1 ? '' : 's'}</span></span>
        <span class="sd-flags"><span class="sd-flag ${c.fitted.worn ? 'on' : c.fitted.auto ? 'auto' : ''}" title="${c.fitted.worn ? 'Neck fit saved' : c.fitted.auto ? 'Fits itself from the clothing (no save needed)' : 'Neck: not fitted yet'}">N</span><span class="sd-flag ${c.fitted.hold ? 'on' : ''}" title="Hand fit saved">H</span></span></button>`;
    }).join('') : `<div class="empty">${icon(all.length ? 'search' : 'folder')}<span>${all.length ? 'Nothing matches that search.' : 'No chains yet. Put chain clothing in the chains/ folder and press Build in Convert.'}</span></div>`}</div>
    <div class="sd-status">
      <div class="sd-group"><span class="lbl">Status</span></div>
      <div class="sd-stats2">
        <div class="stat"><span class="lbl">Fitted</span><b>${fitted}<small>/${all.length}</small></b><div class="meter"><i style="width:${all.length ? (fitted / all.length) * 100 : 0}%"></i></div></div>
        <div class="stat"><span class="lbl">Body</span><b>${d.female ? 'Female' : 'Male'}</b></div>
      </div>
      <div class="sd-legend"><span><span class="sd-flag on">N</span>Neck saved</span><span><span class="sd-flag auto">N</span>Auto</span><span><span class="sd-flag on">H</span>Hand saved</span></div>
    </div>
  </div>`;
  const list = $('.sd-list', $('#sdLeft'));
  if (list) list.scrollTop = top;
}

function chip(attrs, label, on, dis) { return `<button class="tog ${on ? 'on' : ''}" ${attrs} ${dis ? 'disabled' : ''}>${label}</button>`; }
const sec = (title, note, body, cls = '') => `<section class="sec ${cls}"><div class="sec-h"><span class="lbl">${title}</span>${note ? `<em>${note}</em>` : ''}</div>${body}</section>`;
const TAB_NAMES = { fit: 'Fit', look: 'Look', icon: 'Icon', convert: 'Convert' };

function sdRight() {
  const d = SD.d, c = cur();
  const busy = SD.icon && SD.icon.batch;
  const v = c && arr(c.variants).find((x) => x.letter === d.variant);
  let body = '';
  if (!c && SD.tab !== 'convert') body = `<div class="empty">${icon('folder')}<span>Convert a chain first (Convert tab).</span></div>`;
  else if (SD.tab === 'fit') body = sdFit(c);
  else if (SD.tab === 'look') {
    if (SD.lk.key !== c.key) {
      SD.lk = { key: c.key, forSale: c.forSale !== false, craftable: c.craftable !== false };
      SD.owners = null;
      post('studio:owners');
    }
    body = sdLook(c);
  }
  else if (SD.tab === 'icon') body = sdIcon(c);
  else body = sdConvert();

  $('#sdRight').innerHTML = `<div class="win sd-in">
    <header class="hd"><span class="mk"></span><h1>${TAB_NAMES[SD.tab]}</h1><span class="sp"></span><span class="ver">${VERSION}</span>
      <button class="x-close" data-sd="close" ${busy ? 'disabled' : ''}>Close</button></header>
    <nav class="tabs sd-tabs">${Object.entries(TAB_NAMES).map(([k, l]) => `<button class="tab ${SD.tab === k ? 'on' : ''}" data-sd="tab" data-v="${k}" ${busy ? 'disabled' : ''}>${l}</button>`).join('')}</nav>
    ${c && SD.tab !== 'convert' ? `<div class="sd-cur"><span class="th">${chainImg(v && v.prop, 'gem')}</span>
      <div class="sd-ct"><b>${esc(c.label)}</b><span>${d.female ? 'Female' : 'Male'} body · texture ${esc((d.variant || 'a').toUpperCase())}${v && v.label ? ` (${esc(v.label)})` : ''} of ${arr(c.variants).length}</span></div>
      ${c.exclusive ? `<span class="chip acc">${icon('crown')}Exclusive</span>` : ''}</div>
      ${arr(c.variants).length > 1 ? `<div class="sd-tex">${arr(c.variants).map((x) => `<button class="tog ${x.letter === d.variant ? 'on' : ''}" data-sd="variant" data-v="${x.letter}" ${busy ? 'disabled' : ''}>${esc(x.label || x.letter.toUpperCase())}</button>`).join('')}</div>` : ''}` : ''}
    <div class="sd-scroll">${body}</div>
  </div>`;
  sdValues();
  sdKeys();
}

function sdFit(c) {
  const d = SD.d, t = d.tune || { pos: {}, rot: {} };
  const hold = d.mode === 'hold';
  const groups = {};
  arr(d.bones).forEach((b) => { (groups[b.group] = groups[b.group] || []).push(b); });
  const bone = arr(d.bones).find((b) => b.id === t.bone);
  return `
    <div class="seg">${[['worn', 'On the neck'], ['hold', 'In the hand']].map(([k, l]) => `<button class="${d.mode === k ? 'on' : ''}" data-sd="mode" data-v="${k}">${icon(k === 'worn' ? 'gem' : 'hand')}${l}</button>`).join('')}</div>
    ${sec('Start from', hold ? 'Then nudge it into the hand' : 'Converted chains: From clothing', `
      <div class="togs">${arr(d.presets).map((p) => chip(`data-sd="preset" data-v="${p.key}"`, esc(p.label), false, p.from === 'clothing' && !c.hasCentre)).join('')}</div>
      ${!hold ? `<p class="note">Converted chains fit themselves: on the bone the clothing was rigged to, where it sat. Only save here to change that.</p><button class="btn sm" data-sd="fitAll">${icon('wand')}From clothing for every unfitted chain</button>` : ''}`)}
    ${hold ? sec('Pose', 'Preview only · default is Config.Hold.Anim', `<div class="togs">${arr(d.anims).map((a) => chip(`data-sd="pose" data-v="${a.key}"`, esc(a.label), a.key === d.holdAnim)).join('')}</div>`) : ''}
    ${sec('Move', "Character's left / right, forward / back, up / down", `
      <div class="pad">
        <button class="btn" data-move="r" data-s="-1">${icon('left')}Left</button><button class="btn" data-move="f" data-s="1">${icon('up')}Forward</button><button class="btn" data-move="r" data-s="1">Right${icon('right')}</button>
        <button class="btn" data-move="u" data-s="-1">${icon('down')}Down</button><button class="btn" data-move="f" data-s="-1">${icon('down')}Back</button><button class="btn" data-move="u" data-s="1">${icon('up')}Up</button>
      </div>
      <div class="steps"><span class="lbl">Step</span>${MOVES.map(([v, l]) => chip(`data-sd="mstep" data-v="${v}"`, l, SD.move === v)).join('')}</div>`)}
    ${sec('Rotate', "Around the chain's own centre", `
      <div class="pad">
        <button class="btn" data-rot="yaw" data-s="-1">${icon('undo')}Turn −</button><button class="btn" data-rot="pitch" data-s="-1">${icon('tilt')}Tilt −</button><button class="btn" data-rot="roll" data-s="-1">${icon('lean')}Lean −</button>
        <button class="btn" data-rot="yaw" data-s="1">${icon('rotate')}Turn +</button><button class="btn" data-rot="pitch" data-s="1">${icon('tilt')}Tilt +</button><button class="btn" data-rot="roll" data-s="1">${icon('lean')}Lean +</button>
      </div>
      <div class="steps"><span class="lbl">Step</span>${ROTS.map(([v, l]) => chip(`data-sd="rstep" data-v="${v}"`, l, SD.rot === v)).join('')}</div>`)}
    ${sec('Bone', bone ? esc(bone.label) : t.bone, Object.entries(groups).map(([g, list]) => `<div class="togs">${list.map((b) => chip(`data-sd="bone" data-v="${b.id}"`, esc(b.label), b.id === t.bone)).join('')}</div>`).join(''))}
    ${sec('Exact values', `<span class="chip ${d.calibrated ? 'ok' : 'warn'}">${icon(d.calibrated ? 'check' : 'alert')}${d.calibrated ? 'Calibrated' : 'Measured mode'}</span>`, `
      <div class="vals">${['x', 'y', 'z'].map((k) => `<label class="fld"><span class="lbl">Pos ${k}</span><span class="inp"><input data-val="pos" data-k="${k}" value="${n4(t.pos[k])}"></span></label>`).join('')}
        ${['x', 'y', 'z'].map((k) => `<label class="fld"><span class="lbl">Rot ${k}</span><span class="inp"><input data-val="rot" data-k="${k}" value="${n2(t.rot[k])}"></span></label>`).join('')}</div>
      <div class="row3"><button class="btn sm" data-sd="copy">${icon('copy')}config.lua</button><button class="btn sm" data-sd="revert">${icon('undo')}Last saved</button><button class="btn sm" data-sd="default">${icon('undo')}Default</button></div>`)}
    ${sec('Camera', '', `<div class="togs">${[['front', 'Front'], ['left', 'Left'], ['right', 'Right'], ['back', 'Back'], ['top', 'Top']].map(([k, l]) => chip(`data-sd="cam" data-v="${k}"`, l)).join('')}
        ${chip('data-sd="focus"', `${icon('eye')}Follow chain`, d.cam && d.cam.focus > 0.5)}</div>`)}
    <div class="sd-foot">
      <button class="btn pri" data-sd="save">${icon('save')}Save ${hold ? 'hand' : 'neck'} fit · ${d.female ? 'female' : 'male'}</button>
      <button class="btn ic dng" data-sd="clearFit" title="Forget the saved fit">${icon('trash')}</button>
    </div>`;
}

function sdOwners(c) {
  const o = SD.owners && SD.owners.key === c.key ? SD.owners : null;
  if (!o) return sec('Owners', 'Loading…', `<div class="empty sm">${icon('clock')}<span>Asking the server…</span></div>`);
  const list = arr(o.owners);
  const has = (lic) => list.some((w) => w.license === lic);
  const short = (lic) => String(lic || '').replace('license:', '').slice(0, 10) + '…';
  const ST = [['diamond', 'Real diamonds'], ['moissanite', 'Moissanite'], ['fake', 'Fake'], ['none', 'No stones']];
  return sec('Stones', 'What a diamond tester finds · players never see this', `
    <div class="togs">${ST.map(([k, l]) => chip(`data-sd="stones" data-v="${k}"`, esc(l), o.stones === k)).join('')}</div>
    <p class="note">One fake for a player: <b>/givefakechain [id] [chain] fake</b>.</p>`)
  + sec('Owners', list.length ? 'Only these game licenses can buy it' : 'Nobody: anyone can buy it', `
    ${list.length ? `<div class="list">${list.map((w, i) => `<div class="row"><span class="chip acc">${icon('crown')}Owner</span><div class="row-t"><b>${esc(w.name)}</b><span class="num">${esc(short(w.license))}</span></div>
      <button class="btn ic sm dng" data-sd="ownerDel" data-v="${i}" title="Remove">${icon('x')}</button></div>`).join('')}</div>` : ''}
    <span class="lbl sub">Add from online players</span>
    <div class="togs">${arr(o.online).map((p) => chip(`data-sd="ownerAdd" data-v="${esc(p.license)}" data-n="${esc(p.name)}"`, `${icon('user')}${esc(p.name)} <span class="num dim">#${p.id}</span>`, has(p.license))).join('') || '<p class="note">Nobody online.</p>'}</div>
    <span class="lbl sub">Or add someone who's offline</span>
    <p class="note">Their license is in txAdmin (Players &gt; their name).</p>
    <label class="inp">${icon('user')}<input id="owName" maxlength="40" placeholder="Their name (shown on the chain)"></label>
    <div class="row2 tight">
      <label class="inp">${icon('tag')}<input id="owLicense" placeholder="license:1a2b3c…"></label>
      <button class="btn pri" data-sd="ownerManual">${icon('check')}Add</button>
    </div>
    <p class="note">Exclusive chains only show in their owners' store. Anyone else can only get one by snatching it, or being given it.</p>`);
}

function sdLook(c) {
  return sec('Details', '', `
      <label class="fld"><span class="lbl">Name <em>What players see</em></span><span class="inp">${icon('tag')}<input id="lkLabel" maxlength="48" value="${esc(c.label)}"></span></label>
      <label class="fld"><span class="lbl">Store price <em>Also the value on the item</em></span><span class="inp"><small>$</small><input id="lkValue" type="number" min="0" value="${+c.price || 0}"></span></label>
      <div class="row2">
        ${chip(`data-sd="lkSale"`, `${icon('bag')}For sale`, SD.lk.forSale)}
        ${chip(`data-sd="lkCraft"`, `${icon('hammer')}Craftable`, SD.lk.craftable)}
      </div>
      ${arr(c.variants).length > 1 ? `<span class="lbl sub">Textures <em>Gold, Silver, Iced …</em></span>
        ${arr(c.variants).map((v) => `<label class="inp"><small>${v.letter.toUpperCase()}</small><input data-vl="${v.letter}" maxlength="24" placeholder="Texture ${v.letter.toUpperCase()}" value="${esc(v.label || '')}"></label>`).join('')}` : ''}
      <button class="btn pri" data-sd="look">${icon('save')}Save</button>`)
    + sdOwners(c)
    + sec('Try it', `Texture ${esc((SD.d.variant || 'a').toUpperCase())}`, `
      <button class="btn" data-sd="give">${icon('gift')}Put one in my pockets</button>
      <p class="note">Key <b>${esc(c.key)}</b> · /givechain id "${esc(c.label)}"${c.origin === 'server' ? `<br>Sell it only at the jewelry store: add <b>'${esc(c.key)}'</b> to Config.Appearance.Block` : ''}</p>`);
}

function sdIcon(c) {
  const ic = SD.icon || {};
  if (!ic.active) {
    return `${ic.hasScreenshot === false ? `<div class="alert warn">${icon('alert')}<span><b>screenshot-basic</b> isn't running. chainkit's drawn icons are used until you take real ones.</span></div>` : ''}
      ${sec('Icon studio', `${ic.size || 512}px transparent PNG`, `
        <p class="note">The chain floats in a lit chroma box under the map. Frame it, then shoot this one or every chain (every texture). Saved as <b>${esc((arr(c.variants).find((x) => x.letter === SD.d.variant) || {}).prop || '')}.png</b> in icons/ and ox_inventory/web/images.</p>
        <button class="btn pri" data-sd="iconOn" ${ic.hasScreenshot === false ? 'disabled' : ''}>${icon('camera')}Enter icon studio</button>`)}`;
  }
  const b = ic.batch, o = ic.orbit || {};
  const near = (y, e) => Math.abs(((o.yaw - y + 540) % 360) - 180) < 3 && Math.abs(o.elev - e) < 3;
  return `
    ${sec('Backdrop', "Pick one the chain doesn't use", `<div class="togs">${CHROMA.map(([k, col]) => chip(`data-sd="chroma" data-v="${k}"`, `<span class="sd-sw" style="background:${col}"></span>${k}`, ic.chroma === k, b)).join('')}</div>`)}
    ${sec('Angle', 'Or drag the view', `<div class="togs">${ANGLES.map(([l, y, e]) => chip(`data-sd="angle" data-yaw="${y}" data-elev="${e}"`, l, near(y, e), b)).join('')}</div>
      <div class="sd-axis"><span class="lbl">Zoom</span><input type="range" id="icZoom" min="0.4" max="3" step="0.05" value="${o.zoom || 1}" ${b ? 'disabled' : ''}><b class="num">${n2(o.zoom || 1)}</b></div>`)}
    ${b ? sec('Shooting every chain', `<b class="num">${b.i} / ${b.n}</b>`, `<div class="meter"><i style="width:${b.n ? (b.i / b.n) * 100 : 0}%"></i></div><button class="btn sm" data-sd="iconCancel">${icon('x')}Stop</button>`)
      : `<div class="row2"><button class="btn pri" data-sd="shoot">${icon('camera')}This chain</button><button class="btn" data-sd="batch">${icon('box')}Every chain</button></div>`}
    ${SD.shots.length ? sec('Last shots', '', `<div class="sd-shots">${SD.shots.map((s) => `<div class="sd-shot"><img src="${s.png}" alt=""></div>`).join('')}</div>`) : ''}
    <button class="btn" data-sd="iconOff" ${b ? 'disabled' : ''}>${icon('left')}Back to fitting</button>`;
}

function sdConvert() {
  const k = SD.kit;
  if (!k) return `<div class="empty">${icon('clock')}<span>Asking the server…</span></div>`;
  const p = SD.prog, running = !!k.running;
  const names = (list, tag, cls) => arr(list).map((x) => `<div class="row"><span class="chip ${cls}">${tag}</span><div class="row-t"><b>${esc(x.label || x.key || x)}</b>${x.variants > 1 ? `<span>${x.variants} textures</span>` : ''}</div></div>`).join('');
  const todo = arr(k.new).length + arr(k.changed).length;
  return `
    ${!k.enabled ? `<div class="alert warn">${icon('alert')}<span>The converter is off (Config.Convert.Enabled).</span></div>` : ''}
    ${k.enabled && !k.kit ? `<div class="alert warn">${icon('alert')}<span><b>chainkit</b> isn't installed for this server (${esc(k.platform || '?')}). Put it in tools/chainkit (see the README).</span></div>` : ''}
    <div class="stats4">
      <div class="stat"><span class="lbl">Chains</span><b>${k.chains || 0}</b></div>
      <div class="stat ${arr(k.new).length ? 'hot' : ''}"><span class="lbl">New</span><b>${arr(k.new).length}</b></div>
      <div class="stat ${arr(k.changed).length ? 'hot' : ''}"><span class="lbl">Changed</span><b>${arr(k.changed).length}</b></div>
      <div class="stat ${arr(k.removed).length ? 'warn' : ''}"><span class="lbl">Removed</span><b>${arr(k.removed).length}</b></div>
    </div>
    ${todo ? sec('Waiting to build', '', `<div class="list sd-names">${names(k.new, 'New', 'ok')}${names(k.changed, 'Changed', 'info')}</div>`) : ''}
    ${p ? sec(p.mode === 'scan' ? 'Checking' : p.mode === 'icons' ? 'Drawing icons' : p.mode === 'prune' ? 'Removing' : 'Converting', `<b>${esc(p.label || '')}</b>`, `
      <div class="meter"><i style="width:${p.n ? (p.i / p.n) * 100 : 8}%"></i></div><p class="note">${p.n ? `${p.i} of ${p.n}` : 'Working…'}</p>`) : ''}
    ${arr(k.problems).length ? sec("Couldn't convert", 'Last build', `<div class="list sd-names">
      ${arr(k.problems).map((p) => `<div class="row"><span class="chip ${p.kind === 'skip' ? 'warn' : 'info'}">${p.kind === 'skip' ? 'Skipped' : 'Heavy'}</span><div class="row-t"><b>${esc(p.label || p.file || '')}</b><span>${esc(p.reason || '')}</span></div></div>`).join('')}</div>`) : ''}
    ${arr(k.removed).length ? `<div class="alert warn">${icon('alert')}<span>${arr(k.removed).length} chain(s) have no files any more. They're <b>kept</b>, so nobody loses one (an update or a renamed folder causes this).
      <br><button class="btn sm dng" data-sd="kit" data-v="prune" ${running || !k.kit ? 'disabled' : ''}>${icon('trash')}Remove gone chains</button></span></div>` : ''}
    ${sec('Convert', '', `
      <div class="row2">
        <button class="btn" data-sd="kit" data-v="scan" ${running || !k.kit ? 'disabled' : ''}>${icon('search')}Check again</button>
        <button class="btn pri" data-sd="kit" data-v="build" ${running || !k.kit ? 'disabled' : ''}>${icon('bolt')}Build${todo ? ` (${todo})` : ''}</button>
        <button class="btn" data-sd="kit" data-v="rebuild" ${running || !k.kit ? 'disabled' : ''}>${icon('rotate')}Rebuild all</button>
        <button class="btn" data-sd="kit" data-v="icons" ${running || !k.kit ? 'disabled' : ''}>${icon('camera')}Redraw icons</button>
      </div>
      <p class="note">Drop chains in <b>${esc(k.folder || 'chains')}/&lt;Chain Name&gt;/</b>: the <b>.ydd</b> and every <b>_diff_</b> .ytd texture. One prop is made per texture into <b>${esc(k.out || 'nayzeee-chainprops')}</b>, which restarts by itself.</p>`)}`;
}

/* the key-hint bar: what the keys do on this page; the main action is teal */
function sdKeys() {
  const iconOn = SD.icon && SD.icon.active;
  const ks = iconOn ? [[['DRAG'], 'Orbit'], [['SCROLL'], 'Zoom'], [['ESC'], 'Back']]
    : SD.tab === 'fit' ? [[['CTRL', 'S'], 'Save', true], [['← → ↑ ↓'], 'Move'], [['PG UP', 'PG DN'], 'Fwd / back'], [['Q', 'E'], 'Turn'], [['R', 'F'], 'Tilt'], [['Z', 'C'], 'Lean'], [['SHIFT'], 'x5'], [['ALT'], 'Fine']]
      : [[['DRAG'], 'Orbit'], [['SCROLL'], 'Zoom'], [['ESC'], 'Close']];
  $('#sdKeys').innerHTML = ks.map(([k, l, main]) => keyItem(k, l, main)).join('');
}

/* exact values without stealing focus mid-typing */
function sdValues() {
  const t = SD.d && SD.d.tune;
  if (!t) return;
  $$('[data-val]', $('#sdRight')).forEach((el) => {
    if (document.activeElement === el) return;
    const v = t[el.dataset.val] && t[el.dataset.val][el.dataset.k];
    el.value = el.dataset.val === 'pos' ? n4(v) : n2(v);
  });
}

/* ─────────────── input ─────────────── */
function stepMul(e) { return e && e.shiftKey ? 5 : e && e.altKey ? 0.2 : 1; }
const doMove = (axis, s, e) => post('studio:move', { axis, amount: s * SD.move * stepMul(e) });
const doRot = (axis, s, e) => post('studio:rotate', { axis, deg: s * SD.rot * stepMul(e) });

let repeat = null;
function stopRepeat() { clearTimeout(repeat); clearInterval(repeat); repeat = null; }
sdRoot.addEventListener('mousedown', (e) => {
  const m = e.target.closest('[data-move],[data-rot]');
  if (!m || e.button !== 0) return;
  const fire = () => (m.dataset.move ? doMove(m.dataset.move, +m.dataset.s, e) : doRot(m.dataset.rot, +m.dataset.s, e));
  fire();
  stopRepeat();
  repeat = setTimeout(() => { repeat = setInterval(fire, 70); }, 350);
});
window.addEventListener('mouseup', stopRepeat);

sdRoot.addEventListener('click', (e) => {
  const b = e.target.closest('[data-sd]');
  if (!b || b.disabled) return;
  const v = b.dataset.v;
  switch (b.dataset.sd) {
    case 'close': return post('studio:close');
    case 'pick': return post('studio:select', { key: v });
    case 'variant': return post('studio:variant', { letter: v });
    case 'tab':
      SD.tab = v;
      if (v !== 'icon' && SD.icon && SD.icon.active) post('icon:toggle', { on: false });
      if (v === 'convert') post('studio:kit', { mode: 'status' });
      return sdRight();
    case 'mode': return post('studio:mode', { mode: v });
    case 'preset': return post('studio:preset', { key: v });
    case 'fitAll': return post('studio:fitAll');
    case 'pose': return post('studio:pose', { key: v });
    case 'mstep': SD.move = +v; return sdRight();
    case 'rstep': SD.rot = +v; return sdRight();
    case 'bone': return post('studio:bone', { bone: +v });
    case 'revert': return post('studio:revert');
    case 'default': return post('studio:default');
    case 'cam': return post('studio:cam', { preset: v });
    case 'focus': SD.d.cam.focus = SD.d.cam.focus > 0.5 ? 0 : 1; post('studio:cam', { focus: SD.d.cam.focus > 0.5 }); return sdRight();
    case 'save': return post('studio:save');
    case 'clearFit': return confirmBox({ title: 'Forget the saved fit?', text: `The ${SD.d.mode === 'hold' ? 'hand' : 'neck'} fit for this chain goes back to automatic.`, confirm: 'Forget fit' }).then((y) => y && post('studio:clearFit'));
    case 'copy': return copyConfig();
    case 'look': {
      const vl = {};
      $$('[data-vl]', $('#sdRight')).forEach((el) => { vl[el.dataset.vl] = el.value.trim(); });
      return post('studio:look', { label: $('#lkLabel').value.trim(), price: +$('#lkValue').value || 0, vlabels: vl, forSale: SD.lk.forSale, craftable: SD.lk.craftable });
    }
    case 'lkSale': SD.lk.forSale = !SD.lk.forSale; b.classList.toggle('on', SD.lk.forSale); return;
    case 'lkCraft': SD.lk.craftable = !SD.lk.craftable; b.classList.toggle('on', SD.lk.craftable); return;
    case 'ownerAdd': {
      const list = arr(SD.owners && SD.owners.owners);
      if (list.some((w) => w.license === v)) return;
      list.push({ license: v, name: b.dataset.n });
      SD.owners.owners = list;
      post('studio:setOwners', { owners: list });
      return sdRight();
    }
    case 'ownerManual': {
      let lic = ($('#owLicense').value || '').trim().toLowerCase();
      const name = ($('#owName').value || '').trim() || 'Player';
      if (lic && !lic.startsWith('license:')) lic = 'license:' + lic;
      if (!/^license:[0-9a-f]{8,}$/.test(lic)) { $('#owLicense').focus(); $('#owLicense').closest('.inp').classList.add('bad'); return; }
      const list = arr(SD.owners && SD.owners.owners);
      if (list.some((w) => w.license === lic)) return;
      list.push({ license: lic, name });
      SD.owners.owners = list;
      post('studio:setOwners', { owners: list });
      return sdRight();
    }
    case 'stones': {
      if (SD.owners) SD.owners.stones = v;
      post('studio:setStones', { stones: v });
      return sdRight();
    }
    case 'ownerDel': {
      if (!b.dataset.ok) {
        const w = arr(SD.owners && SD.owners.owners)[+v];
        return confirmBox({ title: 'Remove this owner?', text: `${w ? w.name : 'They'} can no longer buy this chain.`, confirm: 'Remove' }).then((y) => { if (y) { b.dataset.ok = 1; b.click(); } });
      }
      const list = arr(SD.owners && SD.owners.owners);
      list.splice(+v, 1);
      SD.owners.owners = list;
      post('studio:setOwners', { owners: list });
      return sdRight();
    }
    case 'give': return post('studio:give');
    case 'iconOn': return post('icon:toggle', { on: true });
    case 'iconOff': return post('icon:toggle', { on: false });
    case 'chroma': return post('icon:chroma', { color: v });
    case 'angle': return post('icon:orbit', { yaw: +b.dataset.yaw, elev: +b.dataset.elev });
    case 'shoot': return post('icon:capture');
    case 'batch': return post('icon:batch');
    case 'iconCancel': return post('icon:cancel');
    case 'kit':
      if (v === 'prune' && !b.dataset.ok) return confirmBox({ title: 'Remove gone chains?', text: 'Chains with no files left are deleted from the map. Players holding one keep the item, but it can no longer be worn.', confirm: 'Remove' }).then((y) => { if (y) { b.dataset.ok = 1; b.click(); } });
      SD.prog = { i: 0, n: 0, label: '', mode: v }; sdRight(); return post('studio:kit', { mode: v });
  }
});

sdRoot.addEventListener('input', (e) => {
  if (e.target.id === 'sdSearch') { SD.search = e.target.value; sdLeft(); const s = $('#sdSearch'); s.focus(); s.setSelectionRange(s.value.length, s.value.length); }
  if (e.target.id === 'icZoom') post('icon:zoom', { set: +e.target.value });
});
sdRoot.addEventListener('change', (e) => {
  const el = e.target.closest('[data-val]');
  if (!el) return;
  const t = SD.d.tune, kind = el.dataset.val;
  const vals = {};
  $$(`[data-val="${kind}"]`, $('#sdRight')).forEach((x) => { vals[x.dataset.k] = parseFloat(x.value); });
  post(kind === 'pos' ? 'studio:pos' : 'studio:rot', { [kind]: Object.assign({}, t[kind], vals) });
});

function copyConfig() {
  const t = SD.d.tune, f = (o) => `{ x = ${n4(o.x)}, y = ${n4(o.y)}, z = ${n4(o.z)} }`;
  const txt = `${SD.d.mode} = { bone = ${t.bone}, pos = ${f(t.pos)}, rot = ${f(t.rot)} },`;
  const ta = document.createElement('textarea');
  ta.value = txt; document.body.appendChild(ta); ta.select();
  try { document.execCommand('copy'); post('studio:copied'); } catch (err) { /* no clipboard */ }
  ta.remove();
}

/* orbit + zoom on the free area */
const orbit = $('#sdOrbit');
let drag = null;
orbit.addEventListener('mousedown', (e) => { drag = { x: e.clientX, y: e.clientY }; orbit.classList.add('drag'); });
window.addEventListener('mousemove', (e) => {
  if (!drag) return;
  const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
  if (Math.abs(dx) + Math.abs(dy) < 2) return;
  drag = { x: e.clientX, y: e.clientY };
  if (SD.icon && SD.icon.active) post('icon:orbit', { dx, dy });
  else post('studio:cam', { dx, dy });
});
window.addEventListener('mouseup', () => { drag = null; orbit.classList.remove('drag'); });
orbit.addEventListener('wheel', (e) => {
  if (SD.icon && SD.icon.active) post('icon:zoom', { delta: e.deltaY > 0 ? 0.08 : -0.08 });
  else post('studio:cam', { zoom: e.deltaY > 0 ? 0.08 : -0.08 });
}, { passive: true });

/* keyboard */
window.addEventListener('keydown', (e) => {
  if (!SD.on) return;
  const typing = /INPUT|TEXTAREA/.test((document.activeElement || {}).tagName || '');
  if (e.key === 'Escape') {
    if (typing) return document.activeElement.blur();
    if (SD.icon && SD.icon.active) return post('icon:toggle', { on: false });
    return post('studio:close');
  }
  if (typing || SD.tab !== 'fit' || (SD.icon && SD.icon.active)) return;
  if (e.ctrlKey && (e.key === 's' || e.key === 'S')) { e.preventDefault(); return post('studio:save'); }
  const k = e.key.length === 1 ? e.key.toLowerCase() : e.key;
  const map = {
    ArrowLeft: () => doMove('r', -1, e), ArrowRight: () => doMove('r', 1, e),
    ArrowUp: () => doMove('u', 1, e), ArrowDown: () => doMove('u', -1, e),
    PageUp: () => doMove('f', 1, e), PageDown: () => doMove('f', -1, e),
    q: () => doRot('yaw', -1, e), e: () => doRot('yaw', 1, e),
    r: () => doRot('pitch', 1, e), f: () => doRot('pitch', -1, e),
    z: () => doRot('roll', -1, e), c: () => doRot('roll', 1, e),
  };
  if (map[k]) { e.preventDefault(); map[k](); }
});
