// Pan and zoom map. Markers stay the same size at every zoom level.
class GMap {
    constructor(el, { onPick, style, controls = true } = {}) {
        this.el = el; this.marks = []; this.pad = 0; this.zones = []; this.lines = []; this.heat = null; this.z = 1; this.cx = .47; this.cy = .74; this.onPick = onPick;
        el.classList.add('gmap');
        el.innerHTML = `<img class="mapimg" alt="" draggable="false"><div class="shade"></div><canvas class="heat"></canvas><svg class="geo"></svg><div class="pins"></div>${controls ? `<div class="mapctl"><button type="button" data-z="1"><i class="fa-solid fa-plus"></i></button><button type="button" data-z="-1"><i class="fa-solid fa-minus"></i></button><button type="button" data-style title="Change map"><i class="fa-solid fa-layer-group"></i></button></div>` : ''}`;
        this.img = $('.mapimg', el); this.pins = $('.pins', el); this.svg = $('.geo', el); this.cv = $('.heat', el);
        this.setStyle(style || GMap.style || S.cfg.map.default);
        this.zoomTo(6);
        el.addEventListener('wheel', e => { e.preventDefault(); this.wheel(e); }, { passive: false });
        el.addEventListener('pointerdown', e => this.down(e));
        this.ro = new ResizeObserver(() => this.draw());
        this.ro.observe(el);
    }
    setStyle(id) {
        const s = S.cfg.map.styles.find(x => x.id === id) || S.cfg.map.styles[0];
        this.style = GMap.style = s.id; this.img.src = s.file;
    }
    size() { this.w = this.el.clientWidth; this.h = this.el.clientHeight; return Math.max(this.w, this.h) * this.z; }
    // the picture is size() pixels wide; cx/cy is the share of the picture in the middle of the view
    static share(x, y) { const m = S.cfg.map; return [x * m.sx + m.ox, m.oy - y * m.sy]; }
    static world(px, py) { const m = S.cfg.map; return [(px - m.ox) / m.sx, (m.oy - py) / m.sy]; }
    // pad = pixels on the right that a sheet covers, the map centres in what is left
    mid() { return (this.w - this.pad) / 2; }
    fit(pts) {
        pts = pts.filter(p => p.x || p.y); if (!pts.length) return;
        const l = pts.map(p => GMap.share(+p.x, +p.y)), xs = l.map(p => p[0]), ys = l.map(p => p[1]), a = Math.min(...xs), b = Math.max(...xs), c = Math.min(...ys), d = Math.max(...ys), m = Math.max(this.w, this.h);
        this.cx = (a + b) / 2; this.cy = (c + d) / 2;
        this.z = Math.max(1.4, Math.min(12, Math.min((this.w - this.pad) * .72 / m / Math.max(b - a, .001), this.h * .5 / m / Math.max(d - c, .001)))); this.draw();
    }
    // zones as circles, routes as lines, both in world coordinates
    geo(ox, oy, s) {
        const p = (x, y) => { const [a, b] = GMap.share(x, y); return [(ox + a * s).toFixed(1), (oy + b * s).toFixed(1)]; }, k = S.cfg.map.sx * s, list = this.ghost ? [...this.zones, this.ghost] : this.zones;
        this.svg.innerHTML = list.map(z => { const [x, y] = p(z.x, z.y), q = Math.max(6, z.r * k); return `<circle class="${z.tone}" cx="${x}" cy="${y}" r="${q.toFixed(1)}"/>${z.label ? `<text class="${z.tone}" x="${x}" y="${(y - q - 7).toFixed(1)}">${esc(z.label)}</text>` : ''}`; }).join('')
            + this.lines.map(l => `<polyline class="under" points="${l.pts.map(t => p(t[0], t[1]).join()).join(' ')}"/><polyline class="${l.cls || ''}" points="${l.pts.map(t => p(t[0], t[1]).join()).join(' ')}"/>`).join('');
    }
    warm(ox, oy, s) {
        const c = this.cv; if (!this.heat) { if (c.width) c.width = c.height = 0; return; }
        c.width = this.w; c.height = this.h; const g = c.getContext('2d'), q = Math.max(26, S.cfg.map.sx * s * 260);
        if (!GMap.blob) { const b = GMap.blob = document.createElement('canvas'); b.width = b.height = 64; const t = b.getContext('2d'), f = t.createRadialGradient(32, 32, 0, 32, 32, 32); f.addColorStop(0, 'rgba(240,180,60,.5)'); f.addColorStop(1, 'rgba(240,180,60,0)'); t.fillStyle = f; t.fillRect(0, 0, 64, 64); }
        this.heat.forEach(([x, y, w]) => { const [a, b] = GMap.share(x, y); g.globalAlpha = w > 1 ? .9 : .5; g.drawImage(GMap.blob, ox + a * s - q, oy + b * s - q, q * 2, q * 2); });
    }
    draw() {
        const s = this.size();
        if (!s) return;
        this.cx = Math.max(.1, Math.min(.9, this.cx)); this.cy = Math.max(.02, Math.min(.98, this.cy));
        const ox = this.mid() - this.cx * s, oy = this.h / 2 - this.cy * s;
        this.img.style.cssText = `width:${s}px;height:${s}px;transform:translate(${ox}px,${oy}px)`;
        this.geo(ox, oy, s); this.warm(ox, oy, s);
        this.marks.forEach(m => {
            const [px, py] = GMap.share(m.x, m.y), x = ox + px * s, y = oy + py * s;
            m.el.style.transform = `translate(${x}px,${y}px)`;
            m.el.style.visibility = x < -30 || y < -30 || x > this.w + 30 || y > this.h + 30 ? 'hidden' : '';
        });
    }
    zoomTo(z) { this.z = Math.max(1, Math.min(18, z)); this.draw(); }
    wheel(e) {
        this.touched = true;
        const r = this.el.getBoundingClientRect(), s = this.size(), mx = e.clientX - r.left - this.mid(), my = e.clientY - r.top - this.h / 2;
        const px = this.cx + mx / s, py = this.cy + my / s;
        this.z = Math.max(1, Math.min(18, this.z * (e.deltaY < 0 ? 1.25 : .8)));
        const n = this.size();
        this.cx = px - mx / n; this.cy = py - my / n;
        this.draw();
    }
    down(e) {
        const c = e.target.closest('.mapctl button');
        if (c) {
            if (c.dataset.z) this.zoomTo(this.z * (c.dataset.z > 0 ? 1.5 : .67));
            else { const l = S.cfg.map.styles, i = l.findIndex(s => s.id === this.style); this.setStyle(l[(i + 1) % l.length].id); Prefs.set('map', this.style); }
            return;
        }
        if (e.target.closest('.pin')) return;
        const sx = e.clientX, sy = e.clientY, cx = this.cx, cy = this.cy, s = this.size();
        let moved = false;
        const move = ev => { if (Math.hypot(ev.clientX - sx, ev.clientY - sy) > 4) moved = this.touched = true; this.cx = cx - (ev.clientX - sx) / s; this.cy = cy - (ev.clientY - sy) / s; this.draw(); };
        const up = ev => {
            removeEventListener('pointermove', move); removeEventListener('pointerup', up);
            if (!moved && this.onPick) {
                this.onPick(...this.at(ev));
            }
        };
        addEventListener('pointermove', move); addEventListener('pointerup', up);
    }
    at(e) { const r = this.el.getBoundingClientRect(), n = this.size(); return GMap.world(this.cx + (e.clientX - r.left - this.mid()) / n, this.cy + (e.clientY - r.top - this.h / 2) / n); }
    // list: { x, y, icon, cls, text, tip, click }
    set(list) {
        this.pins.textContent = '';
        this.marks = list.filter(m => Number.isFinite(+m.x) && Number.isFinite(+m.y)).map(m => {
            const el = document.createElement('div');
            el.className = 'pin ' + (m.cls || '');
            el.innerHTML = `${m.dir !== undefined ? `<s style="transform:rotate(${-m.dir}deg)"></s>` : ''}<span>${m.icon ? `<i class="fa-solid fa-${m.icon}"></i>` : ''}${m.text ? `<b>${esc(m.text)}</b>` : ''}</span>${m.tip ? `<em>${esc(m.tip)}</em>` : ''}`;
            if (m.click) el.onclick = m.click;
            this.pins.appendChild(el);
            return { x: +m.x, y: +m.y, el };
        });
        this.draw();
    }
    go(x, y, z) { [this.cx, this.cy] = GMap.share(+x, +y); this.z = z || Math.max(this.z, 8); this.draw(); }
    destroy() { this.ro.disconnect(); }
}
const callPin = (c, on, click) => ({ x: c.x, y: c.y, icon: c.panic ? 'triangle-exclamation' : c.service === 'ems' ? 'kit-medical' : 'phone', cls: `call p${c.priority} ${on ? 'on' : ''}`, tip: c.title, click });
const unitPin = (u, own) => ({ x: u.x, y: u.y, text: u.tag || u.callsign || u.short || initials(u.name), cls: `unit ${statusOf(u.status).tone} ${own ? 'you' : ''}`, tip: u.name, dir: u.h });
