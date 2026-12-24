// The zone map on the Turf page: pan, zoom, pick a zone, draw or reshape one.
// It is one element that stays alive while the page around it redraws, so the picture never reloads.
function createZoneMap() {
    const NS = 'http://www.w3.org/2000/svg';
    const root = document.createElement('div');
    root.className = 'zmap';
    root.innerHTML = '<img src="img/map.webp" alt="" draggable="false"><svg></svg>';
    const img = root.firstChild, svg = root.lastChild;
    const S = { cal: null, k: 0, x: 0, y: 0, zones: [], sel: null, draw: null, me: null, dealers: [], pins: [], on: {} };   // k = screen px per picture width
    const MAXZ = 40;

    /* game position -> share of the picture -> screen, and back */
    const toScreen = (p) => ({ x: (p.x * S.cal.sx + S.cal.ox) * S.k + S.x, y: (S.cal.oy - p.y * S.cal.sy) * S.k + S.y });
    const toGame = (x, y) => ({ x: Math.round((((x - S.x) / S.k - S.cal.ox) / S.cal.sx) * 10) / 10, y: Math.round(((S.cal.oy - (y - S.y) / S.k) / S.cal.sy) * 10) / 10 });
    const size = () => ({ w: root.clientWidth, h: root.clientHeight });

    function clamp() {
        const { w, h } = size(), min = Math.max(w, h);
        S.k = Math.max(min * 0.8, Math.min(min * MAXZ, S.k));
        const pad = 0.35;
        S.x = Math.min(w * pad, Math.max(w * (1 - pad) - S.k, S.x));
        S.y = Math.min(h * pad, Math.max(h * (1 - pad) - S.k, S.y));
    }
    function zoomAt(f, cx, cy) { const old = S.k; S.k *= f; const { w, h } = size(), min = Math.max(w, h); S.k = Math.max(min * 0.8, Math.min(min * MAXZ, S.k)); f = S.k / old; S.x = cx - (cx - S.x) * f; S.y = cy - (cy - S.y) * f; paint(); }
    function focus(points, room = 3.2, least = 120) {
        const xs = points.map((p) => p.x), ys = points.map((p) => p.y), { w, h } = size();
        const cx = (Math.min(...xs) + Math.max(...xs)) / 2, cy = (Math.min(...ys) + Math.max(...ys)) / 2, span = Math.max(least, (Math.max(...xs) - Math.min(...xs)) * room, (Math.max(...ys) - Math.min(...ys)) * room * (w / h));
        S.k = w / (span * S.cal.sx);
        const min = Math.max(w, h); S.k = Math.max(min * 0.8, Math.min(min * MAXZ, S.k));
        S.x = w / 2 - (cx * S.cal.sx + S.cal.ox) * S.k; S.y = h / 2 - (S.cal.oy - cy * S.cal.sy) * S.k;
        paint();
    }

    /* do two sides of the shape cross? (same test as the server) */
    const left = (a, b, p) => (b.x - a.x) * (p.y - a.y) - (p.x - a.x) * (b.y - a.y);
    function crossed(p) {
        for (let i = 0; i < p.length; i++) for (let j = i + 2; j < p.length; j++) {
            if (i === 0 && j === p.length - 1) continue;
            const a = p[i], b = p[i + 1], c = p[j], d = p[(j + 1) % p.length];
            if (left(a, b, c) * left(a, b, d) < 0 && left(c, d, a) * left(c, d, b) < 0) return true;
        }
        return false;
    }
    const area = (p) => Math.abs(p.reduce((s, a, i) => { const b = p[(i + 1) % p.length]; return s + a.x * b.y - b.x * a.y; }, 0)) / 2;
    const circle = (z, n) => Array.from({ length: n }, (_, i) => ({ x: Math.round((z.x + Math.cos((i / n) * 2 * Math.PI) * z.radius) * 10) / 10, y: Math.round((z.y + Math.sin((i / n) * 2 * Math.PI) * z.radius) * 10) / 10 }));
    const shape = (z) => z.points || circle(z, 48);

    /* ---------- painting ---------- */
    const el = (tag, a, text) => { const e = document.createElementNS(NS, tag); for (const k in a) e.setAttribute(k, a[k]); if (text != null) e.textContent = text; svg.appendChild(e); return e; };
    const path = (pts) => pts.map((p) => { const s = toScreen(p); return `${s.x.toFixed(1)},${s.y.toFixed(1)}`; }).join(' ');
    function paint() {
        if (!S.cal || !root.isConnected || !root.clientWidth) return;
        clamp();
        img.style.width = img.style.height = S.k + 'px';
        img.style.transform = `translate(${S.x}px, ${S.y}px)`;
        svg.textContent = '';
        const u = Math.min(innerWidth / 1920, innerHeight / 1080);
        S.dealers.forEach((d) => { const p = toScreen(d); el('circle', { cx: p.x, cy: p.y, r: 6 * u, class: 'z-dealer' }); if (S.k > 6000 * u) el('text', { x: p.x, y: p.y - 12 * u, class: 'z-dl' }, d.label); });
        const drawn = S.zones.filter((z) => !(S.draw && S.draw.id === z.id));
        drawn.forEach((z) => el('polygon', { points: path(shape(z)), class: `z${z.owner ? ' own' : ''}${z.hotspot ? ' hot' : ''}${S.sel === z.id ? ' sel' : ''}${S.draw ? ' off' : ''}`, 'data-z': z.id }));
        drawn.forEach((z) => { const pts = shape(z).map(toScreen), xs = pts.map((p) => p.x), ys = pts.map((p) => p.y); el('text', { x: (Math.min(...xs) + Math.max(...xs)) / 2, y: (Math.min(...ys) + Math.max(...ys)) / 2 + 4 * u, class: 'z-l' }, z.label); });
        if (S.draw) {
            const p = S.draw.points, bad = crossed(p);
            if (p.length > 1) el(p.length > 2 ? 'polygon' : 'polyline', { points: path(p), class: `z-new${bad ? ' bad' : ''}` });
            if (p.length > 2) p.forEach((a, i) => { const m = toScreen(a), n = toScreen(p[(i + 1) % p.length]); if (Math.hypot(m.x - n.x, m.y - n.y) > 46 * u) el('circle', { cx: (m.x + n.x) / 2, cy: (m.y + n.y) / 2, r: 4.5 * u, class: 'z-mid', 'data-m': i }); });
            p.forEach((a, i) => { const s = toScreen(a); el('circle', { cx: s.x, cy: s.y, r: 7 * u, class: `z-pt${i === p.length - 1 ? ' last' : ''}`, 'data-p': i }); });
        }
        S.pins.forEach((d) => { const p = toScreen(d); el('path', { d: 'M0,0 C-3,-7 -9,-10 -9,-17 A9,9 0 1 1 9,-17 C9,-10 3,-7 0,0 Z', transform: `translate(${p.x},${p.y}) scale(${u})`, class: `z-pin ${d.kind || ''}` }); if (d.label) el('text', { x: p.x, y: p.y - 31 * u, class: 'z-dl' }, d.label); });
        if (S.me) { const p = toScreen(S.me); el('circle', { cx: p.x, cy: p.y, r: 13 * u, class: 'z-me0' }); el('path', { d: 'M0,-9 L6,7 L0,3 L-6,7 Z', transform: `translate(${p.x},${p.y}) rotate(${-(S.me.h || 0)}) scale(${u * 1.1})`, class: 'z-me' }); }
        if (S.on.paint) S.on.paint();
    }

    /* ---------- mouse ---------- */
    let grab = null;
    const at = (e) => { const r = root.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; };
    const changed = () => { paint(); if (S.on.change) S.on.change(); };
    root.addEventListener('pointerdown', (e) => {
        if (e.button !== 0 || e.target.closest('.z-ui')) return;
        const p = at(e), d = e.target.dataset;
        grab = { x: p.x, y: p.y, ox: S.x, oy: S.y, moved: false, z: d.z, pt: null };
        if (S.draw && d.p !== undefined) grab.pt = Number(d.p);
        if (S.draw && d.m !== undefined && S.draw.points.length < 40) { grab.pt = Number(d.m) + 1; S.draw.points.splice(grab.pt, 0, toGame(p.x, p.y)); grab.added = true; }
        root.setPointerCapture(e.pointerId);
    });
    root.addEventListener('pointermove', (e) => {
        if (!grab) return;
        const p = at(e);
        if (!grab.moved && Math.hypot(p.x - grab.x, p.y - grab.y) < 4) return;
        grab.moved = true;
        if (grab.pt !== null) S.draw.points[grab.pt] = toGame(p.x, p.y);
        else { S.x = grab.ox + p.x - grab.x; S.y = grab.oy + p.y - grab.y; root.classList.add('drag'); }
        paint();
    });
    const drop = (e) => {
        if (!grab) return;
        const g = grab; grab = null;
        root.classList.remove('drag');
        if (g.pt !== null) return changed();
        if (g.moved || e.type === 'pointercancel') return;
        if (S.draw) { if (S.draw.points.length < 40) S.draw.points.push(toGame(g.x, g.y)); changed(); } else if (S.on.pick) S.on.pick(g.z || null, toGame(g.x, g.y));
    };
    root.addEventListener('pointerup', drop);
    root.addEventListener('pointercancel', drop);
    root.addEventListener('contextmenu', (e) => { e.preventDefault(); if (S.draw && e.target.dataset.p !== undefined) { S.draw.points.splice(Number(e.target.dataset.p), 1); changed(); } });
    root.addEventListener('wheel', (e) => { if (e.target.closest('.z-ui')) return; e.preventDefault(); const p = at(e); zoomAt(Math.exp(-Math.sign(e.deltaY) * 0.22), p.x, p.y); }, { passive: false });
    window.addEventListener('resize', paint);

    return {
        S, root, paint, focus, crossed, area, circle,
        zoom: (f) => zoomAt(f, size().w / 2, size().h / 2),
        mount(box) {
            box.prepend(root);
            if (!S.k) { const { w, h } = size(); S.k = Math.max(w, h) * 2.4; S.x = w / 2 - S.k * 0.48; S.y = h / 2 - S.k * 0.72; }     // first look: Los Santos
            paint();
        },
    };
}
window.ZoneMap = createZoneMap();       // the drug panel's map; the phone makes its own
