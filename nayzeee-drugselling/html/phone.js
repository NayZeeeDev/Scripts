// Burner phone: chats, jobs (dealer requests), rep, ledger, street (offer preset + corner / drive-up),
// heat meter, burn SIM, and a read-only evidence mode when the phone isn't yours.
(() => {
    const ph = { open: false, contacts: [], current: null, info: {}, tab: 'contacts', evidence: false, jobsTimer: null, street: null };
    const money = (n) => '$' + Math.floor(Number(n) || 0).toLocaleString('en-US');
    const ago = (t) => { const d = new Date(t * 1000); return d.toLocaleDateString([], { month: 'short', day: 'numeric' }) + ' ' + clock(t); };
    const mmss = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

    /* ---------- chats ---------- */
    function renderContacts() {
        const list = $('phList');
        list.innerHTML = '';
        if (!ph.contacts.length) list.innerHTML = '<div class="ph-empty"><i class="fa-solid fa-message"></i>No messages on this SIM.</div>';
        ph.contacts.forEach((c) => {
            const b = document.createElement('button');
            b.className = 'ph-contact';
            b.innerHTML = `<div class="ph-avatar${c.offline ? ' dark' : ''}">${esc(initials(c.label))}</div>
                <div class="ph-c-mid"><div class="ph-c-name">${esc(c.label)}${c.offline ? '<i class="ph-dark">dark</i>' : ''}</div><div class="ph-c-last">${esc(c.last || c.about || c.number)}</div></div>
                <div class="ph-c-side">${c.time ? `<span>${clock(c.time)}</span>` : ''}${c.unread > 0 ? `<span class="ph-badge">${c.unread}</span>` : ''}</div>`;
            b.onclick = () => openThread(c.id);
            list.appendChild(b);
        });
    }

    function msgEl(m) {
        const el = document.createElement('div');
        el.className = 'msg ' + (m.fromMe ? 'out' : 'in');
        el.innerHTML = `${esc(m.body)}<time>${clock(m.time)}</time>`;
        return el;
    }

    function quickReplies(c) {
        const q = $('phQuick');
        q.innerHTML = '';
        if (ph.evidence) { q.classList.add('hidden'); return; }
        q.classList.remove('hidden');
        const chips = [
            { a: 'rates', label: 'Rates?' },
            { a: 'location', label: 'Where you at?' },
            { a: 'owed', label: 'We square?' },
        ];
        if (ph.info && ph.info.canDrop) chips.push({ a: 'drop', label: 'Got a drop spot?' });
        if (c.pickup) {
            const info = ph.info || {};
            const unlocked = (info.deals || 0) >= (info.required || 0);
            if (!info.pickup) chips.push({ a: 'pickup', label: unlocked ? 'Send your driver' : `Driver: ${info.requiredName || 'Trusted'}`, hot: true, off: !unlocked });
            else if (info.pickup === 'open') chips.push({ a: 'ready', label: 'Bags are in', hot: true });
        }
        chips.forEach((ch) => {
            const b = document.createElement('button');
            b.className = 'pb' + (ch.hot ? ' hot' : '');
            b.textContent = ch.label;
            b.disabled = !!ch.off;
            b.onclick = async () => {
                b.disabled = true;
                await post('phoneAction', { id: c.id, action: ch.a });
                setTimeout(() => { b.disabled = !!ch.off; }, 1500);
            };
            q.appendChild(b);
        });
    }

    async function openThread(id) {
        const c = ph.contacts.find((x) => x.id === id);
        if (!c) return;
        ph.current = id;
        c.unread = 0;
        show('thread');
        $('phThreadAvatar').textContent = initials(c.label);
        $('phThreadName').textContent = c.label;
        $('phThreadNum').textContent = c.number;
        const box = $('phMsgs');
        box.innerHTML = '';
        const data = (await post('phoneThread', { id })) || { messages: [], info: {} };
        if (ph.current !== id) return;
        ph.info = data.info || {};
        if (ph.info.rep) $('phThreadNum').textContent = `${c.number} · ${ph.info.rep}`;
        if (!data.messages.length) box.innerHTML = `<div class="ph-day">${esc(c.about || 'No messages yet')}</div>`;
        data.messages.forEach((m) => box.appendChild(msgEl(m)));
        box.scrollTop = box.scrollHeight;
        quickReplies(c);
    }

    /* ---------- views ---------- */
    function show(view) {
        $('phContacts').classList.toggle('hidden', view !== 'contacts');
        $('phThread').classList.toggle('hidden', view !== 'thread');
        $('phPage').classList.toggle('hidden', view !== 'page');
        $('phTabs').classList.toggle('hidden', view === 'thread');
    }

    function setTab(tab) {
        if (ph.evidence && tab !== 'contacts') return;
        ph.tab = tab;
        ph.current = null;
        clearInterval(ph.jobsTimer);
        document.querySelectorAll('#phTabs button').forEach((b) => b.classList.toggle('on', b.dataset.tab === tab));
        if (tab === 'contacts') { show('contacts'); renderContacts(); refreshContacts(); return; }
        show('page');
        const titles = { jobs: 'Jobs', rep: 'Rep', ledger: 'Ledger', levels: 'Levels' };
        $('phPageTitle').textContent = titles[tab];
        $('phPageEyebrow').textContent = { jobs: 'Orders, debts, drops', rep: 'Who trusts you', ledger: 'Every payout', levels: 'Street + stash bag' }[tab];
        $('phPageBody').innerHTML = '<div class="ph-empty">Loading...</div>';
        post('phoneTab', { tab }).then((data) => { if (ph.tab === tab) renderTab(tab, data || (tab === 'jobs' || tab === 'levels' ? {} : [])); });
    }

    async function refreshContacts() {
        const list = await post('phoneTab', { tab: 'contacts' });
        if (Array.isArray(list) && ph.tab === 'contacts' && !ph.current) { ph.contacts = list; renderContacts(); }
    }

    function renderTab(tab, data) {
        const box = $('phPageBody');
        box.innerHTML = '';
        if (tab === 'jobs') {
            const reqs = data.requests || [], fronts = data.fronts || [], drop = data.drop;
            if (!reqs.length && !fronts.length && !drop) { box.innerHTML = '<div class="ph-empty"><i class="fa-solid fa-briefcase"></i>Nothing open. Dealers text you orders once you\'re known with them. Trusted dealers front product, and Known ones give you drop spots.</div>'; return; }
            const started = Date.now();
            const timer = (left) => `<span class="ph-timer" data-left="${left}">${left > 0 ? mmss(left) : 'late'}</span>`;
            if (drop) {
                const el = document.createElement('div');
                el.className = 'ph-card drop';
                el.innerHTML = `<div class="ph-card-top"><b>Dead drop</b><span class="ph-tag">${esc(drop.label)}</span></div>
                    <div class="ph-card-main">${drop.state === 'open' ? `Leave the bag ${drop.street ? 'on ' + esc(drop.street) : 'at the spot'}` : `Waiting for pickup · ${money(drop.total || 0)}`}</div>
                    <div class="ph-card-foot"><span>${drop.state === 'open' ? 'Drop it before' : 'Money in'}</span>${timer(drop.left)}</div>
                    ${drop.state === 'open' ? '<button class="pb ph-save" data-gps>Set GPS</button>' : ''}`;
                const g = el.querySelector('[data-gps]');
                if (g) g.onclick = () => post('jobWaypoint', { x: drop.x, y: drop.y });
                box.appendChild(el);
            }
            fronts.forEach((f) => {
                const el = document.createElement('div');
                el.className = 'ph-card debt' + (f.late ? ' late' : '');
                el.innerHTML = `<div class="ph-card-top"><b>${esc(f.label)}</b><span class="ph-tag${f.late ? ' hot' : ''}">${f.late ? 'Late' : 'Fronted'}</span></div>
                    <div class="ph-card-main">You owe ${money(f.owes)}</div>
                    <div class="ph-prog"><i style="width:${(1 - f.owes / Math.max(1, f.owed)) * 100}%"></i></div>
                    <div class="ph-card-foot"><span>${f.qty} × ${esc(f.item)} · pay him in person</span>${f.late ? '<span class="ph-timer hot">late</span>' : timer(f.left)}</div>`;
                box.appendChild(el);
            });
            reqs.forEach((j) => {
                const el = document.createElement('div');
                el.className = 'ph-card';
                el.innerHTML = `<div class="ph-card-top"><b>${esc(j.label)}</b><span class="ph-mult">${j.mult.toFixed(1)}x</span></div>
                    <div class="ph-card-main">${j.qty - j.done} × ${esc(j.itemLabel)}</div>
                    <div class="ph-prog"><i style="width:${(j.done / j.qty) * 100}%"></i></div>
                    <div class="ph-card-foot"><span>${j.done}/${j.qty} delivered</span>${timer(j.left)}</div>`;
                box.appendChild(el);
            });
            ph.jobsTimer = setInterval(() => {
                box.querySelectorAll('.ph-timer[data-left]').forEach((el) => {
                    const left = Math.max(0, el.dataset.left - (Date.now() - started) / 1000);
                    el.textContent = left > 0 ? mmss(left) : 'expired';
                    const card = el.closest('.ph-card');
                    if (card) card.classList.toggle('late', left < 300);
                });
            }, 1000);
        } else if (tab === 'rep') {
            data.forEach((r) => {
                const span = r.nextAt ? r.nextAt - r.floor : 1;
                const pct = r.nextAt ? Math.min(100, ((r.points - r.floor) / span) * 100) : 100;
                const el = document.createElement('div');
                el.className = 'ph-card';
                el.innerHTML = `<div class="ph-card-top"><b>${esc(r.label)}</b><span class="ph-tier t${r.tierIndex}">${esc(r.tier)}</span></div>
                    <div class="ph-prog"><i style="width:${pct}%"></i></div>
                    <div class="ph-card-foot"><span>${r.points} pts · ${r.deals} deals</span><span>${r.next ? `${r.nextAt - r.points} to ${esc(r.next)}` : 'Max'}</span></div>
                    <div class="ph-perks">${r.bonus > 0 ? `<i>+${Math.round(r.bonus * 100)}% price</i>` : ''}${r.cooldown < 1 ? `<i>${Math.round((1 - r.cooldown) * 100)}% shorter wait</i>` : ''}${!r.bonus && r.cooldown >= 1 ? '<i>No perks yet</i>' : ''}</div>`;
                box.appendChild(el);
            });
        } else if (tab === 'ledger') {
            if (!data.length) { box.innerHTML = '<div class="ph-empty"><i class="fa-solid fa-receipt"></i>Nothing yet. Every payout lands here.</div>'; return; }
            const today = new Date(); today.setHours(0, 0, 0, 0);
            const sum = data.filter((l) => l.time * 1000 >= today.getTime()).reduce((a, l) => a + l.amount, 0);
            const head = document.createElement('div');
            head.className = 'ph-sum';
            head.innerHTML = `<span>Today</span><b>${money(sum)}</b>`;
            box.appendChild(head);
            const kinds = { sale: 'Sale', drop: 'Drop box', pickup: 'Driver', bonus: 'Order bonus', launder: 'Laundering', street: 'Street', turf: 'Turf' };
            data.forEach((l) => {
                const el = document.createElement('div');
                el.className = 'ph-row';
                el.innerHTML = `<div><b>${esc(l.label || '')}</b><small>${esc(kinds[l.kind] || l.kind)}${l.detail ? ' · ' + esc(l.detail) : ''}</small></div>
                    <div class="ph-row-r"><span class="ph-amt">+${money(l.amount)}</span><small>${ago(l.time)}</small></div>`;
                box.appendChild(el);
            });
        } else if (tab === 'levels') {
            const card = (title, l, line) => {
                const span = l.nextAt ? l.nextAt - l.floor : 1;
                const pct = l.nextAt ? Math.min(100, Math.max(0, ((l.points - l.floor) / span) * 100)) : 100;
                return `<div class="ph-card lvl">
                    <div class="ph-eyebrow">${title}</div>
                    <div class="ph-card-top"><b>${esc(l.label || '')}</b><span class="ph-tier t${Math.min(4, (l.index || 0) + 1)}">Lv ${l.index || 0}</span></div>
                    <div class="ph-prog"><i style="width:${pct}%"></i></div>
                    <div class="ph-card-foot"><span>${(l.points || 0).toLocaleString('en-US')} pts</span><span>${l.next ? `${(l.nextAt - l.points).toLocaleString('en-US')} to ${esc(l.next)}` : 'Max level'}</span></div>
                    <div class="ph-perks"><i>+${l.percent || 0}% money</i><i>${l.speed > 0 ? `${l.speed}% ${line}` : `normal ${line}`}</i></div>
                </div>`;
            };
            const sess = data.session || {};
            let html = `<div class="ph-sum"><span>Dirty money</span><b>${money(data.dirty || 0)}</b></div>`;
            html += card('Street selling · /selldrug', data.street || {}, 'quicker buyers');
            html += `<div class="ph-row"><div><b>${sess.selling ? 'Selling right now' : 'This session'}</b><small>${sess.sold || 0} sold on the street</small></div><div class="ph-row-r"><span class="ph-amt">+${money(sess.earned || 0)}</span><small>today ${money(data.today || 0)}</small></div></div>`;
            html += card('Stash bags · dealers', data.bag || {}, 'faster deals');
            const t = data.turf;
            if (t) {
                html += `<div class="ph-card turf"><div class="ph-eyebrow">${esc(t.crew)} turf</div>
                    ${t.zones.map((z) => `<div class="ph-row"><div><b>${esc(z.label)}</b><small>${t.op ? `${z.percent || 0}% loyalty · ` : ''}outsiders pay ${z.cut}%</small></div>${t.op ? '' : `<div class="ph-row-r"><span class="ph-amt">${money(z.balance)}</span></div>`}</div>`).join('')}
                    ${t.op ? '<div class="ph-hint">Your cut goes into the gang\'s dirty money (crime tablet).</div>'
                           : `<button class="pb hot ph-save" id="phTurfCollect"${t.canCollect && t.total > 0 ? '' : ' disabled'}>${t.total > 0 ? `Collect ${money(t.total)}` : 'Nothing to collect'}</button>`}
                </div>`;
            }
            box.innerHTML = html;
            const c = $('phTurfCollect');
            if (c) c.onclick = async () => {
                c.disabled = true;
                const r = await post('turfCollect');
                c.textContent = r && r.ok ? 'Collected' : (r && r.msg) || 'Could not collect';
                setTimeout(() => setTab('levels'), 1200);
            };
        }
    }

    /* ---------- open / close ---------- */
    let clockTimer = null;
    function setHeat(h, max) {
        const pct = Math.max(0, Math.min(100, (h / (max || 100)) * 100));
        $('phHeatFill').style.width = pct + '%';
        $('phHeat').classList.toggle('hot', pct >= 60);
        $('phHeatNum').textContent = Math.round(h);
    }

    function openPhone(data) {
        ph.open = true;
        ph.evidence = !!data.evidence;
        ph.contacts = data.contacts || [];
        document.body.classList.add('phone-open');
        $('phone').classList.toggle('evidence', ph.evidence);
        $('phEvidence').classList.toggle('hidden', !ph.evidence);
        $('phEvidence').textContent = `Evidence · ${data.number || ''} · read only`;
        $('phNumber').textContent = data.number || 'Burner';
        $('phBurn').classList.toggle('hidden', ph.evidence);
        $('phHeat').classList.toggle('hidden', ph.evidence);
        $('phLevelsTab').classList.toggle('hidden', data.levels === false);
        document.querySelectorAll('#phTabs button').forEach((b) => b.classList.toggle('locked', ph.evidence && b.dataset.tab !== 'contacts'));
        setHeat(data.heat || 0, data.heatMax);
        const el = $('phone');
        el.classList.remove('hidden', 'out');
        $('phClock').textContent = clock();
        clearInterval(clockTimer);
        clockTimer = setInterval(() => { $('phClock').textContent = clock(); }, 15000);
        $('phSheet').classList.add('hidden');
        setTab('contacts');
    }

    function closePhone(notify = true) {
        if (!ph.open) return;
        ph.open = false;
        clearInterval(clockTimer);
        clearInterval(ph.jobsTimer);
        document.body.classList.remove('phone-open');
        const el = $('phone');
        el.classList.add('out');
        setTimeout(() => { if (!ph.open) el.classList.add('hidden'); }, 250);
        if (notify) post('phoneClose');
    }

    let typingEl = null;
    function incomingText(t) {
        const c = ph.contacts.find((x) => x.id === t.contact);
        if (c) { c.last = t.body; c.time = t.time; }
        if (ph.open && ph.evidence) return;
        if (ph.open && ph.current === t.contact) {
            const box = $('phMsgs');
            if (box.querySelector('.ph-day') && box.children.length === 1) box.innerHTML = '';
            if (typingEl) { typingEl.remove(); typingEl = null; }
            box.appendChild(msgEl(t));
            if (t.fromMe) {
                typingEl = document.createElement('div');
                typingEl.className = 'msg in typing';
                typingEl.innerHTML = '<i></i><i></i><i></i>';
                box.appendChild(typingEl);
                setTimeout(() => { if (typingEl) { typingEl.remove(); typingEl = null; } }, 4000);
            }
            box.scrollTop = box.scrollHeight;
            return;
        }
        if (t.fromMe) return;
        if (c) c.unread = (c.unread || 0) + 1;
        if (ph.open) { if (ph.tab === 'contacts' && !ph.current) renderContacts(); return; }
        toast({ type: 'info', icon: 'message', title: t.label, message: t.body, duration: 7100 });
    }

    /* ---------- wiring ---------- */
    document.querySelectorAll('#phTabs button').forEach((b) => { b.onclick = () => setTab(b.dataset.tab); });
    $('phBack').onclick = () => setTab('contacts');
    $('phBurn').onclick = () => $('phSheet').classList.remove('hidden');
    $('phSheetNo').onclick = () => $('phSheet').classList.add('hidden');
    $('phSheetYes').onclick = () => { $('phSheet').classList.add('hidden'); closePhone(false); post('phoneBurn'); };

    window.addEventListener('keydown', (e) => {
        if (!ph.open || (e.key !== 'Escape' && e.key !== 'Backspace')) return;
        if (document.activeElement && ['INPUT', 'SELECT'].includes(document.activeElement.tagName) && e.key === 'Backspace') return;
        if (!$('phSheet').classList.contains('hidden')) { $('phSheet').classList.add('hidden'); return; }
        if (ph.current || ph.tab !== 'contacts') setTab('contacts'); else closePhone();
    });

    window.Phone = {
        handle(action, data) {
            switch (action) {
                case 'phone': openPhone(data); return true;
                case 'phoneClose': closePhone(false); return true;
                case 'text': incomingText(data); return true;
                case 'pickupState': {
                    ph.info = Object.assign({}, ph.info, { pickup: data || null });
                    const c = ph.current && ph.contacts.find((x) => x.id === ph.current);
                    if (c && c.pickup) quickReplies(c);
                    return true;
                }
            }
            return false;
        },
    };
})();
