// ═══════════════════════════════════════════════════════════════
// NAYZEEE BILLING · Browser preview
// Loaded only when window.invokeNative is missing (a normal browser). Provides realistic
// sample data for every NUI callback and opens the UI, so every screen can be previewed
// without the game. In game this file is never loaded.
// Pages: ?page=overview|received|sent|templates|activity|permissions|inspect|admin, &account=society,
// &modal=create|ref|tpl|group, &rail=91, ?view=paper|pos|display|place
// ═══════════════════════════════════════════════════════════════
'use strict';

window.Mock = (() => {
    const now = Date.now(), H = 3600000;
    const inv = (id, o) => Object.assign({ id, ref: 'PDM-' + id + 'K7QZ', senderType: 'personal', sender: 'Joe Doe', senderName: 'Joe Doe', recipientType: 'citizen', recipient: 'Nine Films', direction: 'received',
        reason: 'Car sale', items: [{ label: 'Car sale', amount: 5800, quantity: 1 }], subtotal: 5800, vatRate: 0.25, vat: 1450, total: 7250, lateFee: 0, amountPaid: 0, tip: 0, remaining: 7250,
        status: 'pending', createdAt: now - 16 * H, dueDate: now + 30 * H, tipsAllowed: true }, o);
    const received = [
        inv(91, {}),
        inv(90, { sender: 'Pillbox Medical Center', senderType: 'society', senderName: 'Sam Brooks', reason: 'Hospital admission', items: [{ label: 'Hospital admission', amount: 1200, quantity: 1 }], subtotal: 1200, vatRate: 0, vat: 0, total: 1200, remaining: 1200, createdAt: now - 22 * H }),
        inv(89, { sender: 'Pillbox Medical Center', senderType: 'society', senderName: 'Maya Reyes', reason: 'Hospital admission', subtotal: 1200, vat: 0, vatRate: 0, total: 1200, remaining: 1200, createdAt: now - 23 * H, status: 'overdue', dueDate: now - 4 * H, lateFee: 120 }),
        inv(88, { sender: 'Los Santos Customs', senderType: 'society', reason: 'Engine repair', subtotal: 740.74, vat: 59.26, vatRate: 0.08, total: 800, remaining: 800, createdAt: now - 26 * H }),
        inv(87, { sender: 'Los Santos Police Department', senderType: 'society', reason: 'Jumping a red light', total: 380, remaining: 0, amountPaid: 380, status: 'paid', paidAt: now - 20 * H, createdAt: now - 30 * H }),
        inv(86, { sender: 'Lucas Reed', reason: 'Gardening', total: 240, remaining: 0, amountPaid: 240, status: 'paid', createdAt: now - 31 * H }),
        inv(85, { sender: 'Los Santos Police Department', senderType: 'society', reason: 'High speed', total: 550, remaining: 550, amountPaid: 0, status: 'disputed', createdAt: now - 33 * H }),
    ];
    const sent = [
        inv(84, { direction: 'sent', recipient: 'Joe Doe', reason: 'Used Vehicle', total: 1, status: 'cancelled' }),
        inv(83, { direction: 'sent', recipient: 'Joe Doe', reason: 'Multiple Reasons', total: 107000, remaining: 107000 }),
        inv(82, { direction: 'sent', recipient: 'Mia Chen', reason: 'New Vehicle', total: 28000, status: 'paid' }),
        inv(81, { direction: 'sent', recipient: 'Noah Evans', reason: 'Custom paint', total: 2200, remaining: 2200 }),
        inv(80, { direction: 'sent', recipient: 'Mia Chen', reason: 'Down payment', total: 5000, remaining: 2500, amountPaid: 2500, status: 'partial' }),
    ];
    const ctx = {
        player: { name: 'Jordan Vale', job: 'Premium Deluxe Motorsport', grade: 'Manager', cash: 3975, bank: 48210, toCollect: 0 },
        society: { id: 'cardealer', label: 'Nine Films', short: 'NF', perms: Object.fromEntries(['view_received', 'view_sent', 'create', 'cancel', 'print', 'refund', 'disputes', 'templates_view', 'templates_create', 'templates_edit', 'templates_delete', 'overview', 'activity', 'permissions', 'pay', 'inspect', 'register'].map((k) => [k, true])),
            group: { id: 'manager', label: 'Manager' }, balance: 335445, vatRate: 0.25, allowCustom: true, dueDays: 3 },
        isAdmin: true,
        societies: [{ id: 'police', label: 'Los Santos Police Department', short: 'LSPD', billable: true }, { id: 'ambulance', label: 'Pillbox Medical Center', short: 'PMC', billable: true }, { id: 'mechanic', label: 'Los Santos Customs', short: 'LSC', billable: true }],
        settings: { version: '1.0.0', personalEnabled: true, personalCustom: true, personalSocietyRecipients: true, personalVat: 0, dueDays: 7, customDue: true, maxDueDays: 30, maxItems: 25, maxQuantity: 100, maxNote: 250,
            methods: { bank: true, cash: true }, allowPartial: true, minPartial: 50, payByReference: true, disputes: true, tips: [0, 10, 15, 20], maxTip: 50, print: true, pageSize: 7, banking: 'nayzeee-banking', adminDelete: true, adminClear: true, registerRadius: 1,
            registerProps: [{ model: 'prop_till_01', label: 'Till (classic)' }, { model: 'prop_till_02', label: 'Till (modern)' }, { model: 'prop_till_03', label: 'Till (compact)' }] },
    };
    const days = [5, 6, 0, 1, 2, 3, 4];
    const dash = { account: 'personal', due: 3, unpaid: 2000, paidWeek: 188050, receivedWeek: 270475, delta: 44,
        series: days.map((dow, i) => ({ key: `2026-10-${30 + i > 31 ? '0' + (i - 1) : 30 + i}`, dow, received: [42000, 28000, 21000, 46000, 61000, 38000, 34475][i], paid: [30000, 33000, 26000, 18000, 39000, 24000, 18050][i] })),
        weeks: Array.from({ length: 12 }, (_, i) => ({ key: new Date(now - (11 - i) * 7 * 24 * H - 6 * 24 * H).toISOString().slice(0, 10),
            received: [118000, 96000, 0, 142000, 131000, 88000, 0, 154000, 176000, 162000, 187600, 270475][i], paid: [90000, 74000, 41000, 0, 99000, 120000, 64000, 81000, 133000, 101000, 130500, 188050][i] })),
        alerts: [inv(89, { sender: 'Pillbox Medical Center', senderType: 'society', senderName: 'Maya Reyes', reason: 'Hospital admission', total: 1200, remaining: 1320, lateFee: 120, status: 'overdue', dueDate: now - 4 * H, ref: 'PMC-7KQ2MZ4P' }),
            inv(88, { sender: 'Los Santos Customs', senderType: 'society', senderName: 'Tyrone Banks', reason: 'Engine repair', total: 800, amountPaid: 300, remaining: 500, status: 'partial', dueDate: now + 18 * H, ref: 'LSC-A1B2C3D4' }),
            inv(79, { sender: 'Joe Doe', remaining: 850, total: 850, reason: 'Gardening', dueDate: now + 6 * 24 * H }), inv(77, { direction: 'sent', recipient: 'Mia Chen', reason: 'Down payment', total: 5000, amountPaid: 2500, remaining: 2500, status: 'partial', dueDate: now + 7 * 24 * H })],
        recent: [{ kind: 'payment_out', id: 1, ref: 'PDM-1A', name: 'Lucas Reed', amount: 240, at: now - 0.53 * H }, { kind: 'payment_out', id: 2, ref: 'PDM-2B', name: 'Mia Chen', amount: 300, at: now - 2 * H },
            { kind: 'payment_in', id: 3, ref: 'PDM-3C', name: 'Noah Evans', amount: 2200, at: now - 3 * H }, { kind: 'created', id: 4, ref: 'PDM-4D', name: 'Sofia Turner', amount: 640, at: now - 4 * H }, { kind: 'invoice_in', id: 5, ref: 'LSC-A1B2C3D4', name: 'Los Santos Customs', amount: 800, at: now - 27 * H }], balance: 48210 };
    const templates = [
        { id: 1, name: 'Vehicle Sales', icon: 'car', color: 'blue', items: [{ id: 'a', label: 'Trade-in Adjustment', amount: 8500 }, { id: 'b', label: 'Performance Package', amount: 12000 }, { id: 'c', label: 'Used Vehicle', amount: 32000 }, { id: 'd', label: 'New Vehicle', amount: 85000 }] },
        { id: 2, name: 'Paperwork & Fees', icon: 'file', color: 'teal', items: [{ id: 'e', label: 'Registration', amount: 1500 }] },
        { id: 3, name: 'Extras & After-sales', icon: 'sparkle', color: 'violet', items: [{ id: 'f', label: 'Custom Paint', amount: 2200 }] },
        { id: 'g1', name: 'Services', icon: 'briefcase', color: 'gray', items: [{ id: 'i1', label: 'Labour (1 hour)', amount: 150 }], global: true },
    ];
    const P = (label, ...keys) => keys.map(([key, l]) => ({ key, label: l }));
    const perms = { society: 'Nine Films', sections: [
        { id: 'invoices', label: 'Invoices', perms: P('', ['view_received', 'View received invoices'], ['view_sent', 'View sent invoices'], ['create', 'Create invoices'], ['cancel', 'Cancel invoices'], ['print', 'Print invoices'], ['refund', 'Refund invoices'], ['disputes', 'Resolve disputes']) },
        { id: 'templates', label: 'Templates', perms: P('', ['templates_view', 'View templates'], ['templates_create', 'Create templates'], ['templates_edit', 'Edit templates'], ['templates_delete', 'Delete templates']) },
        { id: 'management', label: 'Management', perms: P('', ['overview', 'View overview & balance'], ['activity', 'View activity logs'], ['permissions', 'Manage permissions'], ['pay', 'Pay invoices from the society account'], ['inspect', 'Inspect players & societies'], ['register', 'Use cash registers']) }],
        groups: [{ id: 'manager', label: 'Manager', access: 'full', icon: 'shield', color: 'blue', perms: ctx.society.perms, builtin: true },
            { id: 'finance', label: 'Finance', access: 'high', icon: 'chart', color: 'cyan', perms: { view_received: true, view_sent: true, create: true, cancel: true, print: true, refund: true, disputes: true, templates_view: true, overview: true, activity: true, pay: true, inspect: true, register: true }, builtin: true },
            { id: 'sales', label: 'Business Sales', access: 'normal', icon: 'briefcase', color: 'violet', perms: { view_sent: true, create: true, print: true, templates_view: true, register: true }, builtin: true },
            { id: 'showroom', label: 'Showroom Sales', access: 'limited', icon: 'car', color: 'amber', perms: { templates_view: true, register: true } }],
        members: [{ identifier: 'me', name: 'Jordan Vale', grade: 4, gradeLabel: 'Owner', online: true, group: 'manager', isMe: true, locked: true },
            { identifier: 'char1:def', name: 'Mia Chen', grade: 3, gradeLabel: 'Manager', online: false, group: 'manager', locked: true },
            { identifier: 'char1:ghi', name: 'Tyrone Banks', grade: 2, gradeLabel: 'Accountant', online: true, group: 'finance', assigned: true },
            { identifier: 'char1:abc', name: 'Joe Doe', grade: 1, gradeLabel: 'Salesman', online: true, group: 'sales' },
            { identifier: 'char1:jkl', name: 'Sofia Turner', grade: 1, gradeLabel: 'Salesman', online: false, group: 'sales', assigned: true },
            { identifier: 'char1:mno', name: 'Noah Evans', grade: 0, gradeLabel: 'Trainee', online: true, group: 'showroom', assigned: true }] };
    const ok = (data) => ({ ok: true, data });
    const page = (rows, p) => ({ rows: rows.slice(((p.page || 1) - 1) * 7, (p.page || 1) * 7), total: rows.length, page: p.page || 1, pageSize: 7, counts: { pending: 5, partial: 1, overdue: 1, disputed: 1, paid: 23, cancelled: 2 } });
    const detail = (id) => { const i = [...received, ...sent, ...dash.alerts].find((x) => x.id === id) || received[0]; return Object.assign({}, i, { payOptions: isOpen(i) && i.direction === 'received' ? { bank: true, cash: true } : null, canCancel: i.direction === 'sent' && isOpen(i), canPrint: true, canDispute: i.direction === 'received' && isOpen(i), payments: i.amountPaid ? [{ payer: 'Mia Chen', amount: i.amountPaid, tip: 0, method: 'bank', kind: 'payment', createdAt: now - 3 * H }] : [] }); };
    const rpc = {
        getContext: () => ok(ctx), getNearby: () => ok([{ id: 12, name: 'Joe Doe1g', distance: 1.8 }, { id: 31, name: 'Mia Chen', distance: 4.2 }]),
        'dashboard:get': () => ok(dash), 'invoices:list': (p) => ok(page(p.box === 'sent' ? sent : received, p)), 'invoices:get': (p) => ok(detail(p.id)), 'invoices:lookup': () => ok(detail(91)),
        'templates:list': () => ok({ templates, canCreate: true, canEdit: true, canDelete: true }),
        'activity:list': () => ok({ rows: [{ timestamp: now - 26 * H, player: 'Nine Films', action: 'template_created', data: { name: 'Extras & After-sales' } }, { timestamp: now - 26 * H, player: 'Nine Films', action: 'item_added', data: { name: "Car's Plates", template: 'Paperwork & Fees' } },
            { timestamp: now - 27 * H, player: 'Nine Films', action: 'invoice_paid', data: { target: 'Joe Doe1g', amount: 107000 } }, { timestamp: now - 28 * H, player: 'Jordan Vale', action: 'invoice_created', data: { target: 'Mia Chen', ref: 'PDM-K2', amount: 5000 } }], total: 10, page: 1, pageSize: 7 }),
        'perms:get': () => ok(perms),
        'perms:assign': (p) => { const m = perms.members.find((x) => x.identifier === p.identifier); if (m) { m.group = p.group; m.assigned = true; } return ok(JSON.parse(JSON.stringify(perms))); },
        'perms:saveGroup': (p) => { const g = perms.groups.find((x) => x.id === p.group.id); if (g) Object.assign(g, p.group); else perms.groups.push(Object.assign({}, p.group, { id: 'g' + perms.groups.length })); return ok(JSON.parse(JSON.stringify(perms))); }, 'inspect:search': () => ok([{ id: 'I6NH41BE', name: 'Joe Doe1g', online: true, serverId: 12 }]),
        'inspect:profile': (p) => ok(Object.assign(page([...received.slice(0, 3).map((r) => Object.assign({}, r, { direction: 'received' })), ...sent.slice(1, 3)], p), { subject: { type: 'citizen', id: 'I6NH41BE', name: 'Joe Doe1g', identifier: 'I6NH41BE' }, stats: { total: 36, outstanding: 13100, paid: 122680 }, canClear: true })),
        'admin:registers': () => ok([{ id: 'r1', label: 'PDM Front Desk', society: 'cardealer', societyLabel: 'Nine Films', coords: { x: -56.2, y: -1097.4, z: 26.4 }, radius: 2, source: 'config' },
            { id: 'r2', label: 'Burgershot Counter 2', society: 'burgershot', societyLabel: 'Burgershot', coords: { x: 196.12, y: -852.3, z: 31.02 }, radius: 1, heading: 160, model: 'prop_till_01', source: 'db' }]),
        'invoices:pay': () => ok({ charged: 100, status: 'paid', method: 'bank' }), 'invoices:payMany': () => ok({ paid: 2, failed: [], total: 2400 }), 'invoices:create': () => ok({ ref: 'PDM-NEW1', total: 100, recipient: 'Joe' }),
    };
    return {
        nui: async (ev, data) => (ev === 'rpc' ? (rpc[data.name] || (() => ok(true)))(data.payload || {}) : 'ok'),
        boot: () => {
            document.body.style.background = 'radial-gradient(1100px 640px at 50% -8%,#1b2224 0%,transparent 62%),#22272b';
            const q = new URLSearchParams(location.search);
            if (q.get('view') === 'paper') { showPaper(detail(91)); return; }
            if (q.get('view') === 'place') { placeHud({ keys: [{ k: 'E', l: 'Place' }, { k: 'G', l: 'Cancel' }, { k: 'Scroll', l: 'Rotate', wide: true }] }); return; }
            if (q.get('view') === 'display') { displayOpen({ society: 'Burgershot', register: 'Front Counter', employee: 'Jordan Vale' }); displayCheckout({ invoice: Object.assign(inv(1, {}), { items: [{ label: 'Bleeder Burger', amount: 8.99, quantity: 2 }], subtotal: 17.98, vatRate: 0.08, vat: 1.44, total: 19.42 }) }); return; }
            if (q.get('view') === 'pos') { openPos({ register: { id: 'r1', label: 'Burgershot Counter', societyLabel: 'Burgershot' }, vatRate: 0.08, menu: templates.slice(0, 3), nearby: [{ id: 3, name: 'Rafael Salas', distance: 1.2 }] }); return; }
            S.account = q.get('account') || 'personal';
            open({ ctx, page: q.get('page') || 'overview' });
            if (q.get('modal') === 'create') createInvoice();
            if (q.get('modal') === 'ref') payByReference('PDM-91K7QZ');
            if (q.get('modal') === 'tpl') templateModal(null);
            if (q.get('modal') === 'group') setTimeout(() => groupModal(null), 300);
            if (q.get('rail')) openRail(+q.get('rail'));
        },
    };
})();

(function bootMock() {
    if (typeof window.invokeNative === 'function') return;
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => window.Mock.boot());
    else window.Mock.boot();
})();
