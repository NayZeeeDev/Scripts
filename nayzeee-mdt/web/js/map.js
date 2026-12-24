// Pan and zoom map. Markers stay the same size at every zoom level.
class GMap {
    constructor(el, { onPick, style, controls = true } = {}) {
        this.el = el; this.marks = []; this.z = 1; this.cx = .47; this.cy = .74; this.onPick = onPick;
        el.classList.add('gmap');
        el.innerHTML = `<img class="mapimg" alt="" draggable="false"><div class="pins"></div>${controls ? `<div class="mapctl"><button type="button" data-z="1"><i class="fa-solid fa-plus"></i></button><button type="button" data-z="-1"><i class="fa-solid fa-minus"></i></button><button type="button" data-style title="Change map"><i class="fa-solid fa-layer-group"></i></button></div>` : ''}`;
        this.img = $('.mapimg', el); this.pins = $('.pins', el);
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
    draw() {
        const s = this.size();
        if (!s) return;
        this.cx = Math.max(.1, Math.min(.9, this.cx)); this.cy = Math.max(.02, Math.min(.98, this.cy));
        const ox = this.w / 2 - this.cx * s, oy = this.h / 2 - this.cy * s;
        this.img.style.cssText = `width:${s}px;height:${s}px;transform:translate(${ox}px,${oy}px)`;
        this.marks.forEach(m => {
            const [px, py] = GMap.share(m.x, m.y), x = ox + px * s, y = oy + py * s;
            m.el.style.transform = `translate(${x}px,${y}px)`;
            m.el.style.visibility = x < -30 || y < -30 || x > this.w + 30 || y > this.h + 30 ? 'hidden' : '';
        });
    }
    zoomTo(z) { this.z = Math.max(1, Math.min(18, z)); this.draw(); }
    wheel(e) {
        const r = this.el.getBoundingClientRect(), s = this.size(), mx = e.clientX - r.left - this.w / 2, my = e.clientY - r.top - this.h / 2;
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
        const move = ev => { if (Math.hypot(ev.clientX - sx, ev.clientY - sy) > 4) moved = true; this.cx = cx - (ev.clientX - sx) / s; this.cy = cy - (ev.clientY - sy) / s; this.draw(); };
        const up = ev => {
            removeEventListener('pointermove', move); removeEventListener('pointerup', up);
            if (!moved && this.onPick) {
                const r = this.el.getBoundingClientRect(), n = this.size();
                this.onPick(...GMap.world(this.cx + (ev.clientX - r.left - this.w / 2) / n, this.cy + (ev.clientY - r.top - this.h / 2) / n));
            }
        };
        addEventListener('pointermove', move); addEventListener('pointerup', up);
    }
    // list: { x, y, icon, cls, text, tip, click }
    set(list) {
        this.pins.textContent = '';
        this.marks = list.filter(m => Number.isFinite(+m.x) && Number.isFinite(+m.y)).map(m => {
            const el = document.createElement('div');
            el.className = 'pin ' + (m.cls || '');
            el.innerHTML = `<span>${m.icon ? `<i class="fa-solid fa-${m.icon}"></i>` : ''}${m.text ? `<b>${esc(m.text)}</b>` : ''}</span>${m.tip ? `<em>${esc(m.tip)}</em>` : ''}`;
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
const unitPin = (u, own) => ({ x: u.x, y: u.y, text: u.tag || u.callsign || u.short || initials(u.name), cls: `unit ${statusOf(u.status).tone} ${own ? 'you' : ''}`, tip: u.name });
