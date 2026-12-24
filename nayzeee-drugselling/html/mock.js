// Browser preview: answers every NUI callback with sample data so each screen opens without the game.
// app.js only loads this when window.invokeNative is missing, so in game it never runs.
(() => {
    const load = new Promise((done) => { const el = document.createElement('script'); el.src = 'mock-data.js'; el.onload = done; document.body.appendChild(el); });
    const send = (action, data) => window.postMessage({ action, data }, '*');
    let D = null;

    // move every saved time forward so the sample always looks like today
    function shift(node, by) {
        if (!node || typeof node !== 'object') return;
        for (const k of Object.keys(node)) {
            if (['time', 'created', 'since', 'key'].includes(k) && typeof node[k] === 'number' && node[k] > 1e9) node[k] += by; else shift(node[k], by);
        }
    }
    const player = (id) => Object.values(D.players).find((p) => p.src === id || p.identifier === id);
    const field = (path) => { for (const g of D.open.schema) for (const s of g.sections) for (const f of s.fields) if (f.path === path) return f; };
    const yes = (b) => ({ ok: true, a: true, b });
    const no = (b) => ({ ok: false, a: false, b });
    const clone = (x) => JSON.parse(JSON.stringify(x));
    const dealer = (id) => D.open.dealers.find((d) => d.id === id);

    const FN = {
        refresh: () => ({ ok: true, a: { overview: D.open.overview, dealers: D.open.dealers, players: D.open.players } }),
        items: () => ({ ok: true, a: D.items }), zones: () => ({ ok: true, a: D.zones }), fronts: () => ({ ok: true, a: D.fronts }), drops: () => ({ ok: true, a: D.drops }), logs: () => ({ ok: true, a: D.logs }),
        orders: () => ({ ok: true, a: D.orders }), bags: () => ({ ok: true, a: D.bags }), payouts: () => ({ ok: true, a: D.payouts }), police: () => ({ ok: true, a: D.police }), changes: () => ({ ok: true, a: D.changes }),
        health: () => ({ ok: true, a: D.health }), sim: () => ({ ok: true, a: { ...D.sim, dealers: D.open.dealers, event: D.open.overview.event } }), analytics: (n) => ({ ok: true, a: D.analytics[n] }),
        search: (q, sort) => ({ ok: true, a: q ? D.search.street.filter((p) => (p.name + p.identifier).toLowerCase().includes(q.toLowerCase())) : D.search[sort] }),
        player: (id) => (player(id) ? { ok: true, a: player(id) } : no()),
        playerAction(id, act, a, b) {
            const p = player(id), row = D.open.players.find((x) => x.identifier === p.identifier) || {};
            if (act === 'heat') p.heat = row.heat = a;
            if (act === 'streetxp') p.street.points = a;
            if (act === 'bagxp') p.bag.points = a;
            if (act === 'rep') p.rep.find((r) => r.id === a).points = b;
            if (act === 'repall') p.rep.forEach((r) => { r.points = a; r.tier = p.tiers.find((t) => t.points === a).name; });
            if (act === 'requests') p.requests = [];
            if (act === 'cooldowns') p.cooldowns = [];
            if (act === 'stop') { p.session.selling = false; row.selling = false; }
            if (act === 'takebag') { delete p.carrying; delete row.bag; }
            if (act === 'ban') { p.blocked = { reason: a, by: 'Preview', time: Date.now() / 1000 }; row.blocked = true; }
            if (act === 'unban') { delete p.blocked; row.blocked = false; }
            if (act === 'wipe') { p.heat = p.street.points = p.bag.points = 0; p.rep.forEach((r) => { r.points = 0; r.tier = p.tiers[0].name; }); }
            return yes(p);
        },
        dealer: (id) => ({ ok: true, a: D.dealer[id] }), dealerText: () => yes(D.open.players.length),
        dealerAction(id, act, a) {
            const d = dealer(id);
            if (act === 'offline') { d.offline = a * 60; d.heat = 0; } else if (act === 'online') d.offline = 0; else if (act === 'heat') d.heat = a; else if (act === 'enable') d.enabled = a;
            else if (act === 'cool') { d.heat = 0; Object.keys(d.sat).forEach((c) => { d.sat[c] = 100; }); } else if (act === 'sat') d.sat[a] = 100; else if (act === 'want') d.wants = a; else if (act === 'move') d.moved = true; else if (act === 'moveReset') d.moved = false;
            return yes(D.open.dealers);
        },
        coolAll(w) { if (w === 'players') D.open.players.forEach((p) => { p.heat = 0; }); else D.open.dealers.forEach((d) => { d.heat = 0; }); return yes({ players: D.open.players, dealers: D.open.dealers }); },
        set(path, v) { const f = field(path); if (typeof v === 'number') v = Math.max(f.min, Math.min(f.max, f.type === 'int' ? Math.round(v) : v)); f.value = v; f.overridden = true; return yes(v); },
        reset(path) { D.open.schema.forEach((g) => g.sections.forEach((s) => s.fields.forEach((f) => { if (path === '*' || f.path === path) { f.value = f.default; f.overridden = false; } }))); if (path === '*') D.changes = []; const f = field(path); return yes(f && f.value); },
        resetMany(paths) { paths.forEach((p) => FN.reset(p)); D.changes = D.changes.filter((c) => !paths.includes(c.path)); return yes({ schema: D.open.schema, n: paths.length }); },
        itemSave(kind, name, d) { const other = kind === 'street' ? 'stash' : 'street'; D.items[other] = D.items[other].filter((i) => i.name !== name); let it = D.items[kind].find((i) => i.name === name); if (!it) D.items[kind].push(it = { name }); Object.assign(it, d, { custom: true }); return yes(clone(D.items)); },
        itemRemove(kind, name) { D.items[kind] = D.items[kind].filter((i) => i.name !== name); return yes(clone(D.items)); },
        itemReset(kind, name) { D.items[kind].find((i) => i.name === name).custom = false; return yes(clone(D.items)); },
        itemScale(kind, p) { D.items[kind].forEach((i) => { ['priceMin', 'priceMax', 'value'].forEach((k) => { if (i[k]) i[k] = Math.round(i[k] * (1 + p / 100)); }); i.custom = true; }); return yes(clone(D.items)); },
        zoneSave(id, d) { const z = D.zones.zones.find((x) => x.id === id); if (d.clearBalance) z.balance = 0; else if (!d.moveHere) { Object.assign(z, d); if (d.cut === false) delete z.cut; } return yes(D.zones.zones); },
        zoneAdd(label, radius, hotspot) { D.zones.zones.push({ id: 'z' + Date.now(), label, radius, hotspot, balance: 0, defaultCut: 0.1, x: 0, y: 0, z: 0 }); return yes(D.zones.zones); },
        zoneDraw(id, points, d) { let z = D.zones.zones.find((x) => x.id === id); if (!z) D.zones.zones.push(z = { id: 'z' + Date.now(), balance: 0, defaultCut: 0.1 }); Object.assign(z, d, { points, area: ZoneMap.area(points), x: points[0].x, y: points[0].y }); if (d.cut === false) delete z.cut; return yes({ zones: D.zones.zones, id: z.id }); }, zoneGoto: () => yes(),
        zoneRemove(id) { D.zones.zones = D.zones.zones.filter((z) => z.id !== id); return yes(D.zones.zones); },
        frontAction(id, act, m) { if (act === 'extend') { const f = D.fronts.find((x) => x.id === id); f.left = Math.max(0, f.left) + m * 60; f.status = 'open'; } else D.fronts = D.fronts.filter((f) => f.id !== id); return yes(D.fronts); },
        dropCancel(id) { D.drops.drops = D.drops.drops.filter((d) => d.id !== id); return yes(D.drops); }, dropSpotAdd(label) { D.drops.spots.push({ label, x: 0, y: 0, z: 0 }); return yes(D.drops); }, dropSpotRemove(i) { D.drops.spots.splice(i - 1, 1); return yes(D.drops); },
        orderAdd(d) { const p = player(Number(d.target)), it = D.items.stash.find((i) => i.name === d.item); D.orders.push({ id: Date.now(), identifier: p.identifier, name: p.name, online: true, fence: d.fence, label: dealer(d.fence).label, item: d.item, itemLabel: it.label, qty: d.qty, done: 0, mult: d.mult, left: d.minutes * 60 }); return yes(D.orders); },
        orderAction(id, act, m) { if (act === 'cancel') D.orders = D.orders.filter((o) => o.id !== id); else D.orders.find((o) => o.id === id).left += m * 60; return yes(D.orders); },
        bagDelete(id) { D.bags = D.bags.filter((b) => b.id !== id); return yes(D.bags); }, payoutAction(id) { D.payouts = D.payouts.filter((p) => p.id !== id); return yes(D.payouts); }, stakeoutEnd() { D.police.stakeouts = []; return yes(D.police); },
        eventStart(d) { D.open.overview.event = { ...d, left: d.minutes * 60, total: d.minutes * 60, by: 'Preview' }; return yes(D.open.overview.event); }, eventStop() { D.open.overview.event = null; return yes(); },
        export: () => ({ ok: true, a: JSON.stringify({ script: 'nayzeee-drugselling', v: 1, settings: Object.fromEntries(D.changes.map((c) => [c.path, c.value])) }) }),
        import(t) { try { return yes({ done: Object.keys(JSON.parse(t).settings).length, skipped: 0, schema: D.open.schema }); } catch (e) { return no('That is not a settings export.'); } },
        goto: () => yes(),
    };

    const reply = { rates: ['What are you paying right now?', 'Narcotics: Medium · Jewelry: High · Marked Bills: Highest'], location: ['Where you at?', 'Pull up. Dropped you a pin.'], owed: ['We square?', 'We square. Nothing owed.'], drop: ['Got a drop spot?', 'Leave the bag by the bins on Carson Ave. You got 15 min.'], pickup: ['Can your driver come grab some bags?', 'Leave the bags in my garage and text me when they are in.'], ready: ['Bags are in the garage.', 'Shorty is on the way.'] };
    const PF = {
        save: () => yes(), clear: () => yes(), hangup: () => yes(), market: () => ({ ok: true, a: D.market }),
        send(n, body) { const t = Math.floor(Date.now() / 1000); setTimeout(() => send('text', { contact: 'p:' + n, label: '', body, fromMe: true, time: t }), 60); return yes(); },
        call(n) { setTimeout(() => send('call', { state: 'talking', number: n, voice: true }), 2500); return yes(); },
        answer() { send('call', { state: 'talking', number: D.simJ, voice: true }); return yes(); },
        dial: () => yes({ line: "What's up with it? Show me what you got.", owes: false }),
    };
    window.Mock = {
        async handle(name, d) {
            await load;
            if (!D) { D = window.MOCK_DATA; shift(D, Math.floor(Date.now() / 1000) - D.now); }
            if (name === 'adminCall') return FN[d.fn] ? clone(FN[d.fn](...d.args)) : no();
            if (name === 'phoneThread') return clone(D.threads[d.id] || { messages: [], info: {} });
            if (name === 'phoneCall') return PF[d.fn] ? clone(PF[d.fn](...(d.args || []))) : no();
            if (name === 'phoneLocation') { const t = Math.floor(Date.now() / 1000); send('text', { contact: 'p:' + d.number, label: '', body: 'geo:118.0,-1951.0|Grove Street', fromMe: true, time: t }); return { ok: true }; }
            if (name === 'phoneInfo') return { hour: 22, minute: 14, weather: 'Clear', area: 'Davis', street: 'Grove Street' };
            if (name === 'phoneMap') return { cal: D.open.meta.map, me: { x: 118, y: -1951, h: 40 }, zones: D.zones.zones, pins: [{ x: -141.7, y: -1693.4, label: 'OG Tre' }] };
            if (name === 'phoneStreet') return d.act === 'menu' ? clone(D.streetMenu) : 1;
            if (name === 'phoneTab') return clone(d.tab === 'contacts' ? D.phone.contacts : D[d.tab]);
            if (name === 'phoneAction') {
                const now = Math.floor(Date.now() / 1000), label = dealer(d.id).label;
                send('text', { contact: d.id, label, body: reply[d.action][0], fromMe: true, time: now });
                setTimeout(() => send('text', { contact: d.id, label, body: reply[d.action][1], fromMe: false, time: now }), 1500);
            }
            if (name === 'adminPos') return { x: 118, y: -1951, h: 40 };
            if (name === 'turfCollect') return { ok: true };
            if (name === 'dialogPick') { if (d.id === 'leave') send('dialogClose'); else window.Preview.dialog(); }
            if (name === 'dialogClose') send('dialogClose');
            return 1;
        },
    };
    // open any screen from the console, or with index.html#phone, #dialog, #hud or #toasts
    window.Preview = {
        async admin() { await window.Mock.handle('x', {}); send('admin', clone(D.open)); },
        async phone(evidence) { await window.Mock.handle('x', {}); send('phone', { ...clone(D.phone), evidence: !!evidence }); },
        async ring() { await window.Preview.phone(); send('call', { state: 'incoming', number: D.simJ, label: 'Jamal' }); },
        dialog() { send('dialog', { eyebrow: 'Forum Drive Apartments', name: 'OG Tre', text: "What's up with it? Show me what you got.", options: [{ id: 'person', label: 'Sell the bag on my back', money: '$8,420', note: 'hot bills' }, { id: 'trunk', label: "Sell what's in my trunk (3 bags)", money: '$21,960' }, { id: 'launder', label: 'Wash some dirty money', note: '25% cut, back in 5 pieces' }, { id: 'front:1', label: 'Front me 25 Weed', money: '$750', note: 'pay back in 60 min' }, { id: 'rates', label: 'What are you buying?' }, { id: 'leave', label: 'Nothing. Later.' }] }); },
        hud() { send('bag', { units: 13, capacity: 20, value: 8600, full: false, added: [{ qty: 2, label: 'Stolen Watch' }] }); send('xp', { kind: 'street', label: 'Trapstar', level: 3, nextLevel: 4, from: 0.35, to: 0.7, gained: 50, duration: 600000 }); },
        toasts() {
            [['inform', '"Nah, you look like a cop."', 'Buyer'], ['success', 'You sold 3x Weed for $171'], ['warning', 'Somebody called it in. The police are on the way.', 'Police', 'tower-broadcast'], ['error', 'You need a burner phone.']].forEach((t) => send('notify', { type: t[0], message: t[1], title: t[2], icon: t[3], duration: 6000 }));
            send('text', { contact: 'kingvon', label: 'OG Tre', body: 'Bet. $4,120 sent.', time: Date.now() / 1000 });
        },
    };
    document.body.style.background = '#1b2226';
    const want = location.hash.slice(1);
    (window.Preview[want] || window.Preview.admin)();
})();
