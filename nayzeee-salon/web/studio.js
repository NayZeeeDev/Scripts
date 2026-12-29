'use strict';
// The custom nail designer that opens over the Nail Art Studio machine. Each of the
// ten nails is a document: a background and a list of strokes and stickers. Nothing
// is baked until the player prints, so everything can be undone and edited later.
window.Studio = (() => {
  const A = window.NailArt, host = document.querySelector('#studio');
  const H = 675, WIDE = [585, 450, 450, 450, 383], CELL = [160, 240];   // the shape of each real nail, and its place on the printed sheet
  const NAMES = ['Thumb', 'Index', 'Middle', 'Ring', 'Pinky'], SAVE = 'nayzeee-salon:nails', MAX = { ops: 160, points: 1400 };
  const BLANK = Object.freeze({ back: null, ops: Object.freeze([]) });
  const TOOLS = [
    ['brush', 'Brush', 'M20 3Q12 8 9 13L12 16Q17 13 21 4ZM9 13Q4 13 4 18Q4 20 2 21Q10 23 12 16'],
    ['pen', 'Fine pen', 'M4 20L5 15L16 4L20 8L9 19ZM13 7L17 11'],
    ['eraser', 'Eraser', 'M8 20L3 15Q2 14 3 13L13 3Q14 2 15 3L21 9Q22 10 21 11L12 20ZM8 8L16 16M8 20H21'],
    ['pick', 'Pick a colour from the nail', 'M14 6L18 10M12 8L4 16V20H8L16 12M13 5L16 2Q20 0 22 3Q24 6 21 8L18 11Z'],
    ['sticker', 'Stickers', 'M12 21C-4 11 4 1 10 5Q12 6 12 8Q12 6 14 5C20 1 28 11 12 21Z'],
    ['back', 'Patterns and pictures', 'M3 4H21V20H3ZM3 16L9 10L15 16L17 14L21 18M17 8.5A1 1 0 1 1 15 8.5A1 1 0 1 1 17 8.5'],
  ];
  const DOES = [['undo', 'Undo', 'M8 4L3 9L8 14M3 9H14A6 6 0 0 1 14 21H9'], ['redo', 'Redo', 'M16 4L21 9L16 14M21 9H10A6 6 0 0 0 10 21H15'], ['clear', 'Clear this nail', 'M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12M6 6L18 18']];
  const svg = (d) => `<svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><path d="${d}"/></svg>`;
  const clamp = (n, a, b) => Math.max(a, Math.min(b, Number(n) || 0));
  const isHex = (s) => /^#[a-f0-9]{6}$/i.test(s);

  let saved = load(), docs = [...saved], past = [], future = [], finger = 1, tool = 'sticker', chosen = -1, open = null, note = '';
  let size = { brush: 34, pen: 7, eraser: 44, sticker: 170 }, turn = 0, kind = 'Hearts', key = 'Hearts/0', hsv = [345, 0.62, 0.79], recent = ['#c94f61', '#f6ead9'], hosts = [], pictures = true;
  let screen, live = null, artCache = null, frame = 0;

  // Colour ------------------------------------------------------------------------------
  function toHex([h, s, v]) {
    const f = (n) => { const k = (n + h / 60) % 6; return Math.round(255 * (v - v * s * Math.max(0, Math.min(k, 4 - k, 1)))).toString(16).padStart(2, '0'); };
    return '#' + f(5) + f(3) + f(1);
  }
  function fromHex(x) {
    const [r, g, b] = [1, 3, 5].map((i) => parseInt(x.slice(i, i + 2), 16) / 255), v = Math.max(r, g, b), d = v - Math.min(r, g, b);
    const h = !d ? hsv[0] : v === r ? ((g - b) / d + 6) % 6 * 60 : v === g ? ((b - r) / d + 2) * 60 : ((r - g) / d + 4) * 60;
    return [h, v ? d / v : 0, v];
  }
  const hex = () => toHex(hsv);
  function remember() { recent = [hex(), ...recent.filter((c) => c !== hex())].slice(0, 8); }

  // Documents ----------------------------------------------------------------------------
  function clean(d) {   // what comes back out of storage is checked like anything else
    if (!d || typeof d !== 'object') return BLANK;
    const n = (v) => typeof v === 'number' && Number.isFinite(v);
    const ops = (Array.isArray(d.ops) ? d.ops : []).filter((o) => o && (o.t === 'line' ? n(o.w) && Array.isArray(o.pts) && o.pts.every(n) && (o.rub || isHex(o.c)) : o.t === 'sticker' && A.has(o.k) && isHex(o.c) && [o.x, o.y, o.z, o.r].every(n))).slice(0, MAX.ops);
    const b = d.back, back = b && (b.t === 'pattern' ? A.patterns[b.i] && { t: 'pattern', i: b.i } : b.t === 'picture' && typeof b.url === 'string' && [b.x, b.y, b.z].every(n) && { t: 'picture', url: b.url, x: b.x, y: b.y, z: b.z });
    return { back: back || null, ops };
  }
  function load() { try { const d = JSON.parse(localStorage.getItem(SAVE)); if (Array.isArray(d) && d.length === 10) return d.map(clean); } catch { /* nothing kept, or storage is off */ } return Array(10).fill(BLANK); }
  function keep() { try { localStorage.setItem(SAVE, JSON.stringify(saved)); } catch { /* it still works until the game closes */ } }
  const empty = (d) => !d.back && !d.ops.length;
  const doc = () => docs[finger], wide = (i = finger) => WIDE[i % 5];
  /** Call before a change, once per gesture: that is what one press of Undo takes back. */
  function mark() { past.push([finger, doc()]); if (past.length > 80) past.shift(); future = []; }
  function set(d) { docs[finger] = d; artCache = null; draw(); }
  function step(from, to) {
    const last = from.pop();
    if (!last) return;
    to.push([last[0], docs[last[0]]]);
    [finger, chosen] = [last[0], -1];
    set(last[1]);
    panel(); strip();
  }

  // Drawing ------------------------------------------------------------------------------
  const images = new Map();
  /** A picture once it has loaded. Until then nothing, and everything is redrawn when it arrives. */
  function image(url, cross) {
    let e = images.get(url);
    if (!e) {
      const img = new Image();
      if (cross) img.crossOrigin = 'anonymous';   // without permission from the host the nail could not be printed
      e = { img, ok: false, done: new Promise((r) => { img.onload = () => { e.ok = true; r(true); refresh(); }; img.onerror = () => { images.delete(url); r(false); }; }) };
      images.set(url, e);
      if (images.size > 400) images.delete(images.keys().next().value);
      img.src = url;
    }
    return e;
  }
  const canvas = (w, h) => Object.assign(document.createElement('canvas'), { width: w, height: h });
  function line(g, o, w, from = 0) {
    g.globalCompositeOperation = o.rub ? 'destination-out' : 'source-over';
    g.strokeStyle = g.fillStyle = o.c || '#000';
    g.lineWidth = o.w; g.lineCap = g.lineJoin = 'round';
    const p = o.pts, X = (i) => p[i] + w / 2;
    g.beginPath();
    if (p.length === 2) { g.arc(X(0), p[1], o.w / 2, 0, 7); g.fill(); }
    else {
      const s = Math.max(0, from);
      g.moveTo(X(s), p[s + 1]);
      for (let i = s + 2; i < p.length; i += 2) g.lineTo(X(i), p[i + 1]);
      g.stroke();
    }
    g.globalCompositeOperation = 'source-over';
  }
  function sticker(g, o, w) {
    g.save();
    g.translate(o.x + w / 2, o.y); g.rotate((o.r * Math.PI) / 180);
    const ch = A.letter(o.k);
    if (ch) { g.font = `700 ${o.z}px PlayfairDisplay, Georgia, serif`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillStyle = o.c; g.fillText(ch, 0, o.z * 0.04); }
    else { const e = image(A.sticker(o.k, o.c)); if (e.ok) g.drawImage(e.img, -o.z / 2, -o.z / 2, o.z, o.z); }
    g.restore();
  }
  function backdrop(g, b, w) {
    if (!b) return;
    const e = b.t === 'pattern' ? image(A.pattern(b.i)) : image(b.url, true);
    if (!e.ok) return;
    const s = Math.max(w / e.img.naturalWidth, H / e.img.naturalHeight) * (b.z || 1), [x, y] = [e.img.naturalWidth * s, e.img.naturalHeight * s];
    g.drawImage(e.img, (w - x) / 2 + (b.x || 0), (H - y) / 2 + (b.y || 0), x, y);
  }
  function layer(d, w) {   // paint and stickers only, so that the eraser never eats the background
    const c = canvas(w, H), g = c.getContext('2d');
    for (const o of d.ops) (o.t === 'line' ? line : sticker)(g, o, w);
    return c;
  }
  function draw() { if (open && !frame) frame = requestAnimationFrame(paint); }
  function paint() {
    frame = 0;
    if (!open || !screen) return;
    const w = wide(), g = screen.getContext('2d');
    if (screen.width !== w) { screen.width = w; screen.style.aspectRatio = `${w}/${H}`; }
    artCache ||= layer(doc(), w);
    g.clearRect(0, 0, w, H);
    g.save();
    const tip = new Path2D(); tip.addPath(new Path2D(open.outline), new DOMMatrix([w / 50, 0, 0, H / 90, 0, 0])); g.clip(tip);
    g.fillStyle = open.colour; g.fillRect(0, 0, w, H);
    backdrop(g, doc().back, w);
    g.drawImage(artCache, 0, 0);
    const shine = g.createLinearGradient(0, 0, w, 0);
    [[0, '#360b0b44'], [0.18, '#ffffff0a'], [0.32, '#ffffff38'], [0.5, '#ffffff08'], [0.82, '#340f1610'], [1, '#360b0b4d']].forEach(([a, c]) => shine.addColorStop(a, c));
    g.fillStyle = shine; g.fillRect(0, 0, w, H);
    g.restore();
    g.strokeStyle = '#f3ce9199'; g.lineWidth = 4; g.stroke(tip);
    const o = doc().ops[chosen];
    if (tool === 'sticker' && o?.t === 'sticker') {
      g.save(); g.translate(o.x + w / 2, o.y); g.rotate((o.r * Math.PI) / 180);
      const z = o.z / 2 + 8; g.setLineDash([12, 9]); g.lineWidth = 3;
      g.strokeStyle = '#2b1810'; g.strokeRect(-z, -z, z * 2, z * 2); g.lineDashOffset = 10; g.strokeStyle = '#f3ce91'; g.strokeRect(-z, -z, z * 2, z * 2);
      g.restore();
    }
  }
  let lateId;
  function refresh() { artCache = null; draw(); clearTimeout(lateId); lateId = setTimeout(() => { thumbs.clear(); if (open) strip(); else open_done?.(); }, 60); }

  /** One nail as a transparent picture, for the hand and the finger strip. */
  const thumbs = new Map();
  let open_done = null;
  function thumb(i, set_ = saved) {
    const d = set_[i];
    if (empty(d)) return '';
    let t = thumbs.get(d);
    if (!t) {
      const w = wide(i), full = canvas(w, H), g = full.getContext('2d'), c = canvas(100, 180);
      backdrop(g, d.back, w); g.drawImage(layer(d, w), 0, 0);
      c.getContext('2d').drawImage(full, 0, 0, 100, 180);
      t = c.toDataURL(); thumbs.set(d, t);
    }
    return t;
  }
  /** All ten nails on one sheet, thumb to pinky, left hand above right. */
  async function sheet(colour) {
    await document.fonts?.load('700 60px PlayfairDisplay').catch(() => {});
    const urls = [];
    for (const d of saved) {
      if (d.back) urls.push(d.back.t === 'pattern' ? [A.pattern(d.back.i)] : [d.back.url, true]);
      for (const o of d.ops) if (o.t === 'sticker' && !A.letter(o.k)) urls.push([A.sticker(o.k, o.c)]);
    }
    const loaded = await Promise.all(urls.map(([u, x]) => image(u, x).done));
    if (loaded.includes(false)) throw Error('A picture on your nails could not be opened. Take it off and try again.');
    const out = canvas(CELL[0] * 5, CELL[1] * 2), g = out.getContext('2d');
    g.imageSmoothingQuality = 'high';
    saved.forEach((d, i) => {
      const w = wide(i), c = canvas(w, H), k = c.getContext('2d');
      k.fillStyle = colour; k.fillRect(0, 0, w, H);
      backdrop(k, d.back, w); k.drawImage(layer(d, w), 0, 0);
      g.drawImage(c, (i % 5) * CELL[0], Math.floor(i / 5) * CELL[1], ...CELL);
    });
    const png = out.toDataURL('image/png');   // sharp for drawings; photographs go as JPEG
    const image_ = png.length < 170000 ? png : out.toDataURL('image/jpeg', 0.88);
    return { image: image_, links: [...new Set(saved.map((d) => d.back?.url).filter(Boolean))].slice(0, 10) };
  }

  // Working on the nail --------------------------------------------------------------------
  function at(e) { const r = screen.getBoundingClientRect(); return [((e.clientX - r.left) / r.width - 0.5) * wide(), ((e.clientY - r.top) / r.height) * H]; }
  const round = (n) => Math.round(n * 10) / 10;
  function hit([x, y]) { for (let i = doc().ops.length - 1; i >= 0; i--) { const o = doc().ops[i]; if (o.t === 'sticker' && Math.hypot(o.x - x, o.y - y) < o.z * 0.46) return i; } return -1; }
  function change(i, patch) { set({ ...doc(), ops: doc().ops.map((o, k) => (k === i ? { ...o, ...patch } : o)) }); }
  function full() { if (doc().ops.length < MAX.ops) return false; say('This nail is full. Undo or clear something first.'); return true; }
  function down(e) {
    if (e.button) return;
    screen.setPointerCapture(e.pointerId);
    const p = at(e);
    if (tool === 'pick') {
      const w = wide(), g = canvas(w, H).getContext('2d', { willReadFrequently: true });
      g.fillStyle = open.colour; g.fillRect(0, 0, w, H); backdrop(g, doc().back, w); g.drawImage(layer(doc(), w), 0, 0);
      const [r, b, c] = g.getImageData(clamp(p[0] + w / 2, 0, w - 1), clamp(p[1], 0, H - 1), 1, 1).data;
      hsv = fromHex('#' + [r, b, c].map((v) => v.toString(16).padStart(2, '0')).join('')); remember(); tool = 'brush';
      return build();
    }
    if (tool === 'back') {
      const b = doc().back;
      if (b?.t === 'picture') { mark(); live = { move: true, p, x: b.x, y: b.y }; }
      return;
    }
    if (tool === 'sticker') {
      chosen = hit(p);
      if (chosen < 0) {
        if (full()) return;
        mark(); remember();
        docs[finger] = { ...doc(), ops: [...doc().ops, { t: 'sticker', k: key, c: hex(), x: round(p[0]), y: round(p[1]), z: size.sticker, r: turn }] };
        chosen = doc().ops.length - 1; live = { p, o: doc().ops[chosen], fresh: true };
      } else live = { p, o: doc().ops[chosen] };
      set(doc()); panel(); strip();
      return;
    }
    if (full()) return;
    mark();
    if (tool !== 'eraser') remember();
    live = { o: { t: 'line', c: tool === 'eraser' ? undefined : hex(), rub: tool === 'eraser' || undefined, w: size[tool], pts: p.map(round) } };
    artCache ||= layer(doc(), wide());
    line(artCache.getContext('2d'), live.o, wide()); draw();
  }
  function move(e) {
    ring(e);
    if (!live) return;
    const p = at(e);
    if (live.move) return set({ ...doc(), back: { ...doc().back, x: round(live.x + p[0] - live.p[0]), y: round(live.y + p[1] - live.p[1]) } });
    if (live.p) {
      if (!live.fresh && !live.marked) { if (Math.hypot(p[0] - live.p[0], p[1] - live.p[1]) < 5) return; mark(); live.marked = true; }
      return change(chosen, { x: round(clamp(live.o.x + p[0] - live.p[0], -wide() / 2, wide() / 2)), y: round(clamp(live.o.y + p[1] - live.p[1], 0, H)) });
    }
    const pts = live.o.pts, n = pts.length;
    if (Math.hypot(p[0] - pts[n - 2], p[1] - pts[n - 1]) < 3 || n > MAX.points) return;
    pts.push(...p.map(round));
    line(artCache.getContext('2d'), live.o, wide(), n - 2); draw();
  }
  function up() {
    if (!live) return;
    if (live.o?.t === 'line') docs[finger] = { ...doc(), ops: [...doc().ops, live.o] };
    live = null;
    recents(); strip();
  }
  /** Size and turn act on the chosen sticker, or on the next one when none is chosen. */
  let slide = false;
  function resize(v) {
    if (tool === 'back') {
      const b = doc().back;
      if (b?.t === 'picture') { if (!slide) { mark(); slide = true; } set({ ...doc(), back: { ...b, z: clamp(v / 100, 1, 5) } }); }
      return;
    }
    const s = tool === 'pick' ? 'brush' : tool;
    size[s] = Math.round(clamp(v, ...LIMIT[s]));
    if (tool === 'sticker' && doc().ops[chosen]) { if (!slide) { mark(); slide = true; } change(chosen, { z: size.sticker }); }
  }
  function rotate(v) { turn = Math.round(clamp(v, -180, 180)); if (doc().ops[chosen]) { if (!slide) { mark(); slide = true; } change(chosen, { r: turn }); } }
  const LIMIT = { brush: [12, 120], pen: [2, 12], eraser: [10, 160], sticker: [40, 520] };
  let slideId;
  function wheel(e) {
    e.preventDefault();
    const d = e.deltaY < 0 ? 1 : -1, b = doc().back;
    if (tool === 'back') resize(((b?.z || 1) + d * 0.1) * 100); else resize((size[tool] || 34) * (1 + d * 0.08) + d);
    clearTimeout(slideId); slideId = setTimeout(() => { slide = false; strip(); }, 300);
    const s = host.querySelector('#nsize'); if (s) { s.value = tool === 'back' ? (doc().back?.z || 1) * 100 : size[tool]; labels(); }
    ring(e);
  }
  function ring(e) {   // the size of the brush, under the pointer
    const c = host.querySelector('.ring'), on = ['brush', 'pen', 'eraser'].includes(tool) && e.type !== 'pointerleave';
    c.hidden = !on;
    if (!on) return;
    const r = screen.getBoundingClientRect(), box = screen.parentElement.getBoundingClientRect(), k = screen.offsetHeight / r.height, z = (size[tool] * screen.offsetHeight) / H;
    c.style.cssText = `left:${(e.clientX - box.left) * k}px;top:${(e.clientY - box.top) * k}px;width:${z}px;height:${z}px`;
  }

  // The panel -----------------------------------------------------------------------------------
  const button = (d, label, cls = '', v = '', title = '') => `<button type="button" class="${cls}" data-do="${d}" data-v="${v}"${title ? ` title="${title}" aria-label="${title}"` : ''}>${label}</button>`;
  const slider = (id, name, min, max, v) => `<label class="slide"><span>${name}</span><input type="range" id="${id}" min="${min}" max="${max}" value="${v}"><b></b></label>`;
  function build() {
    host.innerHTML = `<section class="frame designer"><header class="row"><div><h1>Custom design</h1><p id="nwhere"></p></div><div class="row">${button('cancel', svg('M6 6L18 18M6 18L18 6') + 'Cancel')}${button('done', 'Done', 'primary')}</div></header>
 <div class="bench"><nav>${TOOLS.map(([id, name, d]) => button('tool', svg(d), 'tool' + (tool === id ? ' on' : ''), id, name)).join('')}<hr>${DOES.map(([id, name, d]) => button(id, svg(d), 'tool', '', name)).join('')}</nav>
 <div class="board"><canvas width="${wide()}" height="${H}"></canvas><i class="ring" hidden></i></div><div class="panel"></div></div>
 <footer><div class="fingers"></div></footer><p class="said" role="status"></p></section>`;
    screen = host.querySelector('canvas');
    screen.addEventListener('pointerdown', down); screen.addEventListener('pointermove', move); screen.addEventListener('pointerleave', ring);
    for (const t of ['pointerup', 'pointercancel']) screen.addEventListener(t, up);
    screen.addEventListener('wheel', wheel, { passive: false });
    screen.style.aspectRatio = `${wide()}/${H}`;
    panel(); strip(); draw();
  }
  function panel() {
    const o = doc().ops[chosen], b = doc().back, box = host.querySelector('.panel');
    if (!box) return;
    if (o?.t === 'sticker') { size.sticker = o.z; turn = o.r; }
    let h = '';
    if (tool === 'sticker') {
      h = `<div class="kinds">${Object.keys(A.stickers).map((k) => button('kind', k, k === kind ? 'on' : '', k)).join('')}</div>
 <div class="grid">${A.stickers[kind].map((_, i) => { const k = `${kind}/${i}`, ch = A.letter(k); return button('sticker', ch ? `<b>${ch === '&' ? '&amp;' : ch}</b>` : '<img alt="">', k === key ? 'on' : '', k, `${kind} ${ch === '&' ? 'and' : ch || i + 1}`); }).join('')}</div>
 ${slider('nsize', 'Size', ...LIMIT.sticker, size.sticker)}${slider('nturn', 'Turn', -180, 180, turn)}
 <p class="tip2">${o ? `Drag to move it. ${button('remove', 'Remove sticker', 'link')}` : 'Click the nail to place it'}</p>`;
    } else if (tool === 'back') {
      h = `<h3>Patterns</h3><div class="grid pats">${button('plain', '<i></i>', !b ? 'on' : '', '', 'Polish only')}${A.patterns.map((n, i) => button('pattern', `<img alt="" src="${A.pattern(i)}">`, b?.t === 'pattern' && b.i === i ? 'on' : '', i, n)).join('')}</div>
 ${pictures ? `<h3>Your own picture</h3><div class="row link"><input id="nurl" type="text" maxlength="300" spellcheck="false" placeholder="Paste a direct link to a picture">${button('picture', 'Use')}</div>
 ${b?.t === 'picture' ? slider('nsize', 'Zoom', 100, 500, b.z * 100) : ''}<p class="tip2">${b?.t === 'picture' ? 'Drag the picture to move it' : 'Works with ' + hosts.join(', ')}</p>` : ''}`;
    } else h = `<h3>${TOOLS.find(([id]) => id === tool)[1]}</h3>${tool === 'pick' ? '<p class="tip2">Click the nail to pick up its colour</p>' : slider('nsize', 'Size', ...LIMIT[tool], size[tool])}${tool === 'eraser' ? '<p class="tip2">Rubs out paint and stickers. The background stays</p>' : ''}`;
    if (tool !== 'back' && tool !== 'eraser') h += `<div class="row colourHead"><h3>Colour</h3><input id="nhex" type="text" maxlength="7" spellcheck="false" aria-label="Colour code"></div>
 <div class="sv"><i></i></div><input type="range" id="nhue" class="hue" min="0" max="359" aria-label="Hue"><h3>Recent</h3><div class="recent"></div>`;
    box.innerHTML = h;
    colours(); recents(); labels();
  }
  function colours() {
    const sv = host.querySelector('.sv'), c = hex();
    host.querySelectorAll('.grid [data-do=sticker]').forEach((e) => { const img = e.querySelector('img'); if (img) { const u = A.sticker(e.dataset.v, c); if (img.getAttribute('src') !== u) img.src = u; } else e.style.color = c; });
    if (!sv) return;
    sv.style.setProperty('--hue', toHex([hsv[0], 1, 1]));
    sv.firstChild.style.cssText = `left:${hsv[1] * 100}%;top:${(1 - hsv[2]) * 100}%;background:${c}`;
    host.querySelector('#nhue').value = hsv[0];
    const t = host.querySelector('#nhex'); if (document.activeElement !== t) t.value = c.toUpperCase();
  }
  /** A new colour also recolours the chosen sticker. */
  function pickColour(v, final) {
    hsv = v; colours();
    const o = doc().ops[chosen];
    if (tool === 'sticker' && o && A.tinted(o.k)) { if (!slide) { mark(); slide = true; } change(chosen, { c: hex() }); }
    if (final) { slide = false; remember(); recents(); strip(); }
  }
  function recents() { const r = host.querySelector('.recent'); if (r) r.innerHTML = recent.map((c) => button('recent', '', '', c, c)).join(''); r?.querySelectorAll('button').forEach((e) => (e.style.background = e.dataset.v)); }
  function labels() { for (const [id, unit] of [['nsize', tool === 'back' ? '%' : ''], ['nturn', '°']]) { const e = host.querySelector('#' + id); if (e) e.nextElementSibling.textContent = Math.round(e.value) + unit; } }
  function strip() {
    const f = host.querySelector('.fingers');
    if (!f) return;
    host.querySelector('#nwhere').textContent = `${finger < 5 ? 'Left' : 'Right'} hand · ${NAMES[finger % 5]}`;
    host.querySelector('[data-do=undo]').disabled = !past.length; host.querySelector('[data-do=redo]').disabled = !future.length;
    const hand = (h) => `<div class="handful"><small>${h ? 'Right' : 'Left'} hand</small>${NAMES.map((n, i) => button('finger', open.nail(thumb(h * 5 + i, docs)) + `<span>${n}</span>`, h * 5 + i === finger ? 'on' : '', h * 5 + i)).join('')}</div>`;
    f.innerHTML = hand(0) + hand(1) + `<div class="copies">${button('copyHand', 'Copy to other hand')}${button('copyAll', 'Copy to all nails')}</div>`;
  }
  let sayId;
  function say(t) { const e = host.querySelector('.said'); if (!e) return; e.textContent = t; e.classList.add('show'); clearTimeout(sayId); sayId = setTimeout(() => e.classList.remove('show'), 3600); }
  async function picture() {
    const v = host.querySelector('#nurl').value.trim(); let u;
    try { u = new URL(v); } catch { return say('Paste the full link to the picture, starting with https.'); }
    if (u.protocol !== 'https:' || !hosts.includes(u.hostname)) return say(`Pictures can come from ${hosts.join(', ')}.`);
    const i = finger, me = open;
    say('Opening the picture…');
    const ok = await image(u.href, true).done;
    if (open !== me || finger !== i) return;
    if (!ok) return say('That link did not open. It has to be a direct link to a picture.');
    mark(); set({ ...doc(), back: { t: 'picture', url: u.href, x: 0, y: 0, z: 1 } }); panel(); strip(); say('Drag the picture to move it, scroll to zoom.');
  }
  function others(list) {   // one Undo takes a whole copy back
    const d = doc();
    const jobs = list.filter((i) => docs[i] !== d);
    if (!jobs.length) return;
    past.push(['all', [...docs]]); future = [];
    for (const i of jobs) docs[i] = d;
    strip();
  }
  const go = {
    cancel: () => close(false), done: () => close(true),
    tool: (v) => { tool = v; if (v !== 'sticker') chosen = -1; build(); },
    undo: () => back(past, future), redo: () => back(future, past),
    clear: () => { if (empty(doc())) return; mark(); chosen = -1; set(BLANK); panel(); strip(); },
    kind: (v) => { kind = v; panel(); }, sticker: (v) => { key = v; chosen = -1; panel(); draw(); },
    remove: () => { if (!doc().ops[chosen]) return; mark(); const i = chosen; chosen = -1; set({ ...doc(), ops: doc().ops.filter((_, k) => k !== i) }); panel(); strip(); },
    recent: (v) => { pickColour(fromHex(v), true); },
    plain: () => { if (!doc().back) return; mark(); set({ ...doc(), back: null }); panel(); strip(); },
    pattern: (v) => { mark(); set({ ...doc(), back: { t: 'pattern', i: Number(v) } }); panel(); strip(); },
    picture,
    finger: (v) => { finger = Number(v); chosen = -1; artCache = null; panel(); strip(); draw(); },
    copyHand: () => others([(finger + 5) % 10]), copyAll: () => others([...Array(10).keys()]),
  };
  function back(from, to) {
    if (from.at(-1)?.[0] !== 'all') return step(from, to);
    to.push(['all', docs]); docs = from.pop()[1]; chosen = -1; artCache = null; panel(); strip(); draw();
  }
  host.addEventListener('click', (e) => { const b = e.target.closest('button[data-do]'); if (b && open) go[b.dataset.do]?.(b.dataset.v); });
  host.addEventListener('input', ({ target: t }) => {
    if (t.id === 'nsize') resize(t.value);
    if (t.id === 'nturn') rotate(t.value);
    if (t.id === 'nhue') pickColour([Number(t.value), hsv[1], hsv[2]]);
    if (t.id === 'nhex' && isHex(t.value)) pickColour(fromHex(t.value));
    labels();
  });
  host.addEventListener('change', ({ target: t }) => { slide = false; if (t.id === 'nhue' || t.id === 'nhex') { remember(); recents(); colours(); } strip(); });
  let square = false;
  const shade = (e) => { const r = host.querySelector('.sv').getBoundingClientRect(); pickColour([hsv[0], clamp((e.clientX - r.left) / r.width, 0, 1), 1 - clamp((e.clientY - r.top) / r.height, 0, 1)]); };
  host.addEventListener('pointerdown', (e) => { if (e.target.closest('.sv')) { square = true; shade(e); } });
  window.addEventListener('pointermove', (e) => { if (square && open) shade(e); });
  window.addEventListener('pointerup', () => { if (square && open) { square = false; pickColour(hsv, true); } });
  window.addEventListener('keydown', (e) => {
    if (!open) return;
    e.stopImmediatePropagation();   // Escape closes the designer, not the machine behind it
    const typing = e.target.matches?.('input[type=text]');
    if (e.key === 'Escape') { e.preventDefault(); close(false); }
    else if (e.key === 'Enter' && e.target.id === 'nurl') picture();
    else if (!typing && (e.key === 'Delete' || e.key === 'Backspace')) go.remove();
    else if (!typing && e.ctrlKey && e.key.toLowerCase() === 'z') (e.shiftKey ? go.redo : go.undo)();
    else if (!typing && e.ctrlKey && e.key.toLowerCase() === 'y') go.redo();
  }, true);
  window.addEventListener('message', ({ data: m }) => { if (open && m && (m.action === 'close' || m.action === 'open')) close(false, true); });

  function close(ok, quiet) {
    if (!open) return;
    const me = open;
    if (ok) { saved = [...docs]; keep(); }
    [open, live, screen, square, slide] = [null, null, null, false, false];
    host.innerHTML = ''; host.classList.remove('show');
    if (!quiet) me.closed(ok);
  }
  return {
    /** o = { outline, colour, nail(picture) -> markup, hosts, pictures, closed(saved) } */
    open(o) {
      open = o; open_done = o.late; hosts = o.hosts; pictures = o.pictures;
      docs = [...saved]; past = []; future = []; chosen = -1; artCache = null;
      host.classList.add('show'); build();
    },
    any: () => saved.some((d) => !empty(d)),
    thumb: (i) => thumb(i), sheet,
  };
})();
