// /drugpanel. Every page is a function that returns HTML; clicks go through ACT, changed inputs through CHG.
// The server checks permission, validates and saves. Settings save the moment they change.
(() => {
    const A = { open: false, data: null, tab: 'overview', player: null, dealer: null, view: {}, drafts: {}, modal: null, timer: null, ui: {} };
    const resetUi = () => { A.ui = { who: 'online', q: '', sort: 'street', days: 14, src: 'all', bags: 'all', iq: '', ikind: 'all', sq: '', changed: false, turf: 'map', zsel: null, log: 'payouts', lq: '', lkind: '', found: null,
        sim: { dealer: '', item: '', qty: 4, quality: 100, tier: 1, bag: 0, heat: 20, wit: 3, drug: '', level: 0, sheat: 20, swit: 3, turf: false, sq: 100 } }; };

    /* ---------- helpers ---------- */
    const money = (n) => (n < 0 ? '-$' : '$') + Math.abs(Math.floor(Number(n) || 0)).toLocaleString('en-US');
    const num = (n) => (Number(n) || 0).toLocaleString('en-US');
    const pct = (n, d = 0) => `${(n * 100).toFixed(d).replace(/\.0+$/, '')}%`;
    const span = (s) => { s = Math.max(0, Math.floor(s)); return s >= 3600 ? `${Math.floor(s / 3600)}h ${Math.floor((s % 3600) / 60)}m` : s >= 60 ? `${Math.floor(s / 60)}m ${String(s % 60).padStart(2, '0')}s` : `${s}s`; };
    const when = (t) => new Date(t * 1000).toLocaleString('en-US', { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' });
    const call = (fn, ...args) => post('adminCall', { fn, args }).then((r) => r || { ok: false });
    const say = (message, bad) => toast({ type: bad ? 'error' : 'success', message, duration: 2600 });
    const KIND = { sale: 'Dealer sales', drop: 'Drops', pickup: 'Driver pickups', bonus: 'Order bonuses', launder: 'Laundering', street: 'Street', turf: 'Turf collected' };
    const fa = (i) => `<i class="fa-solid fa-${i}"></i>`;
    const attr = (act, args) => ` data-act="${act}" data-args="${esc(JSON.stringify(args || []))}"`;
    const btn = (label, act, args, cls = '', icon = '') => `<button class="btn ${cls}"${attr(act, args)}>${icon ? fa(icon) : ''}${label ? esc(label) : ''}</button>`;
    const chip = (t, c = '') => `<span class="chip ${c}">${esc(t)}</span>`;
    const tile = (label, value, sub = '', cls = '', meter) => `<div class="tile ${cls}"><span>${esc(label)}</span><b>${value}</b>${sub ? `<small>${sub}</small>` : ''}${meter != null ? `<div class="meter${cls === 'warn' ? ' amber' : ''}"><i style="width:${Math.max(0, Math.min(100, meter))}%"></i></div>` : ''}</div>`;
    const card = (title, body, extra = '') => `<section class="card"><header><h3>${esc(title)}</h3>${extra}</header>${body}</section>`;
    const empty = (icon, t) => `<div class="empty">${fa(icon)}<span>${esc(t)}</span></div>`;
    const line = (l, v) => `<div class="ln"><span>${l}</span><b>${v}</b></div>`;
    const table = (heads, rows) => `<table><thead><tr>${heads.map((h) => (h[0] === '>' ? `<th class="r">${esc(h.slice(1))}</th>` : `<th>${esc(h)}</th>`)).join('')}</tr></thead><tbody>${rows.join('')}</tbody></table>`;
    const seg = (act, list, cur, cls = '') => `<div class="seg ${cls}">${list.map(([v, l]) => `<button class="${v === cur ? 'on' : ''}"${attr(act, [v])}>${esc(l)}</button>`).join('')}</div>`;
    const opts = (list, cur) => list.map(([v, l]) => `<option value="${esc(v)}"${String(v) === String(cur) ? ' selected' : ''}>${esc(l)}</option>`).join('');
    const intro = (t) => `<p class="intro">${t}</p>`;
    const heat = (h, max = 100) => `<div class="heat"><div class="meter${h >= max * 0.6 ? ' amber' : ''}"><i style="width:${Math.min(100, (h / max) * 100)}%"></i></div><b>${h}</b></div>`;
    const bars = (rows) => { const max = Math.max(1, ...rows.map((r) => r[1])); return `<div class="bars">${rows.map(([l, v, t]) => `<div class="bar" title="${esc(t || '')}"><span>${esc(l)}</span><div><i style="width:${(v / max) * 100}%"></i></div><b>${money(v)}</b></div>`).join('')}</div>`; };
    const pic = (src, name) => `<div class="pic">${PREVIEW ? fa('box') : `<img src="${esc(src || `nui://ox_inventory/web/images/${name}.png`)}" onerror="this.parentNode.innerHTML='<i class=&quot;fa-solid fa-box&quot;></i>'">`}</div>`;
    const cat = (id) => (A.data.categories[id] || {}).label || id;
    const plot = (cols, axis) => {
        const max = Math.max(1, ...cols.map((c) => c.v));
        return `<div class="chart"><div class="plot"><span class="ymax">${money(max)}</span>${cols.map((c) => `<div class="cx"><i style="height:${c.v ? Math.max(1.5, (c.v / max) * 92) : 0}%"></i><div class="tip"><b>${money(c.v)}</b>${esc(c.l)} · ${num(c.n)} payouts</div></div>`).join('')}</div><div class="axis">${axis.map((x) => `<span>${esc(x)}</span>`).join('')}</div></div>`;
    };
    const groups = () => A.data.schema || [];
    const eachField = (fn) => groups().forEach((g) => g.sections.forEach((s) => s.fields.forEach((f) => fn(f, s, g))));
    const field = (path) => { let hit; eachField((f) => { if (f.path === path) hit = f; }); return hit; };
    const hint = (path) => HINTS.find((h) => h[0].test(path)) || [];

    /* ---------- pages ---------- */
    const PAGES = {
        overview: { g: 'Live', l: 'Overview', i: 'gauge-high', body: overview },
        analytics: { g: 'Live', l: 'Analytics', i: 'chart-column', fn: () => ['analytics', A.ui.days], body: analytics },
        players: { g: 'Live', l: 'Players', i: 'users', body: players },
        police: { g: 'Live', l: 'Police & Heat', i: 'shield-halved', fn: () => ['police'], body: police },
        dealers: { g: 'Dealers', l: 'Dealers', i: 'user-secret', body: dealers },
        orders: { g: 'Dealers', l: 'Orders', i: 'clipboard-list', fn: () => ['orders'], body: orders },
        fronts: { g: 'Dealers', l: 'Fronts', i: 'hand-holding-dollar', fn: () => ['fronts'], body: fronts },
        drops: { g: 'Dealers', l: 'Dead Drops', i: 'location-dot', fn: () => ['drops'], body: drops },
        payouts: { g: 'Dealers', l: 'Payouts', i: 'money-bill-transfer', fn: () => ['payouts'], body: payouts },
        bags: { g: 'World', l: 'Stash Bags', i: 'sack-dollar', fn: () => ['bags'], body: bags },
        items: { g: 'World', l: 'Items', i: 'cannabis', fn: () => ['items'], body: items },
        turf: { g: 'World', l: 'Turf', i: 'flag', fn: () => ['zones'], body: turf },
        events: { g: 'World', l: 'Events & Switches', i: 'bolt', body: events },
        sim: { g: 'Tools', l: 'Deal Simulator', i: 'calculator', fn: () => ['sim'], body: sim },
        logs: { g: 'Tools', l: 'Logs', i: 'clock-rotate-left', fn: () => ['logs'], body: logs },
        changes: { g: 'Tools', l: 'Changes & Backup', i: 'floppy-disk', fn: () => ['changes'], body: changes },
        health: { g: 'Tools', l: 'Health Check', i: 'stethoscope', fn: () => ['health'], body: health },
    };
    const SET_ICON = { dealers: 'user-tie', economy: 'coins', progression: 'ranking-star', heat: 'fire', street: 'road', crime: 'skull', gear: 'mobile-screen' };
    const SET_ABOUT = {
        dealers: 'Rates, cooldowns, risk, credit and laundering for every dealer.', economy: 'How fast dealers pay, how prices move, drug quality, dye packs and bag space.',
        progression: 'Street levels, stash bag levels, reputation and dealer orders.', heat: 'How players and dealers get hot, and how often somebody calls the police.',
        street: '/selldrug: buyers, refusals, fights, robberies and the XP bar.', crime: 'Territory cuts, dealer credit and dead drops.', gear: 'Dropped bags, brick skimming, the burner phone and dealer voices.',
    };
    const settingsGroup = (tab) => groups().find((g) => 'g:' + g.id === tab);

    /* ---------- sidebar + header ---------- */
    function side() {
        const o = A.data.overview, list = Object.entries(PAGES).map(([id, p]) => ({ id, ...p }));
        groups().filter((g) => g.id !== 'access').forEach((g) => list.push({ id: 'g:' + g.id, g: 'Settings', l: g.label, i: SET_ICON[g.id] || 'gear' }));
        const changed = {}; let all = 0;
        eachField((f, s, g) => { if (f.overridden) { changed[g.id] = (changed[g.id] || 0) + 1; all++; } });
        const off = A.data.dealers.filter((d) => d.offline > 0).length;
        const badge = { players: [A.data.players.length], dealers: off && [off, 'amber'], orders: o.requests && [o.requests], fronts: o.fronts.n && [o.fronts.n, o.late ? 'amber' : ''], drops: o.drops && [o.drops, o.tipped ? 'amber' : ''],
            payouts: o.pending.n && [o.pending.n], bags: [o.bags.carried + o.bags.trunks + o.bags.world + o.bags.garage], events: o.event && ['On', 'teal'] };
        let last = '', html = '';
        list.forEach((p) => {
            if (p.g !== last) { html += `<div class="ad-group">${p.g}<i>${list.filter((x) => x.g === p.g).length}</i></div>`; last = p.g; }
            const b = p.id.startsWith('g:') ? changed[p.id.slice(2)] && [changed[p.id.slice(2)], 'teal'] : badge[p.id];
            html += `<button class="ad-tab${A.tab === p.id ? ' on' : ''}"${attr('tab', [p.id])}>${fa(p.i)}<span>${esc(p.l)}</span>${b ? `<b class="${b[1] || ''}">${b[0]}</b>` : ''}</button>`;
        });
        const box = $('adTabs'), top = box.scrollTop;
        box.innerHTML = html;
        box.scrollTop = top;
        const m = A.data.meta || {};
        $('adVersion').textContent = `v${m.version || '1.0.0'}`;
        $('adInfo').innerHTML = [[`${o.players} online`, 'green'], [`${o.police} police`, 'blue'], [m.framework], [`Dispatch: ${m.dispatch}`], [m.turf === 'op-crime' ? 'Turf: OP Gangs' : 'Turf: built-in']].map((c) => chip(c[0] || '-', c[1])).join('');
        const p = PAGES[A.tab], g = settingsGroup(A.tab);
        $('adH1').textContent = A.tab === 'players' && A.player ? A.player.name : A.tab === 'dealers' && A.dealer ? dealerOf(A.dealer).label : p ? p.l : g ? g.label : '';
        const editing = ['items', 'turf'].includes(A.tab);
        $('adHints').innerHTML = `${editing ? `<span><i class="key main">Ctrl</i><i class="key main">S</i><em>${drawing() ? 'Save zone' : 'Save edits'}</em></span>` : ''}<span><i class="key${editing ? '' : ' main'}">Ctrl</i><i class="key${editing ? '' : ' main'}">K</i><em>Find</em></span><span><i class="key">R</i><em>Refresh</em></span><span><i class="key">R Shift</i><em>Hide</em></span><span><i class="key">ESC</i><em>${drawing() ? 'Cancel' : A.modal || A.player || A.dealer ? 'Back' : 'Close'}</em></span>`;
    }

    // a redraw between mouse down and mouse up would swallow the click, so it waits for the release
    let pressed = false, waiting = false;
    function render() {
        if (!A.open) return;
        if (pressed) { waiting = true; return; }
        side();
        const body = $('adBody'), top = body.scrollTop, act = document.activeElement;
        const keep = act && body.contains(act) && act.id ? { id: act.id, s: act.selectionStart, e: act.selectionEnd } : null;
        const p = PAGES[A.tab], g = settingsGroup(A.tab);
        const map = A.tab === 'turf' && A.ui.turf === 'map' && A.view.turf;
        body.classList.toggle('full', !!map);
        if (p) body.innerHTML = p.fn && !A.view[A.tab] ? empty('spinner', 'Loading') : p.body(A.view[A.tab]);
        else if (g) body.innerHTML = settings(g);
        if (map) { Object.assign(ZoneMap.S, { cal: A.data.meta.map, zones: map ? A.view.turf.zones : [], sel: A.ui.zsel, dealers: A.data.dealers.filter((d) => d.enabled) }); ZoneMap.mount($('zbox')); }
        body.scrollTop = top;
        if (keep && $(keep.id)) { const el = $(keep.id); el.focus(); try { el.setSelectionRange(keep.s, keep.e); } catch (e) { /* number and select inputs have no caret */ } }
    }

    async function load() {
        const tab = A.tab, p = PAGES[tab];
        render();
        if (!p || !p.fn) return;
        const [fn, ...args] = p.fn();
        const r = await call(fn, ...args);
        if (!A.open) return;
        if (r.ok) { A.view[tab] = r.a; if (A.tab === tab) render(); } else if (!A.view[tab]) $('adBody').innerHTML = empty('triangle-exclamation', r.b || 'Could not load this page.');
    }
    function go(tab) { if (tab !== A.tab) ZoneMap.S.draw = null; if (tab === 'turf') findMe(); A.tab = tab; A.player = null; A.dealer = null; A.ui.found = null; A.ui.sq = ''; $('adBody').scrollTop = 0; load(); }

    /* ---------- overview ---------- */
    function overview() {
        const o = A.data.overview, sum = (l, k) => l.reduce((a, x) => a + x[k], 0);
        const total = sum(o.kinds, 'total'), n = sum(o.kinds, 'n'), y = o.yesterday.total;
        const diff = y > 0 ? (total - y) / y : null, off = A.data.dealers.filter((d) => d.offline > 0);
        const hours = Array.from({ length: 24 }, (_, h) => { const x = o.hours.find((k) => k.h === h) || { n: 0, total: 0 }; return { v: x.total, n: x.n, l: `${String(h).padStart(2, '0')}:00` }; });
        const att = [];
        if (o.event) att.push(['bolt', '', `${o.event.label} is running`, `${span(o.event.left)} left`, 'events']);
        groups().filter((g) => g.id === 'access').forEach((g) => g.sections[0].fields.forEach((f) => { if (f.value === false) att.push(['power-off', 'amber', `${f.label} is switched off`, 'Turn it back on under Events & Switches', 'events']); }));
        if (o.late) att.push(['clock', 'amber', `${o.late} late front${o.late > 1 ? 's' : ''}`, `${money(o.fronts.owed)} owed in total`, 'fronts']);
        if (o.tipped) att.push(['tower-broadcast', 'amber', `${o.tipped} drop${o.tipped > 1 ? 's' : ''} tipped off`, 'Police can search it before the money moves', 'drops']);
        off.forEach((d) => att.push(['moon', 'amber', `${d.label} is dark`, `Back in ${span(d.offline)}`, 'dealers']));
        A.data.dealers.filter((d) => !d.offline && d.heat >= d.threshold * 0.7).forEach((d) => att.push(['fire', 'amber', `${d.label} is about to go dark`, `Heat ${d.heat} of ${d.threshold}`, 'dealers']));
        A.data.dealers.filter((d) => !d.enabled).forEach((d) => att.push(['user-slash', 'off', `${d.label} is turned off`, 'Nobody can find him', 'dealers']));
        const hot = A.data.players.filter((p) => p.heat >= 80);
        if (hot.length) att.push(['temperature-high', 'amber', `${hot.length} player${hot.length > 1 ? 's' : ''} over 80 heat`, hot.map((p) => p.name).join(', '), 'police']);
        return `<div class="tiles">
            ${tile('Paid out today', money(total), diff === null ? `${num(n)} payouts` : `<span class="${diff >= 0 ? 'up' : 'down'}">${diff >= 0 ? '+' : '-'}${pct(Math.abs(diff))}</span> vs this time yesterday`)}
            ${tile('Players online', o.players, `${o.corners} selling, ${o.police} police`)}
            ${tile('Product in bags', money(o.bags.value), `${o.bags.carried + o.bags.trunks + o.bags.world + o.bags.garage} stash bags`)}
            ${tile('On the way', money(o.pending.total), `${o.pending.n} payouts waiting`)}
            ${tile('Fronts out', money(o.fronts.owed), `${o.fronts.n} open, ${o.late} late`, o.late ? 'warn' : '')}
            ${tile('Dealers up', `${A.data.dealers.filter((d) => d.enabled && !d.offline).length} / ${A.data.dealers.length}`, off.length ? `${esc(off.map((d) => d.label).join(', '))} dark` : 'Everyone is out', off.length ? 'warn' : '')}</div>
        <div class="cols c21 st">${card('Payouts by hour', plot(hours, ['00:00', '06:00', '12:00', '18:00', '23:00']), `<small>${num(n)} today</small>`)}
            ${card('Needs a look', att.length ? att.slice(0, 5).map((a) => `<button class="att"${attr('tab', [a[4]])}><span class="tile-ic sm ${a[1]}">${fa(a[0])}</span><span>${esc(a[2])}<small>${esc(a[3])}</small></span></button>`).join('') : empty('circle-check', 'Nothing right now.'), att.length > 5 ? `<small>${att.length - 5} more</small>` : '')}</div>
        <div class="cols c3 st">
            ${card('Where the money came from', o.kinds.length ? bars([...o.kinds].sort((a, b) => b.total - a.total).map((k) => [KIND[k.kind] || k.kind, k.total, `${k.n} payouts`])) : empty('coins', 'No payouts yet today.'))}
            ${card('Top earners today', o.top.length ? o.top.map((t, i) => `<button class="ln"${attr('player', [t.identifier])}><span><em>${i + 1}</em>${esc(t.name)}</span><b>${money(t.total)}</b></button>`).join('') : empty('trophy', 'Nobody has earned anything yet.'))}
            ${card('Stash bags', line('On a player', o.bags.carried) + line('In a trunk', o.bags.trunks) + line('On the ground', o.bags.world) + line('Waiting for the driver', o.bags.garage) + line('Open orders', o.requests) + line('Blocked players', o.blocked))}</div>
        ${card('Latest payouts', o.recent.length ? table(['Player', 'From', 'What', '>Amount', '>When'], o.recent.map(ledgerRow)) : empty('receipt', 'Payouts show up here as they happen.'), btn('All logs', 'tab', ['logs'], 'sm'))}`;
    }
    const ledgerRow = (l) => `<tr class="click"${attr('player', [l.identifier])}><td>${esc(l.name)}</td><td class="dim">${esc(KIND[l.kind] || l.kind)}${l.fenceLabel ? ` · ${esc(l.fenceLabel)}` : ''}</td><td class="dim w">${esc(l.detail || '-')}</td><td class="r">${money(l.amount)}</td><td class="r dim">${when(l.time)}</td></tr>`;

    /* ---------- analytics ---------- */
    function analytics(v) {
        const src = A.ui.src, pick = v.daily.filter((d) => src === 'all' || (src === 'street' ? d.kind === 'street' : src === 'dealers' ? ['sale', 'drop', 'pickup', 'bonus'].includes(d.kind) : d.kind === src));
        const cols = Array.from({ length: v.days }, (_, d) => { const r = pick.filter((x) => x.d === d); return { v: r.reduce((a, x) => a + x.total, 0), n: r.reduce((a, x) => a + x.n, 0), l: new Date((v.since + d * 86400 + 43200) * 1000).toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' }) }; });
        const total = v.daily.reduce((a, x) => a + x.total, 0), n = v.daily.reduce((a, x) => a + x.n, 0), diff = v.previous > 0 ? (total - v.previous) / v.previous : null;
        const kinds = {}; v.daily.forEach((d) => { kinds[d.kind] = (kinds[d.kind] || 0) + d.total; });
        const hours = Array.from({ length: 24 }, (_, h) => { const x = v.hours.find((k) => k.h === h) || { n: 0, total: 0 }; return { v: x.total, n: x.n, l: `${String(h).padStart(2, '0')}:00` }; });
        const best = [...hours].sort((a, b) => b.v - a.v)[0], ax = [0, 0.25, 0.5, 0.75, 1].map((f) => cols[Math.round((cols.length - 1) * f)].l.replace(/^\w+, /, ''));
        return `<div class="top">${seg('days', [[7, '7 days'], [14, '14 days'], [30, '30 days'], [90, '90 days']], v.days)}<span class="sp"></span>${seg('src', [['all', 'Everything'], ['street', 'Street'], ['dealers', 'Dealers'], ['launder', 'Laundering'], ['turf', 'Turf']], src)}</div>
        <div class="tiles">${tile('Paid out', money(total), diff === null ? `${v.days} days` : `<span class="${diff >= 0 ? 'up' : 'down'}">${diff >= 0 ? '+' : '-'}${pct(Math.abs(diff))}</span> vs the ${v.days} days before`)}
            ${tile('Per day', money(total / v.days), `${num(Math.round(n / v.days))} payouts a day`)}${tile('Average payout', money(n ? total / n : 0), `${num(n)} payouts`)}${tile('Players earning', num(v.players), `${money(v.players ? total / v.players : 0)} each`)}${tile('Busiest hour', best && best.v ? best.l : '-', best ? `${money(best.v)} in total` : '')}</div>
        ${card('Money per day', plot(cols, [...new Set(ax)]), `<small>${money(cols.reduce((a, c) => a + c.v, 0))}</small>`)}
        <div class="cols c2 st">${card('Money by hour of the day', plot(hours, ['00:00', '06:00', '12:00', '18:00', '23:00']))}${card('By source', Object.keys(kinds).length ? bars(Object.entries(kinds).sort((a, b) => b[1] - a[1]).map(([k, t]) => [KIND[k] || k, t])) : empty('coins', 'Nothing in this period.'))}</div>
        <div class="cols c3 st">${card('Dealers', v.dealers.length ? bars(v.dealers.map((d) => [d.label, d.total, `${d.n} payouts`])) : empty('user-secret', 'No dealer payouts.'))}
            ${card('Street products', v.products.length ? table(['Product', '>Sold', '>Money'], v.products.map((p) => `<tr><td>${esc(p.label)}</td><td class="r">${num(p.qty)}</td><td class="r">${money(p.total)}</td></tr>`)) : empty('cannabis', 'No street sales.'))}
            ${card('Top earners', v.top.length ? v.top.map((t, i) => `<button class="ln"${attr('player', [t.identifier])}><span><em>${i + 1}</em>${esc(t.name)}</span><b>${money(t.total)}</b></button>`).join('') : empty('trophy', 'Nobody yet.'))}</div>`;
    }

    /* ---------- players ---------- */
    function players() {
        if (A.player) return playerView(A.player);
        const u = A.ui, q = u.q.toLowerCase(), on = u.who !== 'all';
        const bar = `<div class="top">${seg('who', [['online', 'Online'], ['selling', 'Selling'], ['bag', 'Carrying'], ['owes', 'In debt'], ['all', 'Everyone ever']], u.who)}<span class="sp"></span>${on ? '' : `<select class="in" id="pSort" data-chg="sort">${opts([['street', 'Street level'], ['bag', 'Bag level'], ['heat', 'Hottest'], ['earned', 'Most earned'], ['blocked', 'Blocked players']], u.sort)}</select>`}<input class="in" id="pQ" data-in="q" placeholder="Search name or identifier" value="${esc(u.q)}"></div>`;
        if (!on) {
            const v = A.view.search;
            return bar + (!v ? empty('spinner', 'Loading') : card('Everyone who ever sold', v.length ? table(['Player', 'Street level', 'Bag level', 'Heat', '>Earned', '>'], v.map((p) => `<tr class="click"${attr('player', [p.identifier])}><td>${esc(p.name)} ${p.src ? chip('Online', 'green') : ''} ${p.blocked ? chip('Blocked', 'red') : ''}</td><td>${esc(p.level)} <span class="dim">${num(p.points)}</span></td><td>${esc(p.bagLevel)} <span class="dim">${num(p.bagXP)}</span></td><td>${heat(p.heat)}</td><td class="r">${money(p.earned)}</td><td><div class="acts">${btn('Open', 'player', [p.identifier], 'sm')}</div></td></tr>`)) : empty('user', 'No match.'), `<small>${v.length === 60 ? 'First 60' : v.length}</small>`));
        }
        const list = A.data.players.filter((p) => (!q || p.name.toLowerCase().includes(q) || p.identifier.toLowerCase().includes(q) || String(p.src) === q) && (u.who === 'online' || (u.who === 'selling' && p.selling) || (u.who === 'bag' && p.bag) || (u.who === 'owes' && p.owes > 0)));
        return bar + card('Players', list.length ? table(['ID', 'Name', 'Job', 'Crew', 'Heat', 'Stash bag', '>Owes', 'Status', '>'], list.map((p) => `<tr class="click"${attr('player', [p.src])}><td class="dim">${p.src}</td><td>${esc(p.name)}</td><td class="dim">${esc(p.job || '-')}</td><td class="dim">${esc(p.crew || '-')}</td><td>${heat(p.heat)}</td><td>${p.bag ? esc(p.bag) : '<span class="dim">-</span>'}</td><td class="r">${p.owes ? money(p.owes) : '<span class="dim">-</span>'}</td><td>${p.selling ? chip('Selling', 'teal') : ''} ${p.police ? chip('Police', 'blue') : ''} ${p.blocked ? chip('Blocked', 'red') : ''}</td><td><div class="acts">${btn('Manage', 'player', [p.src], 'sm')}</div></td></tr>`)) : empty('users', u.who === 'online' && !q ? 'Nobody online.' : 'No match.'), `<small>${list.length}</small>`);
    }
    const levelCard = (title, key, l) => { const w = l.nextAt ? ((l.points - l.floor) / Math.max(1, l.nextAt - l.floor)) * 100 : 100;
        return card(title, `<div class="pad"><div class="row" style="justify-content:space-between"><b>${esc(l.level)}</b><span class="dim">${l.nextAt ? `${num(l.nextAt - l.points)} to ${esc(l.next)}` : 'Top level'}</span></div><div class="meter" style="margin:.8em 0 1em"><i style="width:${w}%"></i></div><label class="lab">Points</label><div class="row" style="flex-wrap:nowrap"><input class="in" type="number" min="0" id="pv_${key}" value="${l.points}">${btn('Set', 'pset', [key])}</div></div>`); };
    function playerView(p) {
        const s = p.stats, owes = p.fronts.reduce((a, f) => a + f.owes, 0), c = p.carrying;
        return `<div class="top">${btn('All players', 'back', [], 'sm', 'chevron-left')}${p.online ? chip(`Online, ID ${p.src}`, 'green') : chip('Offline')}${p.job ? chip(p.job) : ''}${p.session && p.session.selling ? chip('Selling now', 'teal') : ''}${p.blocked ? chip('Blocked', 'red') : ''}${chip(`SIM ${p.sim}`)}<span class="sp"></span>
            ${p.online ? btn('Go to', 'pa', ['goto'], 'sm', 'location-arrow') + btn('Text', 'ptext', [], 'sm', 'message') + btn('Give order', 'orderAdd', [p.src], 'sm', 'clipboard-list') : ''}${p.blocked ? btn('Unblock', 'pa', ['unban'], 'sm', 'lock-open') : btn('Block', 'pban', [], 'sm danger', 'ban')}</div>
        ${p.blocked ? `<div class="live"><span class="tile-ic red">${fa('ban')}</span><div><b>Blocked from the drug economy</b><small>${esc(p.blocked.reason || 'No reason given')}. By ${esc(p.blocked.by || '?')}, ${when(p.blocked.time)}</small></div></div>` : ''}
        <div class="tiles">${tile('Earned in total', money(s.total), `${num(s.n)} payouts`)}${tile('Today', money(s.today), `${money(s.week)} in 7 days`)}${tile('Heat', `${p.heat} / ${p.heatMax}`, '', p.heat >= p.heatMax * 0.6 ? 'warn' : '', (p.heat / p.heatMax) * 100)}
            ${tile('Dirty money', p.online ? money(p.dirty) : '-', p.pending.n ? `${money(p.pending.total)} on the way` : 'Nothing on the way')}${tile('Owes dealers', money(owes), p.fronts.length ? p.fronts.map((f) => esc(f.label) + (f.late ? ' (late)' : '')).join(', ') : 'Square with everyone', p.fronts.some((f) => f.late) ? 'warn' : '')}</div>
        <div class="cols c3 st">${levelCard('Street level', 'streetxp', p.street)}${levelCard('Stash bag level', 'bagxp', p.bag)}
            ${card('Heat and limits', `<div class="pad"><label class="lab">Heat</label><div class="rng"><input type="range" min="0" max="${p.heatMax}" value="${p.heat}" id="pv_heat" data-out="pv_heato"><output id="pv_heato">${p.heat}</output>${btn('Set', 'pset', ['heat'], 'sm')}</div><div class="row" style="margin-top:1em">${btn('Clear heat', 'pa', ['heat', 0], 'sm')}${p.online ? btn('Clear cooldowns', 'pa', ['cooldowns'], 'sm') : ''}${p.session && p.session.selling ? btn('Stop selling', 'pa', ['stop'], 'sm') : ''}</div><p class="fh">${p.cooldowns.length ? 'Waiting on ' + p.cooldowns.map((k) => `${esc(k.label)} (${span(k.left)})`).join(', ') : 'No dealer cooldowns.'}</p></div>`)}</div>
        <div class="cols c2">${card('Reputation', table(['Dealer', 'Tier', 'Deals', 'Points', '>'], p.rep.map((r) => `<tr><td>${esc(r.label)}</td><td><select class="in" data-chg="reptier" data-id="${r.id}">${opts(p.tiers.map((t) => [t.points, t.name]), (p.tiers.find((t) => t.name === r.tier) || {}).points)}</select></td><td class="dim">${r.deals}</td><td style="width:7.5em"><input class="in" type="number" min="0" id="rep_${r.id}" value="${r.points}"></td><td><div class="acts">${btn('Set', 'prep', [r.id], 'sm')}</div></td></tr>`)), btn('Set all', 'prepall', [], 'sm'))}
            <div class="stack">${card('Stash bag being carried', c ? `<div class="pad"><div class="row" style="justify-content:space-between"><b>${money(c.value)}</b><span class="dim">${c.units} / ${c.capacity} space</span></div><div class="meter" style="margin:.8em 0"><i style="width:${(c.units / c.capacity) * 100}%"></i></div><div class="row">${c.items.map((i) => chip(`${i.qty}x ${i.label}${i.quality ? ` (${i.quality}%)` : ''}`)).join('')}</div></div>` : empty('sack-dollar', p.online ? 'Not carrying one.' : 'Only visible while online.'), c ? btn('Take it', 'ptake', [], 'sm danger') : '')}
            ${card('Open orders', p.requests.length ? table(['Dealer', 'Wants', 'Pays', '>Time left'], p.requests.map((r) => `<tr><td>${esc(r.label)}</td><td>${r.done} / ${r.qty} ${esc(r.itemLabel)}</td><td>${r.mult.toFixed(1)}x</td><td class="r">${span(r.left)}</td></tr>`)) : empty('clipboard-list', 'None.'), p.requests.length ? btn('Cancel all', 'pcancel', [], 'sm danger') : '')}
            ${card('Earned by source', s.kinds.length ? bars([...s.kinds].sort((a, b) => b.total - a.total).map((k) => [KIND[k.kind] || k.kind, k.total])) : empty('coins', 'Nothing yet.'))}</div></div>
        ${card('Latest payouts', p.ledger.length ? table(['From', 'Type', 'What', '>Amount', '>When'], p.ledger.map((l) => `<tr><td>${esc(l.label || '-')}</td><td class="dim">${esc(KIND[l.kind] || l.kind)}</td><td class="dim w">${esc(l.detail || '-')}</td><td class="r">${money(l.amount)}</td><td class="r dim">${when(l.time)}</td></tr>`)) : empty('receipt', 'Nothing yet.'))}
        ${card('Start over', `<div class="ln"><span>Sets both levels, all rep and heat to zero and cancels open orders. Money, items and debts stay.</span>${btn('Wipe progress', 'pwipe', [], 'danger')}</div>`)}`;
    }

    /* ---------- police ---------- */
    function police(v) {
        const hot = [...A.data.players].sort((a, b) => b.heat - a.heat).slice(0, 12);
        const f = (p) => (field(p) || {}).value || 0;
        return intro('Heat makes police calls more likely. It drops by itself over time. Try a deal in the <b>Deal Simulator</b> to see the exact chance.') +
        `<div class="tiles">${tile('Police on duty', v.officers.length, v.needed ? `${v.needed} needed for street selling` : 'None needed for street selling', v.officers.length < v.needed ? 'warn' : '')}${tile('Alerts go to', esc(v.dispatch), 'Set in config.lua')}${tile('Street sale risk', pct(f('Police.streetSale.base')), `+${pct(f('Police.streetSale.perHeat'), 2)} per heat`)}${tile('Dealer sale risk', pct(f('Police.fenceSale.base')), `+${pct(f('Police.fenceSale.perHeat'), 2)} per heat, before his own risk`)}</div>
        <div class="cols c2"><div>${card('Hottest players', hot.length ? table(['Player', 'Heat', '>'], hot.map((p) => `<tr class="click"${attr('player', [p.src])}><td>${esc(p.name)}</td><td>${heat(p.heat)}</td><td><div class="acts">${btn('Clear', 'cool1', [p.src], 'sm')}</div></td></tr>`)) : empty('fire', 'Nobody online.'), btn('Clear everyone', 'coolAll', ['players'], 'sm'))}</div>
            <div class="stack">${card('Dealer heat', A.data.dealers.map((d) => `<div class="ln"><span>${esc(d.label)}</span>${d.offline ? chip(`Dark ${span(d.offline)}`, 'amber') : heat(d.heat, d.threshold)}</div>`).join(''), btn('Cool all', 'coolAll', ['dealers'], 'sm'))}
            ${card('On duty', v.officers.length ? v.officers.map((o) => line(esc(o.name), esc(o.job || ''))).join('') : empty('shield-halved', 'No police on duty.'))}
            ${card('Stakeouts', v.stakeouts.length ? v.stakeouts.map((s) => `<div class="ln"><span>${esc(s.by)}, ${Math.round(s.radius)} m</span><div class="acts"><b>${span(s.left)}</b>${btn('Go', 'goto', [s.x, s.y, s.z], 'sm')}${btn('End', 'stakeEnd', [s.key, s.by], 'sm danger')}</div></div>`).join('') : empty('binoculars', 'Police start one with /stakeout.'))}</div></div>`;
    }

    /* ---------- dealers ---------- */
    const dealerOf = (id) => A.data.dealers.find((d) => d.id === id) || {};
    const dState = (d) => (!d.enabled ? chip('Off') : d.offline > 0 ? chip(`Dark ${span(d.offline)}`, 'amber') : chip('Online', 'green'));
    const evMult = () => (A.data.overview.event ? A.data.overview.event.dealer : 1);
    const rateLine = (d, c) => { const m = d.demand ? null : Math.round((d.market[c] - 1) * 100), e = evMult();
        return `<div class="rate"><div><span>${esc(cat(c))} ${d.wants === c ? chip('Wants this', 'teal') : ''}</span><b>${d.rates[c].toFixed(2)}x</b></div><small>Base ${d.base[c].toFixed(2)}x${d.demand ? `, demand ${d.market[c].toFixed(2)}x` : `, market ${m >= 0 ? '+' : ''}${m}%`}${d.sat[c] < 100 ? `, flooded -${100 - d.sat[c]}%` : ''}${e !== 1 ? `, event ${e}x` : ''}</small></div>`; };
    function dealers() {
        if (A.dealer) return dealerView(dealerOf(A.dealer), A.view.dealer);
        const cats = Object.keys(A.data.categories).sort();
        return intro('The big number is what he pays right now: his base rate, moved by the market and by how much players already sold him. Rep and bag levels come on top.') +
        `<div class="dcards">${A.data.dealers.map((d) => `<section class="card dcard${d.enabled ? '' : ' off'}"><div class="dhead"><span class="tile-ic ${!d.enabled ? 'off' : d.offline ? 'amber' : ''}">${fa('user-secret')}</span><div><b>${esc(d.label)}</b><small>${esc(d.place || '')}</small></div>${dState(d)}</div>
            ${cats.map((c) => rateLine(d, c)).join('')}<div class="ln"><span>Heat</span>${heat(d.heat, d.threshold)}</div><div class="ln"><span>Paid out today</span><b>${money(d.today.total)}</b></div>
            <div class="pad row">${btn('Manage', 'dealer', [d.id], 'sm primary')}${d.offline ? btn('Bring back', 'da', [d.id, 'online'], 'sm') : btn('Send dark', 'da', [d.id, 'offline', 10], 'sm')}${btn('Cool off', 'da', [d.id, 'cool'], 'sm')}${d.demand ? btn('New demand', 'da', [d.id, 'reroll'], 'sm') : ''}</div></section>`).join('')}</div>`;
    }
    function dealerView(d, v) {
        const cats = Object.keys(A.data.categories).sort(), g = groups().find((x) => x.id === 'dealers').sections.find((s) => s.id === d.id);
        const days = v ? Array.from({ length: 7 }, (_, i) => { const x = v.days.find((k) => k.d === i) || { n: 0, total: 0 }; return { v: x.total, n: x.n, l: new Date((v.since + i * 86400 + 43200) * 1000).toLocaleDateString('en-US', { weekday: 'short', day: 'numeric' }) }; }) : [];
        return `<div class="top">${btn('All dealers', 'back', [], 'sm', 'chevron-left')}${dState(d)}${chip(d.place || '')}${d.number ? chip(d.number) : ''}${d.moved ? chip('Moved', 'teal') : ''}<span class="sp"></span>${btn('Text players', 'dtext', [d.id], 'sm', 'message')}${btn('Go to', 'goto', [d.x, d.y, d.z], 'sm', 'location-arrow')}${btn('GPS', 'gps', [d.x, d.y], 'sm', 'map-pin')}${btn('Move here', 'dmove', [d.id], 'sm', 'person-walking')}${d.moved ? btn('Original spot', 'da', [d.id, 'moveReset'], 'sm', 'rotate-left') : ''}</div>
        <div class="tiles">${tile('Paid out today', money(d.today.total), `${d.today.n} payouts`)}${tile('All time', v ? money(v.life.total) : '-', v ? `${num(v.life.n)} payouts` : '')}${tile('Heat', `${d.heat} / ${d.threshold}`, 'Goes dark when full', d.heat >= d.threshold * 0.6 ? 'warn' : '', (d.heat / d.threshold) * 100)}${tile('Fronted out', v ? money(v.owed) : '-', d.front ? 'Gives credit' : 'No credit')}${tile('Police risk', `${d.risk}x`, `${d.cooldown}s between deals`)}</div>
        <div class="cols c3 st">${card('What he pays now', cats.map((c) => rateLine(d, c)).join('') + (d.minQuality ? `<div class="ln"><span>Refuses drugs under</span><b>${d.minQuality}%</b></div>` : '') + (d.launder ? `<div class="ln"><span>Laundering cut</span><b>${pct(d.launder)}</b></div>` : ''))}
            ${card('Controls', `<div class="ln"><span>On the map</span><label class="sw"><input type="checkbox" data-chg="denable" data-id="${d.id}"${d.enabled ? ' checked' : ''}><i></i></label></div>
                <div class="pad"><label class="lab">Heat</label><div class="rng"><input type="range" min="0" max="${d.threshold - 1}" value="${Math.min(d.heat, d.threshold - 1)}" id="dv_heat" data-out="dv_heato"><output id="dv_heato">${d.heat}</output>${btn('Set', 'dheat', [d.id], 'sm')}</div>
                <label class="lab" style="margin-top:1.1em">${d.offline ? `Dark for ${span(d.offline)}` : 'Send dark for (minutes)'}</label><div class="row" style="flex-wrap:nowrap"><input class="in" type="number" id="dv_dark" min="1" max="600" value="10">${btn('Send dark', 'ddark', [d.id])}${d.offline ? btn('Bring back', 'da', [d.id, 'online']) : ''}</div></div>`)}
            ${card('Market', `<div class="pad">${d.demand ? `<label class="lab">What he wants</label><div class="row">${cats.map((c) => btn(cat(c), 'da', [d.id, 'want', c], d.wants === c ? 'sm primary' : 'sm')).join('')}</div><div class="row" style="margin-top:1em">${btn('Pick at random', 'da', [d.id, 'reroll'], 'sm', 'shuffle')}</div>` : `<p class="fh" style="margin:0 0 1em">Rolls a new market price for all three.</p>${btn('Roll prices', 'da', [d.id, 'drift'], 'sm', 'shuffle')}`}</div>${cats.map((c) => `<div class="ln"><span>${esc(cat(c))} flooded</span><div class="acts"><b>${100 - d.sat[c]}%</b>${btn('Reset', 'da', [d.id, 'sat', c], 'sm')}</div></div>`).join('')}`)}</div>
        ${v ? `<div class="cols c2 st">${card('Last 7 days', plot(days, days.map((x) => x.l)))}${card('Best customers', v.regulars.length ? table(['Player', 'Tier', '>Deals', '>Rep'], v.regulars.map((r) => `<tr class="click"${attr('player', [r.identifier])}><td>${esc(r.name)} ${r.online ? chip('Online', 'green') : ''}</td><td>${chip(r.tier, ['', '', 'blue', 'green', 'teal'][r.tierIndex] || '')}</td><td class="r">${r.deals}</td><td class="r">${num(r.points)}</td></tr>`)) : empty('users', 'Nobody has dealt with him yet.'))}</div>` : ''}
        ${g ? sectionCard(g, g.fields) : ''}
        ${v && v.ledger.length ? card('Latest payouts', table(['Player', 'From', 'What', '>Amount', '>When'], v.ledger.map(ledgerRow))) : ''}`;
    }

    /* ---------- orders, fronts, drops, payouts, bags ---------- */
    function orders(v) {
        return intro('A dealer texts a player what he needs. Delivering in time pays extra and gives rep. The script makes these by itself, and you can add your own.') + card('Open orders', v.length ? table(['Player', 'Dealer', 'Wants', 'Progress', 'Pays', 'Time left', '>'], v.map((r) => `<tr><td>${esc(r.name)} ${r.online ? '' : chip('Offline')}</td><td>${esc(r.label)}</td><td>${r.qty}x ${esc(r.itemLabel)}</td><td><div class="heat"><div class="meter"><i style="width:${(r.done / r.qty) * 100}%"></i></div><span class="dim">${r.done}/${r.qty}</span></div></td><td>${chip(`${r.mult.toFixed(1)}x`, 'green')}</td><td>${span(r.left)}</td><td><div class="acts">${btn('+15 min', 'oa', [r.id, 'extend', 15], 'sm')}${btn('Cancel', 'ocancel', [r.id, r.name], 'sm danger')}</div></td></tr>`)) : empty('clipboard-list', 'No open orders.'), btn('New order', 'orderAdd', [], 'sm primary', 'plus'));
    }
    function fronts(v) {
        const owed = v.reduce((a, f) => a + f.owed - f.paid, 0), late = v.filter((f) => f.status === 'late');
        return intro('Product a dealer gave out on credit. Late players lose rep, get no more deals from him, and big debts bring armed people.') + `<div class="tiles">${tile('Still owed', money(owed), `${v.length} open`)}${tile('Late', late.length, late.length ? `${money(late.reduce((a, f) => a + f.owed - f.paid, 0))} overdue` : 'Everyone is on time', late.length ? 'warn' : '')}${tile('Paid back so far', money(v.reduce((a, f) => a + f.paid, 0)), 'On open fronts')}</div>` +
        card('Open fronts', v.length ? table(['Player', 'Dealer', 'Product', '>Owed', '>Paid', 'Time left', '>'], v.map((f) => `<tr><td>${esc(f.name)} ${f.online ? '' : chip('Offline')}</td><td>${esc(f.fence)}</td><td class="dim">${f.qty}x ${esc(f.item)}</td><td class="r">${money(f.owed)}</td><td class="r">${money(f.paid)}</td><td>${f.status === 'late' ? chip(`Late ${span(-f.left)}`, 'amber') : span(f.left)}</td><td><div class="acts">${btn('+30 min', 'fa', [f.id, 'extend', 30], 'sm')}${btn('+2 h', 'fa', [f.id, 'extend', 120], 'sm')}${btn('Mark paid', 'fa', [f.id, 'paid'], 'sm')}${btn('Forgive', 'fforgive', [f.id, f.name, f.owed - f.paid], 'sm danger')}</div></td></tr>`)) : empty('hand-holding-dollar', 'Nobody owes a dealer right now.'));
    }
    function drops(v) {
        return intro('Players leave a bag at a marked spot instead of meeting the dealer. If police get tipped off, they can take the bag before the money moves.') + card('Active drops', v.drops.length ? table(['Player', 'Dealer', 'Where', 'State', '>Pays', 'Time left', '>'], v.drops.map((d) => `<tr><td>${esc(d.name)}</td><td>${esc(d.fence)}</td><td class="dim">${esc(d.street || '-')}</td><td>${chip(d.state === 'open' ? 'Waiting for the bag' : 'Bag left', d.state === 'open' ? '' : 'teal')} ${d.tipped ? chip('Police know', 'amber') : ''}</td><td class="r">${d.total || d.value ? money(d.total || d.value) : '-'}</td><td>${span(d.left)}</td><td><div class="acts">${btn('Go to', 'goto', [d.x, d.y, d.z], 'sm')}${btn('GPS', 'gps', [d.x, d.y], 'sm')}${btn('Cancel', 'dropCancel', [d.id, d.name], 'sm danger')}</div></td></tr>`)) : empty('location-dot', 'No drops right now.')) +
        `<div class="cols c2 st">${card('Fixed spots', (v.spots.length ? v.spots.map((s, i) => `<div class="ln"><span>${esc(s.label || `Spot ${i + 1}`)}</span><div class="acts">${btn('Go to', 'goto', [s.x, s.y, s.z], 'sm')}${btn('Remove', 'spotDel', [i + 1, s.label || `Spot ${i + 1}`], 'sm danger')}</div></div>`).join('') : `<div class="ln"><span>None. Dealers pick a street near the player.</span></div>`) + `<div class="pad row" style="flex-wrap:nowrap"><input class="in" id="spotL" placeholder="Name for the spot you are standing on">${btn('Add here', 'spotAdd', [], 'primary')}</div>`)}
            ${card('Police stakeouts', v.stakeouts.length ? v.stakeouts.map((s) => line(esc(s.by), `${span(s.left)} left`)).join('') : empty('binoculars', 'None. Police start one with /stakeout.'))}</div>`;
    }
    function payouts(v) {
        return intro('Money dealers still have to send. It pays out by itself when the timer ends. If the player is offline, it waits until they are back.') + `<div class="tiles">${tile('Waiting', money(v.reduce((a, p) => a + p.amount, 0)), `${v.length} payouts`)}${tile('For offline players', money(v.filter((p) => !p.online).reduce((a, p) => a + p.amount, 0)), 'Held until they join')}</div>` +
        card('On the way', v.length ? table(['Player', 'Dealer', 'Type', '>Amount', 'Goes to', 'Lands in', '>'], v.map((p) => `<tr><td>${esc(p.name)} ${p.online ? '' : chip('Offline')}</td><td>${esc(p.fenceLabel)}</td><td class="dim">${esc(KIND[p.kind] || p.kind)}</td><td class="r">${money(p.amount)}</td><td class="dim">${{ black_money: 'Dirty money', bank: 'Bank', money: 'Cash' }[p.account] || esc(p.account)}</td><td>${p.status === 'collect' ? chip('In the drop box', 'blue') : p.left > 0 ? span(p.left) : p.online ? 'Any second' : 'When they are back'}</td><td><div class="acts">${p.online && p.status === 'pending' ? btn('Pay now', 'payNow', [p.id], 'sm') : ''}${btn('Cancel', 'payCancel', [p.id, p.name, p.amount], 'sm danger')}</div></td></tr>`)) : empty('money-bill-transfer', 'Nothing on the way.'));
    }
    const WHERE = { carried: ['On a player', 'teal'], trunk: ['Trunk', 'blue'], world: ['On the ground', 'amber'], garage: ['Garage', 'green'] };
    function bags(v) {
        const list = v.filter((b) => A.ui.bags === 'all' || b.where === A.ui.bags), n = (w) => v.filter((b) => b.where === w).length;
        return `<div class="top">${seg('bagw', [['all', `All ${v.length}`], ['carried', `Players ${n('carried')}`], ['trunk', `Trunks ${n('trunk')}`], ['world', `Ground ${n('world')}`], ['garage', `Garage ${n('garage')}`]], A.ui.bags)}</div>` + card('Stash bags', list.length ? table(['Where', 'Filled by', 'Inside', 'Space', '>Street value', '>'], list.map((b) => `<tr><td>${chip(WHERE[b.where][0], WHERE[b.where][1])} <span class="dim">${esc(b.detail || (b.locked ? 'Offline player' : ''))}</span></td><td>${esc(b.owner || '-')}</td><td><div class="row">${b.items.map((i) => chip(`${i.qty}x ${i.label}`)).join('')}${b.marked ? chip('Marked bills', 'amber') : ''}</div></td><td><div class="heat"><div class="meter${b.full ? ' amber' : ''}"><i style="width:${Math.min(100, (b.units / b.capacity) * 100)}%"></i></div><span class="dim">${b.units}/${b.capacity}</span></div></td><td class="r">${money(b.value)}</td><td><div class="acts">${b.x != null ? btn('Go to', 'goto', [b.x, b.y, b.z], 'sm') : ''}${b.locked ? '' : btn('Delete', 'bagDel', [b.id, b.value], 'sm danger')}</div></td></tr>`)) : empty('sack-dollar', 'No bags here.'));
    }

    /* ---------- items ---------- */
    const draft = (key, k, v) => (A.drafts[key] && k in A.drafts[key] ? A.drafts[key][k] : v);
    const inp = (key, k, v, type = 'number', extra = '') => `<input class="in" type="${type}" id="d_${esc(key)}_${k}" data-row="${esc(key)}" data-k="${k}" value="${esc(draft(key, k, v))}" ${extra}>`;
    function bestDealer(c) {
        let best = null;
        A.data.dealers.filter((d) => d.enabled).forEach((d) => { const p = c.value * (d.rates[c.category] || 0) * ((d.itemBonus && d.itemBonus[c.name]) || 1); if (!best || p > best.p) best = { p, l: d.label }; });
        return best;
    }
    const saveAllBtn = () => { const n = Object.keys(A.drafts).length; return `<button id="saveAll" class="btn primary${n ? '' : ' hidden'}"${attr('saveAll')}>${fa('floppy-disk')}Save ${n} edits</button>`; };
    function items(v) {
        const u = A.ui, q = u.iq.toLowerCase(), hit = (i) => !q || i.name.toLowerCase().includes(q) || i.label.toLowerCase().includes(q);
        const row = (kind, i, cells, note) => { const key = `${kind}:${i.name}`, dirty = !!A.drafts[key];
            return `<div class="irow${dirty ? ' dirty' : ''}">${pic(i.image, i.name)}<div><label class="lab">${esc(i.name)}${i.custom ? ' · edited' : ''}</label>${inp(key, 'label', i.label, 'text', 'maxlength="48"')}</div>${cells(key)}<div class="best">${note}</div><div class="acts">${btn('Save', 'isave', [key], dirty ? 'sm primary' : 'sm')}${i.custom ? btn('Reset', 'ireset', [kind, i.name, i.label], 'sm') : ''}${btn('', 'iremove', [kind, i.name, i.label], 'sm icon danger', 'trash')}</div></div>`; };
        const pair = (l, a, b) => `<div><label class="lab">${l}</label><div class="pair">${a}<span>to</span>${b}</div></div>`;
        const street = v.street.filter(hit).map((d) => row('street', d, (k) => pair('Price each', inp(k, 'priceMin', d.priceMin), inp(k, 'priceMax', d.priceMax)) + pair('Per buyer', inp(k, 'qtyMin', d.qtyMin), inp(k, 'qtyMax', d.qtyMax)) + `<div><label class="lab">Street XP</label>${inp(k, 'xp', d.xp)}</div>`, `Average sale<br><b>${money(((d.priceMin + d.priceMax) / 2) * ((d.qtyMin + d.qtyMax) / 2))}</b>`));
        const stash = v.stash.filter(hit).map((c) => { const b = bestDealer(c); return row('stash', c, (k) => `<div><label class="lab">Category</label><select class="in" data-row="${k}" data-k="category">${opts(v.categories.map((x) => [x.id, x.label]), draft(k, 'category', c.category))}</select></div><div><label class="lab">Value each</label>${inp(k, 'value', c.value)}</div><div><label class="lab">Bag space</label>${inp(k, 'units', c.units)}</div>`, b ? `Best at ${esc(b.l)}<br><b>${money(b.p)}</b>` : ''); });
        return intro('<b>Street drugs</b> sell with /selldrug. <b>Stash bag items</b> go into the bag by themselves when a player gets them, and only dealers buy them. An item can be one or the other.') +
        `<div class="top">${seg('ikind', [['all', 'Both'], ['street', 'Street drugs'], ['stash', 'Stash bag']], u.ikind)}<input class="in" id="iQ" data-in="iq" placeholder="Search items" value="${esc(u.iq)}"><span class="sp"></span>${saveAllBtn()}${btn('Change all prices', 'scale', [], '', 'percent')}${btn('Add item', 'itemAdd', [], 'primary', 'plus')}</div>` +
        (u.ikind !== 'stash' ? card('Street drugs', street.join('') || empty('cannabis', 'Nothing here.'), `<small>${street.length}</small>`) : '') + (u.ikind !== 'street' ? card('Stash bag items', stash.join('') || empty('box', 'Nothing here.'), `<small>${stash.length}</small>`) : '');
    }

    /* ---------- turf ---------- */
    const zoneSize = (n) => (n >= 1e6 ? `${(n / 1e6).toFixed(2)} km²` : `${num(Math.round(n))} m²`);
    function turf(v) {
        if (A.ui.turf === 'map') return turfMap(v);
        const op = v.provider === 'op-crime', own = v.zones.filter((z) => z.owner).length;
        const row = (z) => { const k = `zone:${z.id}`, dirty = !!A.drafts[k];
            return `<tr class="${dirty ? 'dirty' : ''}"><td>${inp(k, 'label', z.label, 'text')}</td><td style="width:7em">${z.points ? chip(`Drawn, ${z.points.length} points`) : inp(k, 'radius', Math.round(z.radius))}</td><td><label class="sw"><input type="checkbox" data-row="${k}" data-k="hotspot"${draft(k, 'hotspot', z.hotspot) ? ' checked' : ''}><i></i></label></td>${op ? '' : `<td><select class="in" data-row="${k}" data-k="owner">${opts([['', 'Nobody'], ...v.groups.map((g) => [g.name, g.label])], draft(k, 'owner', z.owner || ''))}</select></td><td style="width:7em">${inp(k, 'cut', z.cut != null ? Math.round(z.cut * 100) : '', 'number', `placeholder="${Math.round(z.defaultCut * 100)}"`)}</td><td class="r">${money(z.balance)}</td>`}
            <td><div class="acts">${btn('Save', 'zsave', [z.id], dirty ? 'sm primary' : 'sm')}${btn('Map', 'zmap', [z.id], 'sm')}${btn('Go to', 'zgoto', [z.id], 'sm')}${btn('Move here', 'zmove', [z.id, z.label], 'sm')}${!op && z.balance > 0 ? btn('Empty', 'zclear', [z.id, z.label, z.balance], 'sm danger') : ''}${btn('', 'zdel', [z.id, z.label], 'sm icon danger', 'trash')}</div></td></tr>`; };
        return `<div class="top">${seg('tview', [['map', 'Map'], ['list', 'List']], 'list')}</div>` + intro(op ? 'OP Gangs decides who owns what. Sales in its zones count for loyalty, and outsiders pay the owners a cut. The hood zones below still decide where /selldrug works.' : 'Hood zones are where /selldrug works. Give one to a crew and outsiders pay that crew a cut of every sale. They collect it from the burner phone. A hot spot gives double street XP.') +
        `<div class="tiles">${tile('Zones', v.zones.length, `${own} owned`)}${op ? '' : tile('Turf money waiting', money(v.zones.reduce((a, z) => a + z.balance, 0)), 'Until the owners collect')}${tile('Hot spots', v.zones.filter((z) => z.hotspot).length, 'Double street XP')}</div>` +
        (op ? card('OP Gangs zones', (v.opZones || []).length ? table(['Zone', 'Owner', 'Loyalty', '>Gangs in it'], v.opZones.map((z) => `<tr><td>${esc(z.label)}</td><td>${esc(z.owner || 'Nobody')}</td><td>${z.percent ? z.percent + '%' : '-'}</td><td class="r">${z.gangs}</td></tr>`)) : empty('flag', 'No turf zones in OP Gangs yet.')) : '') +
        card('Hood zones', v.zones.length ? table(['Name', 'Radius (m)', 'Hot spot', ...(op ? [] : ['Owner', 'Cut %', '>Turf money']), '>'], v.zones.map(row)) : empty('flag', 'No zones, so /selldrug works nowhere.')) +
        card('New zone where you stand', `<div class="pad row" style="flex-wrap:nowrap"><input class="in" id="zL" placeholder="Name, like Grove Street"><input class="in" id="zR" type="number" value="40" style="width:7em"><span class="dim">m</span><label class="sw"><input type="checkbox" id="zH"><i></i></label><span class="dim" style="white-space:nowrap">Hot spot</span>${btn('Add zone', 'zadd', [], 'primary', 'plus')}</div>`);
    }

    /* the map: pick a zone, or draw one (html/map.js does the drawing) */
    function turfMap(v) {
        const op = v.provider === 'op-crime', d = ZoneMap.S.draw, z = !d && v.zones.find((x) => x.id === A.ui.zsel), crews = [['', 'Nobody'], ...v.groups.map((g) => [g.name, g.label])];
        let box = '';
        if (d) {
            const n = d.points.length, bad = ZoneMap.crossed(d.points);
            box = `<div class="z-ui z-bl"><header><span class="mark"></span><h3>${d.id ? 'Change shape' : 'New zone'}</h3><small class="dim">${n > 2 ? zoneSize(ZoneMap.area(d.points)) : `${n} of 3 points`}</small></header>
                <p class="${bad ? 'bad' : ''}">${bad ? 'Two sides cross each other. Move a point.' : n < 3 ? 'Click the map to add points around the area.' : 'Drag a point to move it, drag a small dot to add one, right click to remove one.'}</p>
                <div class="form"><div class="full"><label class="lab">Name</label><input class="in" id="dzL" data-dz="label" maxlength="64" placeholder="Zone name" value="${esc(d.label)}"></div>${op ? '' : `<div><label class="lab">Owner</label><select class="in" id="dzO" data-dz="owner">${opts(crews, d.owner)}</select></div><div><label class="lab">Cut %</label><input class="in" id="dzC" type="number" min="0" max="90" data-dz="cut" value="${esc(d.cut)}" placeholder="${Math.round(((v.zones[0] || {}).defaultCut ?? 0.1) * 100)}"></div>`}
                <label class="full row"><span class="sw"><input type="checkbox" data-dz="hotspot"${d.hotspot ? ' checked' : ''}><i></i></span><span class="dim">Hot spot, double street XP</span></label></div></div>`;
        } else if (z) {
            const k = `zone:${z.id}`, dirty = !!A.drafts[k];
            box = `<div class="z-ui z-bl"><header><span class="mark"></span><h3>${esc(z.label)}</h3><small class="dim">${z.points ? `${z.points.length} points, ` : `${Math.round(z.radius)} m circle, `}${zoneSize(z.area ?? Math.PI * z.radius ** 2)}</small></header>
                <div class="form"><div class="full"><label class="lab">Name</label>${inp(k, 'label', z.label, 'text', 'maxlength="64"')}</div>${op ? '' : `<div><label class="lab">Owner</label><select class="in" data-row="${k}" data-k="owner">${opts(crews, draft(k, 'owner', z.owner || ''))}</select></div><div><label class="lab">Cut %</label>${inp(k, 'cut', z.cut != null ? Math.round(z.cut * 100) : '', 'number', `min="0" max="90" placeholder="${Math.round(z.defaultCut * 100)}"`)}</div>`}
                <label class="full row"><span class="sw"><input type="checkbox" data-row="${k}" data-k="hotspot"${draft(k, 'hotspot', z.hotspot) ? ' checked' : ''}><i></i></span><span class="dim">Hot spot, double street XP</span></label></div>
                ${op ? '' : `<div class="ln"><span>Turf money waiting</span><div class="acts"><b>${money(z.balance)}</b>${z.balance > 0 ? btn('Empty', 'zclear', [z.id, z.label, z.balance], 'sm danger') : ''}</div></div>`}
                <footer>${btn('Save', 'zsave', [z.id], dirty ? 'sm primary' : 'sm')}${btn('Change shape', 'zshape', [z.id], 'sm', 'draw-polygon')}${btn('Go to', 'zgoto', [z.id], 'sm')}${btn('Show in game', 'zoutline', [z.id], 'sm')}${btn('', 'zdel', [z.id, z.label], 'sm icon danger', 'trash')}</footer></div>`;
        }
        return `<div class="zbox${d ? ' drawing' : ''}" id="zbox"><div class="z-ui z-tl"><div class="z-zoom">${btn('', 'zoom', [1.6], 'icon', 'plus')}${btn('', 'zoom', [0.625], 'icon', 'minus')}</div>${d ? '' : seg('tview', [['map', 'Map'], ['list', 'List']], 'map')}${btn('Find me', 'zme', [], '', 'location-crosshairs')}</div>
            <div class="z-ui z-tr">${d ? btn('Add where I stand', 'zhere', [], '', 'person') + btn('Undo', 'zundo', [], '', 'rotate-left') + btn('Save', 'zfinish', [], 'primary', 'floppy-disk') + btn('Cancel', 'zcancel', [], 'danger', 'xmark') : btn('New zone', 'znew', [], 'primary', 'plus')}</div>${box}</div>`;
    }
    async function findMe() { const p = await post('adminPos'); if (p && p.x != null) { ZoneMap.S.me = p; ZoneMap.paint(); } return p; }
    ZoneMap.S.on.change = () => render();
    ZoneMap.S.on.pick = (id) => { if (id || A.ui.zsel) { A.ui.zsel = id; render(); } };
    const drawing = () => A.tab === 'turf' && A.ui.turf === 'map' && ZoneMap.S.draw;

    /* ---------- events ---------- */
    const PRESETS = [['Double money', 'Street and dealers pay twice as much.', { street: 2, dealer: 2, xp: 1, police: 1 }], ['Double XP', 'Levels go up twice as fast.', { street: 1, dealer: 1, xp: 2, police: 1 }], ['Crackdown', 'Police get called three times as often.', { street: 1.25, dealer: 1.25, xp: 1.25, police: 3 }], ['Dry spell', 'Everything pays 30% less.', { street: 0.7, dealer: 0.7, xp: 1, police: 1 }]];
    function events() {
        const e = A.data.overview.event, sw = [['Access.street', '/selldrug and selling to locals'], ['Access.dealers', 'Bag sales, new fronts, drops and pickups'], ['Access.launder', 'Washing dirty money'], ['Requests.enabled', 'Orders dealers text to players'], ['Credit.enabled', 'Product on credit'], ['DeadDrops.enabled', 'Drop spots by text'], ['Territory.enabled', 'Zone owners and their cut'], ['Street.refusals.enabled', 'Buyers who refuse, fight or rob'], ['Market.enabled', 'Prices that drift'], ['Saturation.enabled', 'Flooding a dealer lowers his price']];
        const names = { 'Requests.enabled': 'Dealer orders', 'Credit.enabled': 'Credit', 'DeadDrops.enabled': 'Dead drops', 'Territory.enabled': 'Territory', 'Street.refusals.enabled': 'Refusals and fights', 'Market.enabled': 'Market drift', 'Saturation.enabled': 'Supply and demand' };
        const d = A.ui.ev || (A.ui.ev = { label: 'Double money', street: 2, dealer: 2, xp: 1, police: 1, minutes: 30, announce: true });
        const rng = (k, l, h) => `<div><label class="lab">${l}</label><div class="rng"><input type="range" min="0" max="5" step="0.05" value="${d[k]}" data-ev="${k}" data-out="ev_${k}" data-suf="x"><output id="ev_${k}">${d[k]}x</output></div><p class="fh">${h}</p></div>`;
        return (e ? `<div class="live"><span class="tile-ic">${fa('bolt')}</span><div><b>${esc(e.label)}</b><small>Street ${e.street}x, dealers ${e.dealer}x, XP ${e.xp}x, police ${e.police}x. Started by ${esc(e.by || '?')}.</small></div><b>${span(e.left)} left</b>${btn('End now', 'evStop', [], 'danger')}</div>` : '') +
        `<div class="cols c2">${card(e ? 'Replace the event' : 'Start an event', `<div class="pres">${PRESETS.map((p, i) => `<button${attr('preset', [i])}><b>${p[0]}</b>${p[1]}</button>`).join('')}</div><div class="form"><div><label class="lab">Name</label><input class="in" id="evL" maxlength="40" value="${esc(d.label)}" data-ev="label"></div><div><label class="lab">Minutes</label><input class="in" id="evM" type="number" min="1" max="720" value="${d.minutes}" data-ev="minutes"></div>
            ${rng('street', 'Street pay', 'What /selldrug buyers pay.')}${rng('dealer', 'Dealer pay', 'What every dealer pays.')}${rng('xp', 'XP', 'Street and bag points.')}${rng('police', 'Police calls', 'Chance that somebody calls it in.')}
            <div class="full row" style="justify-content:space-between"><label class="row"><span class="sw"><input type="checkbox" data-ev="announce"${d.announce ? ' checked' : ''}><i></i></span><span class="dim">Tell every player</span></label>${btn('Start', 'evStart', [], 'primary', 'bolt')}</div></div>`, '<small>Ends on a restart</small>')}
        ${card('Switches', sw.map(([p, h]) => { const f = field(p); return f ? `<div class="ln"><span><span style="color:var(--text)">${esc(names[p] || f.label)}</span><br><small class="dim">${h}</small></span><label class="sw"><input type="checkbox" data-set="${p}"${f.value ? ' checked' : ''}><i></i></label></div>` : ''; }).join(''), '<small>Saved, stays after a restart</small>')}</div>`;
    }

    /* ---------- simulator: the same maths as server/main.lua and server/street.lua ---------- */
    function sim(v) {
        const s = A.ui.sim, clamp = (x, a, b) => Math.max(a, Math.min(b, x));
        if (!v.dealers.find((d) => d.id === s.dealer)) s.dealer = v.dealers[0].id;
        if (!v.stash.find((i) => i.name === s.item)) s.item = (v.stash[0] || {}).name;
        if (!v.street.find((i) => i.name === s.drug)) s.drug = (v.street[0] || {}).name;
        const d = v.dealers.find((x) => x.id === s.dealer), it = v.stash.find((x) => x.name === s.item), dr = v.street.find((x) => x.name === s.drug), ev = v.event || { street: 1, dealer: 1, xp: 1, police: 1 };
        const rng = (k, l, max, suf = '', min = 0) => `<div><label class="lab">${l}</label><div class="rng"><input type="range" min="${min}" max="${max}" value="${s[k]}" data-sim="${k}" id="s_${k}"><output>${s[k]}${suf}</output></div></div>`;
        const sel = (k, l, list) => `<div><label class="lab">${l}</label><select class="in" id="s_${k}" data-sim="${k}">${opts(list, s[k])}</select></div>`;
        let left = empty('box', 'No stash bag items.'), right = empty('cannabis', 'No street drugs.');
        if (it) {
            const narc = it.category === 'narcotics', qt = v.quality.find((t) => s.quality >= t.min) || v.quality[v.quality.length - 1], tier = v.tiers[s.tier], bl = v.bagLevels[s.bag];
            const base = it.value * s.qty, qm = narc ? qt.mult : 1, now = (d.base[it.category] || 0) * d.market[it.category] * (d.sat[it.category] / 100), ib = (d.itemBonus && d.itemBonus[it.name]) || 1;
            const refuse = narc && d.minQuality && s.quality < d.minQuality, total = refuse ? 0 : base * qm * now * (1 + tier.bonus) * (1 + bl.percent / 100) * ib * ev.dealer, n = Math.max(1, Math.ceil((it.units * s.qty) / v.capacity)), P = v.police.dealer;
            const risk = clamp(Math.min(P.max, (P.base + P.perBag * n + P.perHeat * s.heat + P.perWitness * Math.min(15, s.wit)) * d.risk) * ev.police, 0, 1);
            left = `<div class="form">${sel('dealer', 'Dealer', v.dealers.map((x) => [x.id, x.label]))}${sel('item', 'Item', v.stash.map((x) => [x.name, x.label]))}${rng('qty', 'How many', 50, '', 1)}${narc ? rng('quality', 'Quality', 100, '%') : '<div></div>'}${sel('tier', 'Rep with him', v.tiers.map((t, i) => [i, t.name]))}${sel('bag', 'Bag level', v.bagLevels.map((t, i) => [i, t.label]))}${rng('heat', 'Player heat', v.heatMax)}${rng('wit', 'Locals watching', 15)}</div>
                ${line(`${s.qty}x ${esc(it.label)} at ${money(it.value)}`, money(base))}${narc ? line(`Quality: ${esc(qt.label)}`, `x ${qm.toFixed(2)}`) : ''}${line(`${esc(d.label)} pays now (market and demand included)`, `x ${now.toFixed(2)}`)}${line(`Rep: ${esc(tier.name)}`, `+${pct(tier.bonus)}`)}${line(`Bag level: ${esc(bl.label)}`, `+${bl.percent}%`)}${ib !== 1 ? line('His favorite item', `x ${ib.toFixed(2)}`) : ''}${ev.dealer !== 1 ? line('Event', `x ${ev.dealer}`) : ''}
                <div class="sum"><span>${refuse ? `Refused, under ${d.minQuality}%` : 'Player gets'}</span><b>${money(total)}</b></div>${line('Space needed', `${it.units * s.qty} (${n} bag${n > 1 ? 's' : ''})`)}${line('Chance of a police call', pct(risk, 1))}`;
        }
        if (dr) {
            const lv = v.streetLevels[s.level], R = v.refusals, avg = (dr.priceMin + dr.priceMax) / 2, q = (dr.qtyMin + dr.qtyMax) / 2, bs = s.sq < R.lowQuality, cut = s.turf ? v.turfCut : 0;
            const sale = avg * q * (1 + lv.percent / 100) * ev.street * (1 - cut), sn = R.enabled && R.snatch.enabled ? clamp(R.snatch.chance - R.snatch.perLevel * s.level, 0, 1) : 0;
            const no = R.enabled ? (1 - sn) * clamp(R.base + R.perHeat * s.sheat - R.perLevel * s.level + (bs ? R.lowQualityAdd : 0), 0, 0.95) : 0, fight = no * (bs ? R.fightLowQuality : R.fight), P = v.police.street;
            const risk = clamp(Math.min(P.max, P.base + P.perHeat * s.sheat + P.perWitness * Math.min(15, s.swit)) * ev.police, 0, 1), wait = ((v.interval.min + v.interval.max) / 2) * lv.speed;
            right = `<div class="form">${sel('drug', 'Drug', v.street.map((x) => [x.name, x.label]))}${sel('level', 'Street level', v.streetLevels.map((t, i) => [i, t.label]))}${rng('sheat', 'Player heat', v.heatMax)}${rng('swit', 'Locals watching', 15)}${rng('sq', 'Quality', 100, '%')}<div><label class="lab">On someone else's turf</label><label class="sw" style="margin-top:.5em"><input type="checkbox" data-sim="turf"${s.turf ? ' checked' : ''}><i></i></label></div></div>
                ${line('Average price', money(avg))}${line('Average amount per buyer', q)}${line(`Street level: ${esc(lv.label)}`, `+${lv.percent}%`)}${ev.street !== 1 ? line('Event', `x ${ev.street}`) : ''}${cut ? line('Turf cut', `-${pct(cut)}`) : ''}
                <div class="sum"><span>Average sale</span><b>${money(sale)}</b></div>${line('Buyer every', `about ${Math.round(wait)}s`)}${line('Buyer says no', pct(no, 1))}${line('Turns into a fight', pct(fight, 1))}${line('Grabs it and runs', pct(sn, 1))}${line('Chance of a police call per sale', pct(risk, 1))}`;
        }
        return intro('Works out a deal with today\'s prices and your current settings. Nothing is sold. Use it to check a change before players feel it.') + `<div class="cols c2">${card('Bag to a dealer', left)}${card('Sale on the street', right)}</div>`;
    }

    /* ---------- logs, changes, health ---------- */
    function logRows(v) {
        const u = A.ui, q = u.lq.toLowerCase();
        return u.log === 'payouts' ? v.ledger.filter((l) => (!u.lkind || l.kind === u.lkind) && (!q || `${l.name} ${l.detail || ''} ${l.fenceLabel || ''}`.toLowerCase().includes(q))) : v.actions.filter((l) => !q || `${l.by} ${l.action}`.toLowerCase().includes(q));
    }
    function logs(v) {
        const u = A.ui, rows = logRows(v), pay = u.log === 'payouts';
        return `<div class="top">${seg('log', [['payouts', 'Payouts'], ['actions', 'Panel changes']], u.log)}${pay ? `<select class="in" id="lK" data-chg="lkind">${opts([['', 'Every type'], ...Object.entries(KIND)], u.lkind)}</select>` : ''}<input class="in" id="lQ" data-in="lq" placeholder="Search" value="${esc(u.lq)}"><span class="sp"></span>${pay ? chip(`${money(rows.reduce((a, l) => a + Number(l.amount), 0))} shown`, 'green') : ''}${btn('Copy as CSV', 'csv', [], 'sm', 'copy')}</div>` +
        card(pay ? 'Payouts' : 'Who changed what', rows.length ? (pay ? table(['Player', 'From', 'What', '>Amount', '>When'], rows.slice(0, 200).map(ledgerRow)) : table(['Who', 'What', '>When'], rows.slice(0, 200).map((a) => `<tr><td>${esc(a.by || 'server')}</td><td class="dim">${esc(a.action)}</td><td class="r dim">${when(a.time)}</td></tr>`))) : empty('clock-rotate-left', 'No match.'), `<small>${rows.length > 200 ? 'Newest 200' : rows.length} of the last ${pay ? v.ledger.length : v.actions.length}</small>`);
    }
    const show = (x) => (x === true ? 'On' : x === false ? 'Off' : x == null ? 'None' : esc(x));
    function changes(v) {
        return intro('Everything that differs from config.lua. These are saved in the database and survive restarts. Export them before a big change, or to copy the setup to another server.') +
        `<div class="top">${btn('Export', 'export', [], '', 'file-export')}${btn('Import', 'import', [], '', 'file-import')}<span class="sp"></span>${v.length ? btn('Reset everything', 'resetAll', [v.length], 'danger', 'rotate-left') : ''}</div>` +
        card('Changes', v.length ? table(['Setting', 'Where', 'Now', 'config.lua', 'By', 'When', '>'], v.map((c) => `<tr><td>${esc(c.label)}</td><td class="dim">${esc(c.where)}</td><td>${chip(typeof c.value === 'boolean' ? (c.value ? 'On' : 'Off') : c.value, 'teal')}</td><td class="dim">${c.group === 'items' || c.group === 'drops' || c.value === 'Moved' ? '-' : show(c.default)}</td><td class="dim">${esc(c.by || '-')}</td><td class="dim">${c.time ? when(c.time) : '-'}</td><td><div class="acts">${btn('Reset', 'resetOne', [c.path, c.label], 'sm')}</div></td></tr>`)) : empty('floppy-disk', 'Everything is as written in config.lua.'), `<small>${v.length}</small>`);
    }
    function health(v) {
        const L = { ok: ['check', 'green'], warn: ['exclamation', 'amber'], bad: ['xmark', 'red'], info: ['info', ''] }, order = { bad: 0, warn: 1, info: 2, ok: 3 }, n = (l) => v.filter((x) => x.level === l).length;
        return `<div class="tiles">${tile('Broken', n('bad'), n('bad') ? 'Fix these first' : 'Nothing')}${tile('Worth a look', n('warn'), '', n('warn') ? 'warn' : '')}${tile('Fine', n('ok'))}</div>` + card('Checks', [...v].sort((a, b) => order[a.level] - order[b.level]).map((x) => `<div class="att" style="cursor:default"><span class="tile-ic sm ${L[x.level][1]}">${fa(L[x.level][0])}</span><span>${esc(x.label)}<small>${esc(x.detail)}</small></span></div>`).join(''), btn('Run again', 'reload', [], 'sm', 'rotate'));
    }

    /* ---------- settings ---------- */
    function unitText(f, u, v) {
        v = Number(v);
        if (u === 'pct') return pct(v, 2).replace(/(\.\d)0%/, '$1%');
        if (u === 'x') return 'times';
        if (u === '$') return money(v);
        if (u === 'ms') return `ms = ${(v / 1000).toFixed(1).replace('.0', '')}s`;
        if (u === 's') return v >= 60 ? `s = ${span(v)}` : 'sec';
        return { min: 'min', m: 'm', pts: 'points', q: '% quality', '%': '%', n: '' }[u] || '';
    }
    function fieldRow(f) {
        const [, text, unit] = hint(f.path), v = f.value === false || f.value == null ? 0 : f.value;
        const ctl = f.type === 'bool' ? `<label class="sw"><input type="checkbox" data-set="${f.path}"${f.value ? ' checked' : ''}><i></i></label>` : f.type === 'color' ? `<input type="color" class="in" data-set="${f.path}" value="${esc(f.value || '#08afa2')}">` : f.type === 'select' ? `<select class="in" data-set="${f.path}">${opts(f.options.map((o) => [o, o]), f.value)}</select>` : `<input class="in" type="number" id="set_${esc(f.path)}" data-set="${f.path}" min="${f.min}" max="${f.max}" step="${f.step}" value="${v}"><span class="un">${esc(unitText(f, unit, v))}</span>`;
        const range = f.type === 'int' || f.type === 'number' ? ` From ${num(f.min)} to ${num(f.max)}.` : '';
        return `<div class="set${f.overridden ? ' changed' : ''}${A.ui.found === f.path ? ' found' : ''}" data-path="${esc(f.path)}" title="${esc(f.path)}"><div><b>${esc(f.label)}</b><p>${esc(text || '')}${range}${f.overridden ? ` <i>config.lua: ${show(f.default)}</i>` : ''}</p></div><div class="ctl">${ctl}<button class="rs${f.overridden ? ' on' : ''}" title="Back to config.lua"${attr('reset', [f.path])}>${fa('rotate-left')}</button></div></div>`;
    }
    const sectionCard = (s, fields) => card(s.label, `<div class="sets">${fields.map(fieldRow).join('')}</div>`, fields.some((f) => f.overridden) ? btn('Reset section', 'resetSec', [s.label, s.fields.filter((f) => f.overridden).map((f) => f.path)], 'sm') : `<small>${fields.length} settings</small>`);
    function settings(g) {
        const u = A.ui, q = u.sq.toLowerCase();
        const html = g.sections.map((s) => { const l = s.fields.filter((f) => (!u.changed || f.overridden) && (!q || `${s.label} ${f.label} ${f.path} ${hint(f.path)[1] || ''}`.toLowerCase().includes(q))); return l.length ? sectionCard(s, l) : ''; }).join('');
        return intro(`${SET_ABOUT[g.id] || ''} Changes save right away for everyone and survive restarts.`) + `<div class="top"><input class="in" id="sQ" data-in="sq" placeholder="Search these settings" value="${esc(u.sq)}">${seg('changed', [[false, 'All'], [true, 'Changed only']], u.changed)}</div>${html || empty('sliders', u.changed ? 'Nothing changed here.' : 'No match.')}`;
    }

    /* ---------- modals ---------- */
    function modal(m) { A.modal = m; drawModal(); side(); }
    function closeModal() { A.modal = null; $('adModal').classList.add('hidden'); $('adModal').innerHTML = ''; side(); }
    function drawModal() {
        const m = A.modal, box = $('adModal'), body = box.querySelector('.scroll'), top = body ? body.scrollTop : 0;
        box.classList.remove('hidden');
        if (m.kind === 'find') box.innerHTML = findHtml(m);
        else if (m.kind === 'pick') box.innerHTML = pickHtml(m);
        else {
            const f = (m.fields || []).map((x) => { const v = x.value ?? '';
                const el = x.type === 'select' ? `<select class="in" id="m_${x.k}">${opts(x.options, v)}</select>` : x.type === 'textarea' ? `<textarea class="in" id="m_${x.k}" placeholder="${esc(x.ph || '')}" maxlength="${x.max || 400000}">${esc(v)}</textarea>` : `<input class="in" id="m_${x.k}" type="${x.type || 'text'}" value="${esc(v)}" placeholder="${esc(x.ph || '')}"${x.min != null ? ` min="${x.min}"` : ''}${x.step ? ` step="${x.step}"` : ''}${x.type === 'number' ? '' : ` maxlength="${x.max || 300}"`}>`;
                return `<div class="${x.full || x.type === 'textarea' ? 'full' : ''}"><label class="lab">${esc(x.label)}</label>${el}${x.hint ? `<p class="fh">${esc(x.hint)}</p>` : ''}</div>`; }).join('');
            box.innerHTML = `<div class="modal"><header><span class="mark"></span><h2>${esc(m.title)}</h2></header>${m.text ? `<div class="tx">${esc(m.text)}</div>` : ''}${m.seg ? `<div class="tx">${seg('mseg', m.seg.list, m.seg.cur)}</div>` : ''}${f ? `<div class="form scroll">${f}</div>` : ''}<footer>${btn(m.ok ? 'Cancel' : 'Done', 'mclose')}${m.ok ? btn(m.ok, 'mok', [], m.danger ? 'danger' : 'primary') : ''}</footer></div>`;
        }
        const foc = box.querySelector('input:not([type=checkbox]), textarea, select');
        if (foc && !m.focused) { foc.focus(); if (foc.select && m.kind !== 'find') foc.select(); }
        const nb = box.querySelector('.scroll'); if (nb) nb.scrollTop = top;
    }
    const mval = () => { const o = {}; (A.modal.fields || []).forEach((x) => { const el = $('m_' + x.k); o[x.k] = x.type === 'number' ? Number(el.value) : el.value; }); return o; };
    const ask = (title, text, ok, fn) => modal({ title, text, ok, danger: true, fn });

    /* find anything */
    function findList(q) {
        q = q.trim().toLowerCase();
        const out = [], add = (icon, l, sub, run) => out.push({ icon, l, sub, run }), has = (...s) => !q || s.join(' ').toLowerCase().includes(q);
        Object.entries(PAGES).forEach(([id, p]) => { if (has(p.l, p.g)) add(p.i, p.l, 'Page', () => go(id)); });
        if (q) {
            A.data.players.forEach((p) => { if (has(p.name, p.identifier) || String(p.src) === q) add('user', p.name, `Player, ID ${p.src}`, () => { go('players'); ACT.player(p.src); }); });
            A.data.dealers.forEach((d) => { if (has(d.label, d.place)) add('user-secret', d.label, `Dealer, ${d.place || ''}`, () => { go('dealers'); ACT.dealer(d.id); }); });
            eachField((f, s, g) => { if (g.id !== 'access' && has(f.label, s.label, f.path, hint(f.path)[1] || '')) add('sliders', f.label, `${g.label} / ${s.label}`, () => { go('g:' + g.id); A.ui.changed = false; A.ui.found = f.path; render(); const el = document.querySelector('.set.found'); if (el) el.scrollIntoView({ block: 'center' }); }); });
        }
        groups().filter((g) => g.id !== 'access').forEach((g) => { if (has(g.label, 'settings')) add(SET_ICON[g.id] || 'gear', g.label, 'Settings', () => go('g:' + g.id)); });
        return out.slice(0, 40);
    }
    function findHtml(m) {
        m.list = findList(m.q); m.i = Math.min(m.i, Math.max(0, m.list.length - 1));
        return `<div class="modal wide" style="align-self:start;margin-top:5%"><header>${fa('magnifying-glass')}<input class="in" id="fQ" placeholder="A page, player, dealer or setting" value="${esc(m.q)}"></header><div class="finds scroll">${m.list.map((x, i) => `<button class="find${i === m.i ? ' on' : ''}"${attr('find', [i])}><span class="tile-ic sm">${fa(x.icon)}</span><div>${esc(x.l)}<small>${esc(x.sub)}</small></div></button>`).join('') || empty('magnifying-glass', 'No match.')}</div></div>`;
    }
    /* item picker */
    function pickHtml(m) {
        const v = A.view.items, used = new Set([...v.street, ...v.stash].map((x) => x.name)), q = m.q.toLowerCase();
        const list = (v.all || A.allItems || []).filter((i) => !q || i.name.toLowerCase().includes(q) || (i.label || '').toLowerCase().includes(q)).slice(0, 100);
        return `<div class="modal wide"><header><span class="mark"></span><h2>Pick an item</h2>${btn('Cancel', 'mclose', [], 'sm')}</header><div style="padding:1.2em 1.55em"><input class="in" id="kQ" placeholder="Search every item in ox_inventory" value="${esc(m.q)}"></div><div class="picks scroll">${list.map((i) => `<button class="pick${used.has(i.name) ? ' used' : ''}"${attr('picked', [i.name])}>${pic(i.image, i.name)}<b>${esc(i.label)}</b><small>${esc(i.name)}${used.has(i.name) ? ' · in use' : ''}</small></button>`).join('') || empty('box', 'No match.')}</div></div>`;
    }
    function newItem(it, kind) {
        const n = (k, label, value, h) => ({ k, label, value, type: 'number', min: 0, hint: h });
        modal({ title: `Add ${it.label}`, ok: 'Add item', seg: { list: [['street', 'Street drug'], ['stash', 'Stash bag item']], cur: kind }, item: it,
            fields: kind === 'street' ? [n('priceMin', 'Lowest price', 40), n('priceMax', 'Highest price', 60), n('qtyMin', 'Fewest per buyer', 1), n('qtyMax', 'Most per buyer', 3), n('xp', 'Street XP', 15, 'Points per sale. The first level needs 1,000.')]
                : [{ k: 'category', label: 'Category', type: 'select', options: A.view.items.categories.map((c) => [c.id, c.label]) }, n('value', 'Value each', 500, 'Dealers multiply this by their rate.'), n('units', 'Bag space', 1)],
            fn: async (d) => { const r = await call('itemSave', kind, it.name, { label: it.label, ...d }); if (!r.ok) return say(r.b || 'Could not add it.', true); setItems(r.b); say(`${it.label} added.`); render(); return true; } });
    }
    const setItems = (v) => { v.all = A.allItems; A.view.items = v; };

    /* ---------- actions ---------- */
    const pid = () => (A.player.online ? A.player.src : A.player.identifier);
    async function act(p, done, after) { const r = await p; if (r.ok) { if (after) after(r.b); if (done) say(done); render(); return true; } say(r.b || 'That did not work.', true); return false; }
    const pa = (msg, ...a) => act(call('playerAction', pid(), ...a), msg, (b) => { A.player = b; });
    const inView = (tab) => (b) => { A.view[tab] = b; };
    const saved = { heat: 'Heat set.', streetxp: 'Street points set.', bagxp: 'Bag points set.' };

    async function saveRow(key) {
        const [kind, id] = [key.slice(0, key.indexOf(':')), key.slice(key.indexOf(':') + 1)], d = A.drafts[key] || {};
        if (kind === 'zone') {
            const z = A.view.turf.zones.find((x) => x.id === id), cut = 'cut' in d ? d.cut : z.cut != null ? Math.round(z.cut * 100) : '';
            const r = await call('zoneSave', id, { label: d.label ?? z.label, radius: Number(d.radius ?? z.radius), hotspot: !!(d.hotspot ?? z.hotspot), owner: d.owner ?? (z.owner || ''), cut: cut === '' ? false : Number(cut) / 100 });
            if (r.ok) A.view.turf.zones = r.b;
            if (r.ok) delete A.drafts[key];
            return r;
        }
        const o = { ...A.view.items[kind].find((x) => x.name === id), ...d };
        ['priceMin', 'priceMax', 'qtyMin', 'qtyMax', 'xp', 'value', 'units'].forEach((k) => { if (k in o) o[k] = o[k] === '' ? null : Number(o[k]); });
        const r = await call('itemSave', kind, id, o);
        if (r.ok) { setItems(r.b); delete A.drafts[key]; }
        return r;
    }
    async function saveAll() {
        const keys = Object.keys(A.drafts);
        if (!keys.length) return say('Nothing to save.', true);
        let n = 0, err = null;
        for (const k of keys) { const r = await saveRow(k); if (r.ok) n++; else err = r.b || 'Could not save.'; }
        if (n) say(`${n} saved.`);
        if (err) say(err, true);
        render();
    }
    const afterReset = async (r, msg) => { if (!r.ok) return say(r.b || 'That did not work.', true); if (r.b && r.b.schema) A.data.schema = r.b.schema; say(msg); A.view.items = null; load(); return true; };

    const ACT = {
        tab: go, reload: load,
        back: () => { A.player = null; A.dealer = null; $('adBody').scrollTop = 0; render(); },
        // players
        async player(id) {
            const r = await call('player', id);
            if (!r.ok) return say('Player not found.', true);
            A.tab = 'players'; A.dealer = null; A.player = r.a; $('adBody').scrollTop = 0; render();
        },
        who: (w) => { A.ui.who = w; if (w === 'all') search(); else render(); },
        pa: (a, x) => pa('Done.', a, x),
        pset: (k) => pa(saved[k], k, Number($('pv_' + k).value)),
        prep: (id) => pa('Rep set.', 'rep', id, Number($('rep_' + id).value) || 0),
        prepall: () => modal({ title: 'Rep with every dealer', ok: 'Set all', fields: [{ k: 't', label: 'Tier', type: 'select', full: true, options: A.player.tiers.map((t) => [t.points, `${t.name} (${t.points})`]) }], fn: (d) => pa('Rep set everywhere.', 'repall', Number(d.t)) }),
        pcancel: () => ask('Cancel these orders?', `Every open order for ${A.player.name} is cancelled.`, 'Cancel orders', () => pa('Orders cancelled.', 'requests')),
        ptake: () => ask('Take this stash bag?', `${A.player.name} loses the bag and everything in it, worth ${money(A.player.carrying.value)}.`, 'Take it', () => pa('Bag taken.', 'takebag')),
        pwipe: () => ask('Wipe this progress?', `${A.player.name} goes back to zero on both levels, all rep and heat. This cannot be undone.`, 'Wipe', () => pa('Progress wiped.', 'wipe')),
        pban: () => modal({ title: `Block ${A.player.name}?`, text: 'No selling, laundering, credit, drops or pickups until you unblock this player.', ok: 'Block', danger: true, fields: [{ k: 'r', label: 'Reason', full: true, max: 160, hint: 'Only staff see this.' }], fn: (d) => pa('Blocked.', 'ban', d.r) }),
        ptext: () => modal({ title: `Text ${A.player.name}`, ok: 'Send', fields: [{ k: 'f', label: 'From', type: 'select', full: true, options: A.data.dealers.map((d) => [d.id, d.label]) }, { k: 'm', label: 'Message', type: 'textarea', max: 300 }], fn: (d) => pa('Sent.', 'text', d.f, d.m) }),
        cool1: (src) => act(call('playerAction', src, 'heat', 0), 'Heat cleared.', () => { const p = A.data.players.find((x) => x.src === src); if (p) p.heat = 0; }),
        coolAll: (w) => act(call('coolAll', w), w === 'players' ? 'Everyone is cool.' : 'Every dealer is cool.', (b) => Object.assign(A.data, b)),
        // dealers
        async dealer(id) { A.tab = 'dealers'; A.player = null; A.dealer = id; A.view.dealer = null; $('adBody').scrollTop = 0; render(); const r = await call('dealer', id); if (r.ok && A.dealer === id) { A.view.dealer = r.a; render(); } },
        da: (id, a, x) => act(call('dealerAction', id, a, x), 'Done.', (b) => { A.data.dealers = b; }),
        dheat: (id) => ACT.da(id, 'heat', Number($('dv_heat').value)),
        ddark: (id) => ACT.da(id, 'offline', Number($('dv_dark').value) || 10),
        dmove: (id) => modal({ title: `Move ${dealerOf(id).label} here?`, text: 'He comes to the exact spot you are standing on, facing the way you face. It saves right away, and you can put him back later.', ok: 'Move him', fn: () => ACT.da(id, 'move') }),
        dtext: (id) => modal({ title: `Text as ${dealerOf(id).label}`, ok: 'Send', fields: [{ k: 'w', label: 'To', type: 'select', full: true, options: [['regulars', 'Online players who dealt with him'], ['all', 'Everyone online']] }, { k: 'm', label: 'Message', type: 'textarea', max: 300, ph: 'Need product tonight. Paying good.' }],
            fn: async (d) => { const r = await call('dealerText', id, d.m, d.w); if (!r.ok) return say(r.b, true); say(r.b ? `Sent to ${r.b} player${r.b === 1 ? '' : 's'}.` : 'Nobody online to text.', !r.b); return true; } }),
        goto: async (x, y, z) => { const r = await call('goto', x, y, z); say(r.ok ? 'Teleported.' : 'Could not teleport.', !r.ok); },
        gps: (x, y) => { post('adminWaypoint', { x, y }); say('GPS set.'); },
        // orders, fronts, drops, payouts, bags
        orderAdd: async (src) => {
            if (!A.data.players.length) return say('Nobody online.', true);
            const v = A.view.sim || (await call('sim')).a; if (!v) return say('Could not load the items.', true);
            modal({ title: 'New order', ok: 'Send order', fields: [{ k: 'target', label: 'Player', type: 'select', options: A.data.players.map((p) => [p.src, p.name]), value: src }, { k: 'fence', label: 'Dealer', type: 'select', options: A.data.dealers.map((d) => [d.id, d.label]) }, { k: 'item', label: 'Wants', type: 'select', options: v.stash.map((i) => [i.name, i.label]) }, { k: 'qty', label: 'How many', type: 'number', value: 3, min: 1 }, { k: 'mult', label: 'Pays', type: 'number', value: 1.5, min: 1, step: 0.1, hint: '1.5 = 50% more than normal.' }, { k: 'minutes', label: 'Minutes', type: 'number', value: 30, min: 1 }],
                fn: (d) => act(call('orderAdd', d), 'Order sent.', inView('orders')) });
        },
        oa: (id, a, m) => act(call('orderAction', id, a, m), 'Done.', inView('orders')),
        ocancel: (id, n) => ask('Cancel this order?', `${n} gets a text that the dealer doesn't need it anymore.`, 'Cancel order', () => ACT.oa(id, 'cancel')),
        fa: (id, a, m) => act(call('frontAction', id, a, m), 'Done.', inView('fronts')),
        fforgive: (id, n, m) => ask('Forgive this debt?', `${n} no longer owes ${money(m)} and keeps the product.`, 'Forgive', () => ACT.fa(id, 'forgive')),
        dropCancel: (id, n) => ask('Cancel this drop?', `If ${n} already left the bag, it is gone and nothing gets paid.`, 'Cancel drop', () => act(call('dropCancel', id), 'Drop cancelled.', inView('drops'))),
        spotAdd: () => act(call('dropSpotAdd', $('spotL').value || undefined), 'Spot added.', inView('drops')),
        spotDel: (i, n) => ask('Remove this spot?', `Dealers stop using ${n}.`, 'Remove', () => act(call('dropSpotRemove', i), 'Spot removed.', inView('drops'))),
        stakeEnd: (k, by) => act(call('stakeoutEnd', k, by), 'Stakeout ended.', inView('police')),
        payNow: (id) => act(call('payoutAction', id, 'now'), 'Paid.', inView('payouts')),
        payCancel: (id, n, m) => ask('Cancel this payout?', `${n} never gets the ${money(m)}.`, 'Cancel payout', () => act(call('payoutAction', id, 'cancel'), 'Payout cancelled.', inView('payouts'))),
        bagw: (w) => { A.ui.bags = w; render(); },
        bagDel: (id, m) => ask('Delete this bag?', `The bag and everything in it is gone, worth ${money(m)}.`, 'Delete', () => act(call('bagDelete', id), 'Bag deleted.', inView('bags'))),
        // items
        ikind: (k) => { A.ui.ikind = k; render(); },
        isave: async (key) => { const r = await saveRow(key); say(r.ok ? 'Saved.' : r.b || 'Could not save.', !r.ok); render(); },
        saveAll,
        ireset: (k, n, l) => act(call('itemReset', k, n), `${l} is back to config.lua.`, (b) => { delete A.drafts[`${k}:${n}`]; setItems(b); }),
        iremove: (k, n, l) => ask(`Remove ${l}?`, k === 'street' ? 'Players can no longer sell it on the street. The item itself stays in the game.' : 'It no longer goes in stash bags and dealers stop buying it. The item itself stays in the game.', 'Remove', () => act(call('itemRemove', k, n), `${l} removed.`, (b) => { delete A.drafts[`${k}:${n}`]; setItems(b); })),
        itemAdd: () => modal({ kind: 'pick', q: '' }),
        picked: (n) => newItem((A.allItems || []).find((i) => i.name === n), 'street'),
        mseg: (k) => newItem(A.modal.item, k),
        scale: () => modal({ title: 'Change all prices', text: 'Raises or lowers every price in one list. Each item can still be changed or reset after.', ok: 'Change prices', fields: [{ k: 'k', label: 'List', type: 'select', options: [['street', 'Street drugs'], ['stash', 'Stash bag items']] }, { k: 'p', label: 'Percent', type: 'number', value: 10, hint: '10 = 10% more. -10 = 10% less.' }], fn: (d) => act(call('itemScale', d.k, d.p), 'Prices changed.', setItems) }),
        // turf
        tview: (w) => { A.ui.turf = w; $('adBody').scrollTop = 0; render(); },
        zoom: (f) => ZoneMap.zoom(f),
        zmap: (id) => { A.ui.turf = 'map'; A.ui.zsel = id; const z = A.view.turf.zones.find((x) => x.id === id); render(); ZoneMap.focus(z.points || ZoneMap.circle(z, 8)); },
        zme: async () => { const p = await findMe(); if (p && p.x != null) ZoneMap.focus([p]); else say('Could not find you.', true); },
        znew: () => { A.ui.zsel = null; ZoneMap.S.draw = { id: null, points: [], label: '', owner: '', cut: '', hotspot: false }; render(); },
        zshape: (id) => { const z = A.view.turf.zones.find((x) => x.id === id), pts = z.points ? z.points.map((p) => ({ ...p })) : ZoneMap.circle(z, 8); delete A.drafts[`zone:${id}`]; ZoneMap.S.draw = { id, points: pts, label: z.label, owner: z.owner || '', cut: z.cut != null ? Math.round(z.cut * 100) : '', hotspot: !!z.hotspot }; render(); ZoneMap.focus(pts); },
        zundo: () => { ZoneMap.S.draw.points.pop(); render(); },
        zhere: async () => { const p = await findMe(), d = ZoneMap.S.draw; if (!p || p.x == null || !d) return say('Could not find you.', true); if (d.points.length >= 40) return say('A zone can have up to 40 points.', true); d.points.push({ x: Math.round(p.x * 10) / 10, y: Math.round(p.y * 10) / 10 }); render(); },
        zcancel: () => { ZoneMap.S.draw = null; render(); },
        zfinish: async () => {
            const d = ZoneMap.S.draw;
            if (d.points.length < 3) return say('A zone needs at least 3 points.', true);
            if (d.busy) return;
            d.busy = true;
            const r = await call('zoneDraw', d.id || false, d.points, { label: d.label || `Zone ${A.view.turf.zones.length + 1}`, owner: d.owner, cut: d.cut === '' ? false : Number(d.cut) / 100, hotspot: d.hotspot });
            d.busy = false;
            if (!r.ok) return say(r.b || 'Could not save.', true);
            A.view.turf.zones = r.b.zones; A.ui.zsel = r.b.id; ZoneMap.S.draw = null; say('Zone saved.'); render();
        },
        zgoto: async (id) => { const r = await call('zoneGoto', id); say(r.ok ? 'Teleported.' : r.b || 'Could not teleport.', !r.ok); if (r.ok) setTimeout(findMe, 3000); },
        zoutline: (id) => { const z = A.view.turf.zones.find((x) => x.id === id); post('adminOutline', { points: z.points || ZoneMap.circle(z, 24) }); say('The edge shows in game for a minute. Right Shift hides the panel.'); },
        zsave: (id) => ACT.isave(`zone:${id}`),
        zmove: (id, n) => modal({ title: `Move ${n} here?`, text: 'The middle of the zone goes to where you are standing.', ok: 'Move it', fn: () => act(call('zoneSave', id, { moveHere: true }), 'Zone moved.', (b) => { A.view.turf.zones = b; }) }),
        zclear: (id, n, m) => ask('Empty the turf money?', `The ${money(m)} waiting in ${n} is deleted. The owners don't get it.`, 'Empty it', () => act(call('zoneSave', id, { clearBalance: true }), 'Emptied.', (b) => { A.view.turf.zones = b; })),
        zdel: (id, n) => ask(`Remove ${n}?`, 'Players can no longer sell there, and its turf money is gone.', 'Remove zone', () => act(call('zoneRemove', id), 'Zone removed.', (b) => { delete A.drafts[`zone:${id}`]; A.view.turf.zones = b; })),
        zadd: () => act(call('zoneAdd', $('zL').value || 'Zone', Number($('zR').value) || 40, $('zH').checked), 'Zone added.', (b) => { A.view.turf.zones = b; }),
        // events
        preset: (i) => { A.ui.ev = { ...A.ui.ev, label: PRESETS[i][0], ...PRESETS[i][2] }; render(); },
        evStart: () => act(call('eventStart', A.ui.ev), 'Event started.', (b) => { A.data.overview.event = b; }),
        evStop: () => act(call('eventStop'), 'Event ended.', () => { A.data.overview.event = null; }),
        // analytics, logs
        days: (d) => { A.ui.days = d; load(); }, src: (s) => { A.ui.src = s; render(); }, log: (l) => { A.ui.log = l; render(); },
        csv: () => { const rows = logRows(A.view.logs), q = (x) => `"${String(x ?? '').replace(/"/g, '""')}"`; copy((A.ui.log === 'payouts' ? [['player', 'type', 'dealer', 'detail', 'amount', 'time'], ...rows.map((l) => [l.name, l.kind, l.fenceLabel, l.detail, l.amount, new Date(l.time * 1000).toISOString()])] : [['by', 'action', 'time'], ...rows.map((l) => [l.by, l.action, new Date(l.time * 1000).toISOString()])]).map((r) => r.map(q).join(',')).join('\n'), `${rows.length} rows copied.`); },
        // settings
        changed: (c) => { A.ui.changed = c; render(); },
        reset: async (path) => { const f = field(path), r = await call('reset', path); if (!r.ok) return say('Could not reset it.', true); f.value = r.b; f.overridden = false; say(`${f.label} is back to config.lua.`); render(); },
        resetSec: (l, paths) => ask(`Reset ${l}?`, `${paths.length} setting${paths.length > 1 ? 's go' : ' goes'} back to config.lua.`, 'Reset', async () => afterReset(await call('resetMany', paths), 'Section reset.')),
        resetOne: async (path, l) => afterReset(await call('resetMany', [path]), `${l} is back to config.lua.`),
        resetAll: (n) => ask('Reset everything?', `All ${n} changes are deleted and every setting, item and position goes back to config.lua. Export first if you might want them back.`, 'Reset everything', async () => { const r = await call('reset', '*'); return afterReset(r.ok ? await call('resetMany', []) : r, 'Everything is back to config.lua.'); }),
        export: async () => { const r = await call('export'); if (!r.ok) return say('Could not export.', true); modal({ title: 'Export', text: 'Keep this text somewhere safe. Paste it into Import to get these settings back.', fields: [{ k: 'x', label: 'Settings', type: 'textarea', value: r.a }] }); copy(r.a, 'Copied to the clipboard.'); },
        import: () => modal({ title: 'Import', text: 'Settings in the text replace the current ones. Everything is checked first, and lines that don\'t fit are skipped.', ok: 'Import', fields: [{ k: 'x', label: 'Settings', type: 'textarea', ph: 'Paste an export' }], fn: async (d) => { const r = await call('import', d.x); return afterReset(r, r.ok ? `${r.b.done} imported${r.b.skipped ? `, ${r.b.skipped} skipped` : ''}.` : ''); } }),
        // modal
        mclose: closeModal,
        mok: async () => { const m = A.modal, d = mval(); if (m.busy) return; m.busy = true; const ok = await m.fn(d); m.busy = false; if (ok && A.modal === m) closeModal(); },
        find: (i) => { const x = A.modal.list[i]; closeModal(); if (x) x.run(); },
    };
    function copy(text, msg) {
        const t = document.createElement('textarea'); t.value = text; document.body.appendChild(t); t.select();
        const ok = document.execCommand('copy'); t.remove(); say(ok ? msg : 'Could not copy.', !ok);
    }
    let searchNo = 0;
    async function search() { const n = ++searchNo; render(); const r = await call('search', A.ui.q, A.ui.sort); if (n === searchNo && r.ok) { A.view.search = r.a; render(); } }

    /* ---------- inputs ---------- */
    const CHG = {
        sort: (el) => { A.ui.sort = el.value; search(); }, lkind: (el) => { A.ui.lkind = el.value; render(); },
        reptier: (el) => { $('rep_' + el.dataset.id).value = el.value; },
        denable: (el) => ACT.da(el.dataset.id, 'enable', el.checked),
    };
    async function setValue(el) {
        const f = field(el.dataset.set), v = el.type === 'checkbox' ? el.checked : el.type === 'number' ? Number(el.value) : el.value;
        if (el.type === 'number' && el.value === '') { el.value = f.value || 0; return; }
        const r = await call('set', f.path, v);
        if (r.ok) { f.value = r.b; f.overridden = true; say(`${f.label} saved.`); if (/^Fences\./.test(f.path)) refresh(true); } else say(r.b || 'Invalid value.', true);
        render();
    }
    const root = $('admin');
    root.addEventListener('click', (e) => {
        const el = e.target.closest('[data-act]');
        if (el && root.contains(el)) { ACT[el.dataset.act](...JSON.parse(el.dataset.args)); return; }
        if (e.target.id === 'adModal') closeModal();
    });
    root.addEventListener('change', (e) => {
        const el = e.target, d = el.dataset;
        if (d.set) setValue(el);
        else if (d.chg) CHG[d.chg](el);
        else if (d.dz && ZoneMap.S.draw) ZoneMap.S.draw[d.dz] = el.type === 'checkbox' ? el.checked : el.value;
        else if (d.row && (el.tagName === 'SELECT' || el.type === 'checkbox')) { edit(el); render(); }
        else if (d.sim && (el.tagName === 'SELECT' || el.type === 'checkbox')) { A.ui.sim[d.sim] = el.type === 'checkbox' ? el.checked : ['tier', 'bag', 'level'].includes(d.sim) ? Number(el.value) : el.value; render(); }
        else if (d.ev) A.ui.ev[d.ev] = el.type === 'checkbox' ? el.checked : el.type === 'text' ? el.value : Number(el.value);
    });
    function edit(el) { const { row, k } = el.dataset; (A.drafts[row] = A.drafts[row] || {})[k] = el.type === 'checkbox' ? el.checked : el.value; }
    let typing = null;
    root.addEventListener('input', (e) => {
        const el = e.target, d = el.dataset;
        if (d.out) $(d.out).textContent = el.value + (d.suf || '');
        if (d.row && el.tagName === 'INPUT' && el.type !== 'checkbox') {
            edit(el);
            const row = el.closest('.irow, tr'), all = $('saveAll');
            if (row) row.classList.add('dirty');
            else { const b = el.closest('.z-bl').querySelector('[data-act=zsave]'); if (b) b.classList.add('primary'); }
            if (all) { all.classList.remove('hidden'); all.lastChild.textContent = `Save ${Object.keys(A.drafts).length} edits`; }
        }
        if (d.dz && el.type !== 'checkbox' && ZoneMap.S.draw) ZoneMap.S.draw[d.dz] = el.value;
        if (d.ev && el.type !== 'checkbox') A.ui.ev[d.ev] = el.type === 'text' ? el.value : Number(el.value);
        if (d.sim && el.type === 'range') { A.ui.sim[d.sim] = Number(el.value); el.nextElementSibling.textContent = el.value; clearTimeout(typing); typing = setTimeout(() => { if (!dragging) render(); }, 60); }
        if (d.in) { A.ui[d.in] = el.value; if (d.in === 'q' && A.ui.who === 'all') { clearTimeout(typing); typing = setTimeout(search, 250); } else render(); }
        if (el.id === 'fQ') { A.modal.q = el.value; A.modal.i = 0; redraw('fQ'); }
        if (el.id === 'kQ') { A.modal.q = el.value; redraw('kQ'); }
    });
    function redraw(id) { const pos = $(id).selectionStart; A.modal.focused = true; drawModal(); const n = $(id); n.focus(); n.setSelectionRange(pos, pos); }
    let dragging = false;      // redrawing under a slider would drop it, so the simulator waits for the release
    root.addEventListener('pointerdown', (e) => { dragging = e.target.type === 'range'; });
    const release = () => { pressed = false; if (waiting) { waiting = false; setTimeout(render, 0); } };
    window.addEventListener('pointerdown', () => { pressed = true; }, true);
    window.addEventListener('pointercancel', release, true);
    window.addEventListener('blur', release);
    window.addEventListener('pointerup', () => { release(); if (dragging) { dragging = false; if (A.tab === 'sim') render(); } });

    /* ---------- refresh, open, close, keys ---------- */
    async function refresh(force) {
        if (!A.open || A.modal || A.hidden) return;
        if (A.tab === 'turf' && A.ui.turf === 'map') findMe();
        const el = document.activeElement, busy = dragging || Object.keys(A.drafts).length || (el && $('adBody').contains(el) && ['INPUT', 'SELECT', 'TEXTAREA'].includes(el.tagName));
        if (!force && (busy || A.player || !['overview', 'dealers', 'players', 'police', 'events'].includes(A.tab))) return;
        const r = await call('refresh');
        if (r.ok && A.open) { Object.assign(A.data, r.a); if (!A.modal) render(); }
    }
    // Right Shift: step out into the game and back, with everything left as it was
    function minimize() { A.hidden = true; root.classList.add('hidden'); document.body.classList.remove('panel-open'); post('adminMinimize'); toast({ type: 'info', icon: 'eye-slash', message: 'Panel hidden. Press Right Shift to come back.', duration: 4000 }); if (PREVIEW) setTimeout(() => window.addEventListener('keydown', (e) => { if (e.code === 'ShiftRight') restore(); }, { once: true }), 100); }
    function restore() { if (!A.open || !A.hidden) return; A.hidden = false; root.classList.remove('hidden'); document.body.classList.add('panel-open'); if (A.tab === 'turf') findMe(); render(); }
    function open(data) {
        A.hidden = false; ZoneMap.S.draw = null;
        A.open = true; A.data = data; A.player = null; A.dealer = null; A.view = {}; A.drafts = {}; A.modal = null; A.tab = 'overview'; resetUi();
        $('adModal').classList.add('hidden');
        document.body.classList.add('panel-open');
        root.classList.remove('hidden');
        render();
        call('items').then((r) => { if (r.ok) A.allItems = r.a.all; });
        clearInterval(A.timer);
        A.timer = setInterval(refresh, 5000);
    }
    function close(notify = true) {
        if (!A.open) return;
        A.open = false;
        clearInterval(A.timer);
        document.body.classList.remove('panel-open');
        root.classList.add('hidden');
        if (notify) post('adminClose');
    }
    $('adClose').onclick = () => close();
    $('adFind').onclick = () => modal({ kind: 'find', q: '', i: 0 });

    window.addEventListener('keydown', (e) => {
        if (!A.open || A.hidden) return;
        const m = A.modal, ctrl = e.ctrlKey || e.metaKey, typingIn = ['INPUT', 'TEXTAREA', 'SELECT'].includes((document.activeElement || {}).tagName);
        if (e.key === 'Escape') { if (m) closeModal(); else if (drawing()) ACT.zcancel(); else if (A.tab === 'turf' && A.ui.turf === 'map' && A.ui.zsel) { A.ui.zsel = null; render(); } else if (A.player || A.dealer) ACT.back(); else close(); return; }
        if (e.code === 'ShiftRight' && !typingIn && !e.repeat) { minimize(); return; }
        if (ctrl && e.key.toLowerCase() === 'k') { e.preventDefault(); if (!m) modal({ kind: 'find', q: '', i: 0 }); return; }
        if (ctrl && e.key.toLowerCase() === 's') { e.preventDefault(); if (m) return; if (drawing()) ACT.zfinish(); else if (['items', 'turf'].includes(A.tab)) saveAll(); else if (typingIn) document.activeElement.blur(); return; }
        if (m && m.kind === 'find') {
            if (e.key === 'Enter') { e.preventDefault(); ACT.find(m.i); }
            if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); m.i = Math.max(0, Math.min(m.list.length - 1, m.i + (e.key === 'ArrowDown' ? 1 : -1))); redraw('fQ'); const on = document.querySelector('.find.on'); if (on) on.scrollIntoView({ block: 'nearest' }); }
            return;
        }
        if (m && e.key === 'Enter' && m.ok && (document.activeElement || {}).tagName !== 'TEXTAREA' && (document.activeElement || {}).tagName !== 'BUTTON') { e.preventDefault(); ACT.mok(); return; }
        if (!m && !ctrl && !typingIn && e.key.toLowerCase() === 'r') { if (A.player) ACT.player(pid()); else { refresh(true); if (A.dealer) ACT.dealer(A.dealer); else load(); } }
    });

    window.Admin = {
        handle(action, data) {
            if (action === 'admin') open(data);
            else if (action === 'adminClose') close(false);
            else if (action === 'adminRestore') restore();
        },
    };
})();
