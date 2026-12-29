'use strict';
// Browser preview only. The game never loads this file: it is not in fxmanifest.lua and core.js skips it when
// window.invokeNative exists. It answers every callback with realistic data that reacts to what you do.

(() => {
  const now = () => Math.floor(Date.now() / 1000);
  const wait = (ms) => new Promise((resolve) => { setTimeout(resolve, ms); });
  const iso = (offset) => new Date(Date.now() - offset * 86400000).toLocaleDateString('en-CA');
  const clone = (value) => JSON.parse(JSON.stringify(value));
  const fail = (error) => { throw new Error(error); };
  const money = (value) => `$${Number(value).toLocaleString('en-US')}`;

  const PERMISSIONS = [
    ['viewStats', 'View statistics', 'Dashboard tiles, activity chart and who is online'], ['viewTransactions', 'View transactions', 'Ledger, spending chart and CSV copy'],
    ['depositFunds', 'Deposit funds', 'Move own money into the safe'], ['withdrawFunds', 'Withdraw funds', 'Take money out and pay other businesses'],
    ['hireEmployees', 'Hire employees', 'Invite players to the company'], ['fireEmployees', 'Fire employees', 'Dismiss online and offline staff'],
    ['promoteEmployees', 'Promote employees', 'Promote or demote lower ranks'], ['manageSalaries', 'Manage salaries', 'Custom pay, bonuses and the forecast'],
    ['orderSupplies', 'Order supplies', 'Spend safe money in the store'], ['manageOutfits', 'Manage outfits', 'Create and edit rank uniforms'],
  ].map(([key, label, hint]) => ({ key, label, hint }));
  const allow = (count) => Object.fromEntries(PERMISSIONS.slice(0, count).map((entry) => [entry.key, true]));

  const config = {
    version: '1.0.0', currency: '$', framework: 'qbx', banking: 'internal', inventory: 'ox', quickAmounts: [1000, 5000, 10000, 25000, 50000],
    salaryMax: 5000, bonusMax: 50000, permissions: PERMISSIONS, accentPresets: ['#08afa2', '#3b82f6', '#8b5cf6', '#f0b43c', '#3dd68c', '#94a3b8'],
    danger: '229 72 77', defaultAccent: '8 175 162', paycheckEnabled: true, paycheckMinutes: 30, maxGrade: 50, hireDistance: 10,
    points: { npcModel: 's_m_m_highsec_01', npcScenario: 'WORLD_HUMAN_CLIPBOARD', propModel: 'prop_laptop_01a', slots: 50, weight: 100000 },
  };

  const db = {
    balance: 268418, nextId: 500,
    job: { name: 'police', label: 'Los Santos Police', type: 'leo', society: 'police', accent: '#08afa2', logo: '', logoLocked: false, defaultStash: 2, deliveryMinutes: 120, societyPayroll: true },
    grades: [
      { grade: 0, label: 'Recruit', salary: 50, permissions: {}, bossAccess: false }, { grade: 1, label: 'Officer', salary: 75, permissions: allow(1), bossAccess: false },
      { grade: 2, label: 'Sergeant', salary: 100, permissions: allow(3), bossAccess: false }, { grade: 3, label: 'Lieutenant', salary: 125, permissions: allow(7), bossAccess: true },
      { grade: 4, label: 'Chief', salary: 150, permissions: allow(10), bossAccess: true },
    ],
    staff: [
      ['AHU70510', 'Marcus Hale', 4, 12, 459400, 'active'], ['YKH13986', 'Dana Whitlock', 3, 31, 402500, 'active'], ['PLM20441', 'Rosa Ibarra', 3, null, 377200, 'offline'],
      ['QWE88210', 'Theo Lindqvist', 2, 44, 301900, 'idle'], ['ZXC44907', 'Priya Raman', 2, 9, 288100, 'active'], ['BNM11872', 'Owen Castellano', 1, 27, 190300, 'off'],
      ['RTY55038', 'Mei Tanaka', 1, null, 171800, 'offline'], ['FGH90264', 'Jonah Pryce', 1, 52, 96400, 'active'], ['VBN31775', 'Elena Vasquez-Montgomery', 0, 18, 22300, 'active'],
      ['TGB66419', 'Samuel Okafor', 0, null, 8100, 'offline'],
    ].map(([citizenid, name, grade, serverId, seconds, state]) => ({ citizenid, name, grade, serverId: serverId ?? undefined, seconds, state, salary: null, overrides: null })),
    ledger: [],
    items: [
      ['bandage', 'Bandage', 'medical', 45, 0, 30], ['medkit', 'First Aid Kit', 'medical', 180, 1, -1], ['radio', 'Encrypted Radio', 'equipment', 350, 0, -1], ['armour', 'Ballistic Vest', 'equipment', 900, 1, 180],
      ['handcuffs', 'Handcuffs', 'equipment', 120, 0, -1], ['repairkit', 'Vehicle Repair Kit', 'vehicle', 260, 0, 60], ['spikestrip', 'Spike Strip', 'vehicle', 640, 2, -1], ['ammo-9', '9mm Rounds', 'armoury', 6, 1, 90],
      ['weapon_stungun', 'Taser', 'armoury', 1200, 1, 240], ['weapon_carbinerifle', 'Carbine Rifle', 'armoury', 8500, 3, 720], ['water', 'Water Bottle', 'general', 5, 0, 15], ['sandwich', 'Sandwich', 'general', 9, 0, 15],
    ].map(([item, label, category, price, minGrade, deliveryMinutes], index) => ({ id: index + 1, item, label, category, price, minGrade, deliveryMinutes })),
    points: [
      { id: 1, kind: 'boss', mode: 'target', label: 'Chief office', x: 447.98, y: -973.36, z: 30.69, heading: 180, radius: 1.2, model: '', scenario: '', minGrade: 0, slots: 50, weight: 100000 },
      { id: 2, kind: 'stash', mode: 'prop', label: 'Evidence room', x: 474.2, y: -994.1, z: 26.27, heading: 90, radius: 1.2, model: 'prop_box_ammo03a', scenario: '', minGrade: 1, slots: 80, weight: 250000 },
      { id: 3, kind: 'stash', mode: 'target', label: 'Supply closet', x: 459.9, y: -981.0, z: 30.69, heading: 0, radius: 1, model: '', scenario: '', minGrade: 0, slots: 50, weight: 100000 },
      { id: 4, kind: 'wardrobe', mode: 'marker', label: 'Locker room', x: 462.1, y: -999.2, z: 30.69, heading: 0, radius: 1.2, model: '', scenario: '', minGrade: 0, slots: 50, weight: 100000 },
      { id: 5, kind: 'duty', mode: 'npc', label: 'Front desk', x: 441.1, y: -978.9, z: 30.69, heading: 175, radius: 1.2, model: 's_m_m_highsec_01', scenario: 'WORLD_HUMAN_CLIPBOARD', minGrade: 0, slots: 50, weight: 100000 },
    ],
    outfits: [
      { id: 1, name: 'Patrol uniform', gender: 'male', grades: [0, 1, 2] }, { id: 2, name: 'Patrol uniform', gender: 'female', grades: [0, 1, 2] }, { id: 3, name: 'Tactical response', gender: 'male', grades: [2, 3, 4] },
      { id: 4, name: 'Command dress', gender: 'male', grades: [3, 4] }, { id: 5, name: 'Motorcycle unit', gender: 'male', grades: [1, 2, 3] },
    ],
    companies: [
      { name: 'police', label: 'Los Santos Police', logo: '', accent: '8 175 162', grades: 5, points: 5, items: 12, society: 'police' }, { name: 'ambulance', label: 'Pillbox Medical', logo: '', accent: '88 166 255', grades: 6, points: 4, items: 9, society: 'ambulance' },
      { name: 'mechanic', label: 'Hayes Autos', logo: '', accent: '240 180 60', grades: 4, points: 3, items: 14, society: 'mechanic' }, { name: 'bean_cafe', label: 'Bean Cafe', logo: '', accent: '139 92 246', grades: 2, points: 0, items: 0, society: 'bean_cafe' },
    ],
    templates: [
      { id: 1, name: 'Weekly medical supplies', stash: 3, mode: 'schedule', everyHours: 168, nextRun: now() + 198000, createdBy: 'Marcus Hale', items: [{ id: 1, qty: 40, min: 0 }, { id: 2, qty: 12, min: 0 }] },
      { id: 2, name: 'Water and food', stash: 3, mode: 'lowstock', everyHours: 0, nextRun: 0, createdBy: 'Dana Whitlock', items: [{ id: 11, qty: 60, min: 20 }, { id: 12, qty: 40, min: 15 }] },
      { id: 3, name: 'New recruit kit', stash: 2, mode: 'manual', everyHours: 0, nextRun: 0, createdBy: 'Marcus Hale', items: [{ id: 3, qty: 1, min: 0 }, { id: 5, qty: 2, min: 0 }] },
    ],
    audit: [], inbox: [], lastRead: 4, payday: now() + 1093,
  };

  const orderLines = (pairs) => pairs.map(([id, qty]) => { const item = db.items.find((entry) => entry.id === id); return { id, qty, item: item.item, label: item.label, price: item.price }; });
  const totalOf = (lines) => lines.reduce((sum, line) => sum + line.price * line.qty, 0);
  const makeOrder = (id, pairs, status, source, orderedBy, created, due) => {
    const items = orderLines(pairs);
    return { id, stash: 2, items, pending: status === 'delivered' ? [] : clone(items), total: totalOf(items), status, source, orderedBy, createdAt: now() - created, deliverAt: now() + due, deliveredAt: status === 'delivered' ? now() + due : 0 };
  };
  db.orders = [
    makeOrder('ORD-7KQ2MZ4H', [[8, 250], [4, 6]], 'pending', 'manual', 'Marcus Hale', 4200, 2994), makeOrder('ORD-W3XN8RPD', [[1, 40], [2, 12]], 'pending', 'schedule', 'Auto restock', 600, 6600),
    makeOrder('ORD-5TBV9LCA', [[6, 10]], 'delivered', 'manual', 'Dana Whitlock', 91000, -87400), makeOrder('ORD-H2JD6YEF', [[9, 4]], 'cancelled', 'manual', 'Rosa Ibarra', 183000, -168600),
  ];

  // two weeks of believable bookkeeping
  const seed = [
    [0, 9, 'deposit', 24500, 'Marcus Hale', 'Impound lot takings', ''], [0, 8, 'order', -6900, 'Marcus Hale', '2 items to Evidence room', 'ORD-7KQ2MZ4H'], [0, 6, 'payroll', -4180, 'System', 'Payroll for 6 employees', 'PAY-9XJ4KQ2M'],
    [0, 4, 'transfer_in', 12000, 'Nora Fields', 'From Hayes Autos: Tow contract, June', 'TX-4MNB7RT2'], [1, 3, 'withdraw', -15000, 'Dana Whitlock', 'Training day catering', ''], [1, 5, 'payroll', -5120, 'System', 'Payroll for 8 employees', 'PAY-2WRT8NVC'],
    [1, 9, 'deposit', 31000, 'Marcus Hale', '', ''], [2, 2, 'transfer_out', -8400, 'Marcus Hale', 'To Pillbox Medical: Invoice 114, first aid course', 'TX-8KLP3QWZ'], [2, 7, 'payroll', -4760, 'System', 'Payroll for 7 employees', 'PAY-6HGF5DSA'],
    [2, 11, 'external', 9200, 'fines', 'Traffic citations', ''], [3, 4, 'bonus', -6000, 'Marcus Hale', 'Bonus for Officer rank: Bank job response', 'BON-3ZXC7VBN'], [3, 8, 'order', -3960, 'Auto restock', '2 items to Supply closet', 'ORD-W3XN8RPD'],
    [4, 5, 'deposit', 18750, 'Rosa Ibarra', '', ''], [4, 6, 'payroll', -5340, 'System', 'Payroll for 8 employees', 'PAY-7YUI9OPL'], [5, 3, 'withdraw', -22000, 'Marcus Hale', 'New cruiser down payment', ''], [5, 9, 'transfer_in', 7500, 'Nora Fields', 'From Hayes Autos: Escort service', 'TX-5CVB2NMK'],
    [6, 6, 'payroll', -4480, 'System', 'Payroll for 7 employees', 'PAY-1QAZ4WSX'], [6, 7, 'external', 11300, 'fines', 'Parking enforcement', ''], [8, 4, 'order', -2600, 'Dana Whitlock', '1 item to Evidence room', 'ORD-5TBV9LCA'], [9, 6, 'refund', 4800, 'Rosa Ibarra', 'Order cancelled', 'ORD-H2JD6YEF'],
  ];
  seed.forEach(([day, hour, type, amount, actor, memo, reference], index) => { db.ledger.push({ id: 4820 - index, type, amount, actor, memo, reference, at: now() - day * 86400 - hour * 1500 - 300 }); });
  db.ledger.sort((a, b) => b.at - a.at).forEach((row, index) => { row.id = 4820 - index; });
  for (let index = 0; index < 60; index++) db.ledger.push({ id: 4799 - index, type: index % 3 ? 'payroll' : 'deposit', amount: index % 3 ? -(3900 + (index * 137) % 1800) : 14000 + (index * 911) % 9000, actor: index % 3 ? 'System' : 'Marcus Hale', memo: index % 3 ? 'Payroll for 7 employees' : '', reference: '', at: now() - (10 + index) * 86400 });

  [
    ['alert', 'alert', 'Marcus Hale', '', 'Marcus Hale moved $104,000 within 10 minutes.'], ['transfer', 'info', 'Marcus Hale', '', '$8,400 to Pillbox Medical · TX-8KLP3QWZ'], ['hire', 'info', 'Dana Whitlock', 'Elena Vasquez-Montgomery', 'Hired as Recruit'],
    ['salary', 'info', 'Marcus Hale', 'Dana Whitlock', '$125 to $400'], ['permissions', 'info', 'Marcus Hale', 'Priya Raman', '+orderSupplies -withdrawFunds'], ['grade_edit', 'info', 'Marcus Hale', '', 'Sergeant: salary $90 to $100, +viewTransactions'],
    ['withdraw', 'info', 'Dana Whitlock', '', '$15,000 · Training day catering'], ['fire', 'info', 'Marcus Hale', 'Victor Lamb', 'Dismissed while offline'], ['promote', 'info', 'Marcus Hale', 'Priya Raman', 'Officer to Sergeant'], ['order', 'info', 'Marcus Hale', '', 'ORD-7KQ2MZ4H for $6,900'],
    ['outfit_add', 'info', 'Dana Whitlock', '', 'Motorcycle unit'], ['settings', 'info', 'Marcus Hale', '', 'Changed delivery time, logo'],
  ].forEach(([action, severity, actor, target, details], index) => db.audit.push({ id: 900 - index, action, severity, actor, target, details, at: now() - index * 9100 - 400 }));
  [
    ['transfer', 'success', 'Transfer received', 'Hayes Autos paid $12,000. Tow contract, June'], ['delivery', 'success', 'Delivery arrived', 'Order ORD-5TBV9LCA is in Evidence room.'], ['alert', 'warning', 'Unusual spending', 'Marcus Hale moved $104,000 within 10 minutes.'],
    ['hire', 'success', 'New employee', 'Elena Vasquez-Montgomery joined as Recruit, invited by Dana Whitlock.'], ['restock', 'warning', 'Restock skipped', 'Water and food: The safe does not hold that much.'], ['fire', 'info', 'Employee dismissed', 'Victor Lamb was let go by Marcus Hale.'],
  ].forEach(([kind, severity, title, message], index) => db.inbox.push({ id: 6 - index, kind, severity, title, message, at: now() - index * 14000 - 900 }));

  /* Small helpers over the sample data -------------------------------------- */

  let mode = 'boss';
  let asAdmin = false;
  const grade = (number) => db.grades.find((entry) => entry.grade === Number(number)) || fail('That rank does not exist.');
  const member = (id) => db.staff.find((entry) => entry.citizenid === id) || fail('They no longer work here.');
  const top = () => Math.max(...db.grades.map((entry) => entry.grade));
  const rank = () => (asAdmin ? config.maxGrade + 1 : top());
  const ranks = () => db.grades.map(({ grade: number, label }) => ({ grade: number, label })).sort((a, b) => a.grade - b.grade);
  const stashes = () => db.points.filter((point) => point.kind === 'stash').map(({ id, label }) => ({ id, label }));
  const triplet = (hex) => [1, 3, 5].map((start) => parseInt(hex.slice(start, start + 2), 16)).join(' ');
  const push = (topic, extra = {}) => window.postMessage({ action: 'push', data: { topic, ...extra } }, '*');
  const audit = (action, details, target = '') => { db.audit.unshift({ id: db.nextId++ + 500, action, severity: 'info', actor: 'Marcus Hale', target, details, at: now() }); };
  const book = (type, amount, memo = '', reference = '') => {
    if (db.balance + amount < 0) fail('The safe does not hold that much.');
    db.balance += amount;
    db.ledger.unshift({ id: db.ledger[0].id + 1, type, amount, actor: 'Marcus Hale', memo, reference, at: now() });
  };
  const amountOf = (value) => (Number.isInteger(value) && value > 0 ? value : fail('Enter a valid amount.'));
  const salaryOf = (entry) => entry.salary ?? grade(entry.grade).salary;
  const describeJob = () => ({ name: db.job.name, label: db.job.label, logo: db.job.logo, accent: triplet(db.job.accent) });

  const staffRow = (entry) => ({
    citizenid: entry.citizenid, name: entry.name, serverId: entry.serverId, online: entry.state !== 'offline', onDuty: entry.state === 'active' || entry.state === 'idle', idle: entry.state === 'idle',
    grade: entry.grade, gradeLabel: grade(entry.grade).label, salary: salaryOf(entry), customSalary: entry.salary !== null, overrides: entry.overrides, seconds: entry.seconds, editable: entry.grade < rank(),
  });

  const filterLedger = ({ search = '', type, from, to }) => db.ledger.filter((row) => {
    const needle = search.toLowerCase().replace('#', '');
    const day = new Date(row.at * 1000).toLocaleDateString('en-CA');
    return (!needle || [row.id, row.type.replace('_', ' '), row.actor, row.memo, row.reference].some((value) => String(value).toLowerCase().includes(needle))) && (!type || row.type === type) && (!from || day >= from) && (!to || day <= to);
  });
  const paginate = (rows, page = 1, size = 40) => ({ rows: rows.slice((page - 1) * size, page * size), total: rows.length, page, pages: Math.max(1, Math.ceil(rows.length / size)) });

  const settings = () => ({
    ...db.job, bossGrades: db.grades.filter((entry) => entry.bossAccess || entry.grade === top()).map((entry) => entry.grade), stashes: stashes(), balance: db.balance,
    grades: ranks().map((entry) => ({ ...entry, isOwner: entry.grade === top(), editable: entry.grade < rank() && entry.grade !== top() })),
  });

  const placeOrder = (lines, stash, source) => {
    if (!lines.length) fail('Your cart is empty.');
    const items = orderLines(lines.map((line) => [line.id, line.qty]));
    const total = totalOf(items);
    const id = `ORD-${Math.random().toString(36).slice(2, 10).toUpperCase().padEnd(8, 'X')}`;
    book('order', -total, `${items.length} items`, id);
    db.orders.unshift({ id, stash, items, pending: clone(items), total, status: 'pending', source, orderedBy: 'Marcus Hale', createdAt: now(), deliverAt: now() + db.job.deliveryMinutes * 60, deliveredAt: 0 });
    audit('order', `${id} for ${money(total)}`);
    push('orders');
    return { id, total, message: `Order placed for ${money(total)}.` };
  };

  const shift = (entry, target) => {
    if (target >= rank()) fail('You can only promote up to the rank below your own.');
    const before = grade(entry.grade).label;
    const isUp = target > entry.grade;
    entry.grade = target;
    audit(isUp ? 'promote' : 'demote', `${before} to ${grade(target).label}`, entry.name);
    return { message: `${entry.name} is now ${grade(target).label}.` };
  };

  /* Server requests ---------------------------------------------------------- */

  const SERVER = {
    'dashboard:get': () => ({
      balance: db.balance, recent: db.ledger.slice(0, 40), stats: { employees: db.staff.length, ranks: db.grades.length, revenueToday: db.ledger.filter((row) => row.amount > 0 && row.type !== 'refund' && row.at > now() - 86400).reduce((sum, row) => sum + row.amount, 0) },
      activity: [6, 7, 4, 0, 5, 8, 9, 7, 6, 3, 5, 8, 7, 6].map((count, index) => ({ day: iso(13 - index), count, seconds: count * (7200 + (index * 977) % 5400) })), online: db.staff.filter((entry) => entry.state !== 'offline').map(staffRow),
    }),
    'finance:deposit': ({ amount }) => { book('deposit', amountOf(amount)); audit('deposit', money(amount)); return { message: `${money(amount)} deposited.` }; },
    'finance:withdraw': ({ amount }) => {
      book('withdraw', -amountOf(amount));
      audit('withdraw', money(amount));
      if (amount >= 50000) Toast.show({ type: 'warning', title: 'Unusual spending', message: `Marcus Hale moved ${money(amount)} in a single withdrawal.` });
      return { message: `${money(amount)} withdrawn.` };
    },
    'finance:transfer': ({ target, amount, memo }) => {
      const label = db.companies.find((company) => company.name === target).label;
      book('transfer_out', -amountOf(amount), `To ${label}: ${memo || 'Business transfer'}`, 'TX-7PREVIEW');
      audit('transfer', `${money(amount)} to ${label}`);
      return { message: `${money(amount)} sent to ${label}.` };
    },
    'finance:overview': () => {
      const groups = { deposit: 'deposits', external: 'deposits', refund: 'orders', order: 'orders', withdraw: 'withdrawals', payroll: 'payroll', bonus: 'payroll', transfer_in: 'transfers', transfer_out: 'transfers' };
      const days = [6, 5, 4, 3, 2, 1, 0].map((offset) => ({ day: iso(offset), inflow: {}, outflow: {} }));
      db.ledger.forEach((row) => {
        const day = days.find((entry) => entry.day === new Date(row.at * 1000).toLocaleDateString('en-CA'));
        if (!day) return;
        const side = row.amount > 0 ? day.inflow : day.outflow;
        side[groups[row.type]] = (side[groups[row.type]] || 0) + Math.abs(row.amount);
      });
      return { balance: db.balance, days, businesses: db.companies.filter((company) => company.name !== db.job.name).map(({ name, label }) => ({ name, label })) };
    },
    'finance:history': (filter) => {
      const rows = filterLedger(filter);
      const sum = (sign) => Math.abs(rows.filter((row) => row.amount * sign > 0).reduce((total, row) => total + row.amount, 0));
      return { ...paginate(rows, filter.page), incoming: sum(1), outgoing: sum(-1) };
    },
    'finance:export': (filter) => {
      const rows = filterLedger(filter);
      if (!rows.length) fail('Nothing to copy with these filters.');
      return { count: rows.length, csv: ['ID,Date,Type,Amount,Name,Memo,Reference', ...rows.map((row) => `${row.id},${new Date(row.at * 1000).toISOString().slice(0, 16).replace('T', ' ')},"${row.type}",${row.amount},"${row.actor}","${row.memo}","${row.reference}"`)].join('\n') };
    },
    'employees:list': () => ({ rows: db.staff.map(staffRow), grades: ranks(), societyPayroll: db.job.societyPayroll }),
    'employees:detail': ({ citizenid }) => ({
      hiredAt: now() - 86400 * 74, weekSeconds: Math.round(member(citizenid).seconds * 0.09),
      shifts: [0, 1, 2, 4, 5].map((day) => ({ clockIn: now() - day * 86400 - 13200, clockOut: day ? now() - day * 86400 - 2700 : member(citizenid).state === 'offline' ? now() - 2700 : 0, active: 9300 - day * 640, idle: day * 310 })),
    }),
    'employees:nearby': () => ({ players: [{ serverId: 63, name: 'Hannah Brandt', distance: 1.8, job: 'Unemployed' }, { serverId: 71, name: 'Luis Ferreira', distance: 4.2, job: 'Bean Cafe' }] }),
    'employees:invite': ({ serverId }) => ({ message: `Invite sent to ${serverId === 63 ? 'Hannah Brandt' : 'Luis Ferreira'}.` }),
    'employees:inviteOffline': ({ citizenid }) => (citizenid.length < 4 ? fail('No character with that ID.') : { message: 'Nadia Kerr gets the invite on their next login.' }),
    'employees:shift': ({ citizenid, direction }) => {
      const entry = member(citizenid);
      const order = ranks().map((item) => item.grade);
      const target = order[order.indexOf(entry.grade) + (direction === 'up' ? 1 : -1)];
      return shift(entry, target ?? fail(direction === 'up' ? 'They already have the highest rank.' : 'They already have the lowest rank.'));
    },
    'employees:setGrade': ({ citizenid, grade: number }) => shift(member(citizenid), number),
    'employees:salary': ({ citizenid, salary, reset }) => {
      const entry = member(citizenid);
      if (!reset && !(Number.isInteger(salary) && salary >= 0 && salary <= config.salaryMax)) fail(`Salary must be between 0 and ${money(config.salaryMax)}.`);
      entry.salary = reset ? null : salary;
      audit('salary', `Now ${money(salaryOf(entry))}`, entry.name);
      return { message: `${entry.name} now earns ${money(salaryOf(entry))}.` };
    },
    'employees:permissions': ({ citizenid, overrides }) => { member(citizenid).overrides = clone(overrides); audit('permissions', Object.entries(overrides).map(([key, on]) => (on ? '+' : '-') + key).join(' ') || 'Overrides cleared', member(citizenid).name); return { message: `Permissions saved for ${member(citizenid).name}.` }; },
    'employees:fire': ({ citizenid }) => { const { name } = member(citizenid); db.staff = db.staff.filter((entry) => entry.citizenid !== citizenid); audit('fire', 'Dismissed', name); return { message: `${name} no longer works here.` }; },
    'grades:list': () => ({
      canEdit: true, rows: [...db.grades].sort((a, b) => a.grade - b.grade).map((entry) => ({ ...entry, isOwner: entry.grade === top(), active: entry.grade === top() ? 10 : Object.values(entry.permissions).filter(Boolean).length, employees: db.staff.filter((person) => person.grade === entry.grade).length, editable: entry.grade < rank() })),
    }),
    'grades:save': (data) => {
      if (!data.label?.trim()) fail('Give the rank a name.');
      if (!(data.grade >= 0 && data.grade <= config.maxGrade)) fail(`The grade number must be between 0 and ${config.maxGrade}.`);
      if (data.grade >= rank()) fail('You can only change ranks below your own.');
      const occupant = db.grades.find((entry) => entry.grade === data.grade && entry.grade !== data.original);
      if (occupant && !data.swap) fail(`Number ${data.grade} is already used by ${occupant.label}.`);
      const swap = (number) => (number === data.original ? data.grade : occupant && number === data.grade ? data.original : number);
      const next = { grade: data.grade, label: data.label, salary: data.salary, permissions: data.permissions, bossAccess: data.bossAccess };
      if (data.original === undefined) db.grades.push(next);
      else {
        db.grades = db.grades.map((entry) => (entry.grade === data.original ? next : { ...entry, grade: swap(entry.grade) }));
        db.staff.forEach((entry) => { entry.grade = swap(entry.grade); });
        db.items.forEach((item) => { item.minGrade = swap(item.minGrade); });
        db.outfits.forEach((outfit) => { outfit.grades = outfit.grades.map(swap); });
      }
      audit('grade_edit', `${data.label} saved`);
      return { message: `${data.label} saved.` };
    },
    'grades:delete': ({ grade: number, moveTo }) => {
      const people = db.staff.filter((entry) => entry.grade === number);
      if (people.length && moveTo === undefined) fail('Pick the rank these employees should move to.');
      const { label } = grade(number);
      people.forEach((entry) => { entry.grade = moveTo; });
      db.grades = db.grades.filter((entry) => entry.grade !== number);
      db.outfits.forEach((outfit) => { outfit.grades = outfit.grades.filter((entry) => entry !== number); });
      audit('grade_delete', label);
      return { message: `${label} removed.` };
    },
    'payroll:forecast': () => {
      if (db.payday <= now()) db.payday = now() + 1800;
      const rows = db.staff.filter((entry) => entry.state !== 'offline').map((entry) => {
        const status = entry.state;
        const share = status === 'off' ? 0 : status === 'idle' ? 0.31 : 0.39;
        return { citizenid: entry.citizenid, name: entry.name, grade: entry.grade, gradeLabel: grade(entry.grade).label, salary: salaryOf(entry), status, earned: Math.floor(salaryOf(entry) * share), projected: Math.floor(salaryOf(entry) * (status === 'active' ? 1 : share)), editable: entry.grade < rank() };
      }).sort((a, b) => b.grade - a.grade);
      return { enabled: true, rows, total: rows.reduce((sum, row) => sum + row.projected, 0), balance: db.balance, funded: db.job.societyPayroll, nextAt: db.payday, now: now(), minutes: 30, grades: ranks(), bonusMax: config.bonusMax };
    },
    'payroll:bonus': ({ target, citizenid, grade: number, amount }) => {
      if (amount > config.bonusMax) fail(`A bonus can be up to ${money(config.bonusMax)} each.`);
      const people = db.staff.filter((entry) => entry.state !== 'offline' && (target === 'grade' ? entry.grade === number : entry.citizenid === citizenid));
      const label = target === 'grade' ? `${grade(number).label} rank` : people[0].name;
      book('bonus', -amountOf(amount) * people.length, `Bonus for ${label}`, 'BON-PREVIEW1');
      audit('bonus', `${label} · ${people.length} x ${money(amount)}`);
      return { message: `${money(amount * people.length)} paid to ${people.length} ${people.length === 1 ? 'employee' : 'employees'}.` };
    },
    'store:get': () => ({ items: db.items, stashes: stashes(), grades: ranks(), orders: db.orders, templates: db.templates, balance: db.balance, defaultStash: db.job.defaultStash, deliveryMinutes: db.job.deliveryMinutes, maxQuantity: 500, now: now() }),
    'store:pay': ({ lines, stash }) => placeOrder(lines, stash, 'manual'),
    'store:cancel': ({ id }) => { const order = db.orders.find((entry) => entry.id === id); order.status = 'cancelled'; book('refund', order.total, 'Order cancelled', id); audit('order_cancel', id); return { message: `Order cancelled, ${money(order.total)} refunded.` }; },
    'store:saveTemplate': (data) => {
      if (!data.name.trim()) fail('Give the template a name.');
      if (data.mode === 'lowstock' && !data.items.some((item) => item.min)) fail('Set a minimum for at least one item.');
      const entry = { ...data, id: data.id || db.nextId++, nextRun: data.mode === 'schedule' ? now() + data.everyHours * 3600 : 0, createdBy: 'Marcus Hale' };
      db.templates = data.id ? db.templates.map((other) => (other.id === data.id ? entry : other)) : [...db.templates, entry];
      return { message: 'Template saved.' };
    },
    'store:runTemplate': ({ id }) => { const entry = db.templates.find((other) => other.id === id); return placeOrder(entry.items, entry.stash, 'template'); },
    'store:deleteTemplate': ({ id }) => { db.templates = db.templates.filter((entry) => entry.id !== id); return { message: 'Template removed.' }; },
    'wardrobe:list': () => {
      const canManage = mode !== 'wardrobe';
      const outfits = db.outfits.map((outfit) => ({ ...outfit, unlocked: asAdmin || outfit.grades.includes(canManage ? top() : 1) }));
      return { grades: ranks(), canManage, outfits: outfits.filter((outfit) => canManage || outfit.unlocked) };
    },
    'wardrobe:data': ({ id }) => ({ ...db.outfits.find((outfit) => outfit.id === id), data: {} }),
    'wardrobe:save': ({ id, name, grades, outfit }) => {
      const old = db.outfits.find((entry) => entry.id === id);
      const entry = { id: id || db.nextId++, name, grades, gender: outfit?.gender || old?.gender || 'male' };
      db.outfits = old ? db.outfits.map((other) => (other.id === id ? entry : other)) : [...db.outfits, entry];
      audit(old ? 'outfit_edit' : 'outfit_add', name);
      return { message: `${name} saved.` };
    },
    'wardrobe:delete': ({ id }) => { const { name } = db.outfits.find((outfit) => outfit.id === id); db.outfits = db.outfits.filter((outfit) => outfit.id !== id); audit('outfit_delete', name); return { message: `${name} deleted.` }; },
    'profile:get': () => ({ ...settings(), summary: { orders: 23, employees: db.staff.length, payroll: 214680, revenue: 1284500 } }),
    'profile:save': (data) => {
      if (!data.label.trim()) fail('Give the company a name.');
      if (!/^#?[\da-f]{6}$/i.test(data.accent)) fail('Enter a colour like #08afa2.');
      if (data.logo && !/^https:\/\//.test(data.logo)) fail('Use a direct https link to an image.');
      Object.assign(db.job, data, { accent: `#${data.accent.replace('#', '').toLowerCase()}` });
      db.grades.forEach((entry) => { if (entry.grade !== top()) entry.bossAccess = data.bossGrades.includes(entry.grade); });
      audit('settings', 'Company settings saved');
      return { message: 'Company settings saved.', job: describeJob() };
    },
    'audit:list': ({ search = '', alertsOnly, page }) => paginate(db.audit.filter((row) => (!alertsOnly || row.severity === 'alert') && [row.action, row.actor, row.target, row.details].some((value) => value.toLowerCase().includes(search.toLowerCase()))), page),
    'inbox:list': () => ({ rows: db.inbox.map((row) => ({ ...row, unread: row.id > db.lastRead })) }),
    'inbox:read': () => { db.lastRead = 6; return { unread: 0 }; },
    'duty:toggle': () => {
      const entry = db.staff[0];
      const onDuty = entry.state !== 'active';
      entry.state = onDuty ? 'active' : 'off';
      Toast.show({ type: onDuty ? 'success' : 'info', title: onDuty ? 'Clocked in' : 'Clocked out', message: onDuty ? 'Your hours and pay are counting.' : 'Hours and pay are paused.' });
      push('roster');
      return { onDuty };
    },
    'creator:jobs': () => ({ rows: db.companies, suggestedPrefix: '' }),
    'creator:create': ({ name, label, accent }) => {
      if (!/^[a-z0-9_-]{2,40}$/.test(name)) fail('The identifier needs 2 to 40 characters: a-z, 0-9, _ and -.');
      if (db.companies.some((company) => company.name === name)) fail('That identifier is already in use.');
      db.companies.push({ name, label, logo: '', accent: triplet(accent), grades: 2, points: 0, items: 0, society: name });
      return { name, message: `${label} created.` };
    },
    'creator:select': ({ name }) => { const company = db.companies.find((entry) => entry.name === name); return { job: company.name === db.job.name ? describeJob() : company }; },
    'creator:openCompany': () => { setTimeout(() => open('boss', true), 50); return { opened: true }; },
    'creator:delete': ({ confirm }) => { const company = db.companies.find((entry) => entry.name === confirm) || fail('Type the identifier to confirm.'); db.companies = db.companies.filter((entry) => entry !== company); return { message: `${company.label} deleted.` }; },
    'creator:general': settings,
    'creator:catalog': () => ({ items: db.items, grades: ranks(), deliveryMinutes: db.job.deliveryMinutes }),
    'creator:searchItems': ({ search }) => ({ items: [...db.items.map(({ item, label }) => ({ name: item, label })), { name: 'lockpick', label: 'Lockpick' }, { name: 'phone', label: 'Phone' }, { name: 'coffee', label: 'Coffee' }].filter((entry) => `${entry.name} ${entry.label}`.toLowerCase().includes(search.toLowerCase())) }),
    'creator:saveItem': (data) => {
      if (!data.item) fail('Enter the item name the inventory uses.');
      const entry = { ...data, id: data.id || db.nextId++, label: data.label || data.item, category: (data.category || 'general').toLowerCase(), deliveryMinutes: data.deliveryMinutes ?? -1 };
      db.items = data.id ? db.items.map((item) => (item.id === data.id ? entry : item)) : [...db.items, entry];
      return { message: `${entry.label} saved.` };
    },
    'creator:deleteItem': ({ id }) => { db.items = db.items.filter((item) => item.id !== id); return { message: 'Item removed from the catalog.' }; },
    'creator:points': () => ({ rows: db.points, grades: ranks(), hasTarget: true }),
    'creator:savePoint': (data) => {
      const entry = { slots: 50, weight: 100000, ...data, id: data.id || db.nextId++, label: data.label || POINT_KINDS[data.kind].label };
      db.points = data.id ? db.points.map((point) => (point.id === data.id ? entry : point)) : [...db.points, entry];
      return { message: `${entry.label} placed.` };
    },
    'creator:deletePoint': ({ id }) => { const { label } = db.points.find((point) => point.id === id); db.points = db.points.filter((point) => point.id !== id); return { message: `${label} removed.` }; },
  };

  /* Client callbacks ---------------------------------------------------------- */

  const look = {
    gender: 'male',
    parts: [[11, 'Jacket', 55, 0, 391, 3], [8, 'Shirt', 58, 0, 188, 2], [3, 'Arms', 0, 0, 196, 0], [4, 'Trousers', 35, 0, 138, 5], [6, 'Shoes', 25, 0, 101, 0], [9, 'Vest', 0, 0, 43, 0], [7, 'Accessory', 6, 0, 151, 0], [5, 'Bag', 0, 0, 82, 0], [10, 'Decals', 0, 0, 78, 0], [1, 'Mask', 0, 0, 189, 0]]
      .map(([id, label, drawable, texture, maxDrawable, maxTexture]) => ({ id, label, isProp: false, drawable, texture, maxDrawable, maxTexture }))
      .concat([[0, 'Hat', 46, 0, 150, 2], [1, 'Glasses', -1, 0, 41, 0], [2, 'Earpiece', 2, 0, 22, 0], [6, 'Watch', -1, 0, 30, 0], [7, 'Bracelet', -1, 0, 8, 0]].map(([id, label, drawable, texture, maxDrawable, maxTexture]) => ({ id, label, isProp: true, drawable, texture, maxDrawable, maxTexture }))),
  };

  // Simple drawings so the preview shows where item pictures go. In game they come from your inventory.
  const DRAWINGS = {
    bandage: '<rect x="8" y="24" width="48" height="17" rx="8" fill="#e8c9a0" transform="rotate(-35 32 32)"/><rect x="24" y="24" width="16" height="17" fill="#f7e6cd" transform="rotate(-35 32 32)"/>',
    medkit: '<rect x="22" y="12" width="20" height="10" rx="3" fill="none" stroke="#9aa3ad" stroke-width="4"/><rect x="7" y="19" width="50" height="34" rx="5" fill="#f1f3f5"/><path d="M28 27h8v6h6v8h-6v6h-8v-6h-6v-8h6z" fill="#3aa76d"/>',
    radio: '<rect x="38" y="4" width="5" height="20" rx="2" fill="#565e68"/><rect x="19" y="18" width="27" height="42" rx="4" fill="#343a42"/><rect x="24" y="24" width="17" height="10" rx="2" fill="#8fd0c8"/><path d="M25 41h15M25 46h15M25 51h15" stroke="#7a838e" stroke-width="2.5"/>',
    armour: '<path d="M18 8l6 8h16l6-8 8 6-4 14v26a5 5 0 0 1-5 5H19a5 5 0 0 1-5-5V28l-4-14z" fill="#3c4653"/><path d="M20 30h24v10H20zM20 43h11v9H20zM33 43h11v9H33z" fill="#566373"/>',
    handcuffs: '<circle cx="19" cy="38" r="12" fill="none" stroke="#b8c0c9" stroke-width="5"/><circle cx="45" cy="38" r="12" fill="none" stroke="#b8c0c9" stroke-width="5"/><path d="M26 25q6-9 12 0" fill="none" stroke="#8d96a0" stroke-width="4"/>',
    repairkit: '<path d="M24 20v-7h16v7" fill="none" stroke="#9aa3ad" stroke-width="4"/><rect x="7" y="19" width="50" height="33" rx="4" fill="#c9702c"/><rect x="7" y="32" width="50" height="5" fill="#8f4b19"/><rect x="28" y="29" width="8" height="11" rx="2" fill="#e8ebee"/>',
    spikestrip: '<path d="M4 44h56v7H4z" fill="#4a525c"/><path d="M8 44l4-17 4 17zM20 44l4-17 4 17zM32 44l4-17 4 17zM44 44l4-17 4 17z" fill="#b8c0c9"/>',
    'ammo-9': '<rect x="10" y="30" width="44" height="25" rx="3" fill="#8a6a3a"/><path d="M16 30V18q3-8 6 0v12zM29 30V18q3-8 6 0v12zM42 30V18q3-8 6 0v12z" fill="#d9b25f"/>',
    weapon_stungun: '<path d="M8 20h42v12H34l-3 8h-7l-3 16H10l5-24H8z" fill="#e0b92f"/><rect x="46" y="22" width="10" height="8" fill="#343a42"/>',
    weapon_carbinerifle: '<path d="M3 29h11l4-4h26v4h17v4H44v3h-6l3 15h-7l-3-15h-5l-3 9h-6l2-9h-6L3 43z" fill="#4a525c"/><rect x="24" y="20" width="14" height="4" fill="#6b7580"/>',
    water: '<rect x="27" y="5" width="10" height="7" rx="2" fill="#4d8fd6"/><path d="M26 13h12l5 10v32a4 4 0 0 1-4 4H25a4 4 0 0 1-4-4V23z" fill="#a9d6f5"/><rect x="21" y="30" width="22" height="14" fill="#4d8fd6"/>',
    sandwich: '<path d="M8 25q24-22 48 0z" fill="#d9a35c"/><path d="M6 28q6 7 13 0 6 7 13 0 6 7 13 0 6 7 13 0v4H6z" fill="#6bb35a"/><rect x="8" y="34" width="48" height="6" fill="#d9695a"/><path d="M8 41h48v7a6 6 0 0 1-6 6H14a6 6 0 0 1-6-6z" fill="#c78f48"/>',
  };
  const drawing = (name) => (DRAWINGS[name] ? [`data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">${DRAWINGS[name]}</svg>`)}`] : []);

  const CLIENT = {
    itemImages: ({ names }) => Object.fromEntries(names.map((name) => [name, drawing(name)])),
    request: ({ name, data }) => (SERVER[name] || (() => fail(`No sample data for ${name}`)))(data || {}),
    close: () => { setTimeout(() => open(mode, asAdmin), 700); return {}; },
    studioStart: () => look,
    studioSet: ({ id, isProp, drawable, texture }) => { Object.assign(look.parts.find((part) => part.id === id && part.isProp === isProp), { drawable, texture }); return look; },
    studioCamera: () => ({}), studioRotate: () => ({}), studioStop: () => ({}),
    studioCapture: () => ({ gender: 'male', components: [], props: [] }),
    wardrobeWear: ({ id }) => ({ message: `You are wearing ${db.outfits.find((outfit) => outfit.id === id).name}.` }),
    wardrobeCivilian: () => ({ message: 'You are back in your own clothes.' }),
    placeStart: async () => {
      window.postMessage({ action: 'suspend', data: { suspended: true } }, '*');
      window.postMessage({ action: 'hints', data: { hints: [{ key: 'E', label: 'Place', primary: true }, { key: 'Scroll', label: 'Rotate' }, { key: 'Alt', label: 'Fine' }, { key: 'Back', label: 'Cancel' }] } }, '*');
      await wait(1800);
      window.postMessage({ action: 'hints', data: { hints: [] } }, '*');
      window.postMessage({ action: 'suspend', data: { suspended: false } }, '*');
      return { x: 452.318, y: -980.044, z: 30.689, heading: 92 };
    },
    placeHere: () => ({ x: 441.105, y: -978.92, z: 30.69, heading: 176 }),
    placeGoto: () => ({}),
    placeCopy: ({ x, y, z, heading }) => { copyText(`vector4(${x}, ${y}, ${z}, ${heading})`); return {}; },
  };

  window.Mock = {
    async handle(name, data) {
      await wait(60);
      try { return clone({ ok: true, data: await CLIENT[name](clone(data ?? {})) ?? {} }); } catch (error) { return { ok: false, error: error.message }; }
    },
    db, open, toasts, invite, SERVER, CLIENT,
  };

  /* Opening and the preview switcher ------------------------------------------- */

  function open(nextMode = 'boss', isAdmin = nextMode === 'creator') {
    mode = nextMode;
    asAdmin = isAdmin;
    const isStaff = mode === 'wardrobe';
    App.open({
      mode, config, job: mode === 'creator' ? null : describeJob(), unread: mode === 'boss' ? Math.max(0, 6 - db.lastRead) : 0,
      me: {
        id: 'AHU70510', name: isStaff ? 'Jonah Pryce' : 'Marcus Hale', grade: isStaff ? 1 : rank(), gradeLabel: isAdmin ? 'Administrator' : isStaff ? 'Officer' : 'Chief', isAdmin: true, isOwner: !isStaff, asAdmin: isAdmin,
        permissions: isStaff ? {} : allow(10), onDuty: db.staff[0].state === 'active', canToggleDuty: mode !== 'creator',
      },
    });
  }

  async function toasts() {
    const samples = [
      { type: 'info', title: 'While you were away', message: '3 new company messages in your inbox.' }, { type: 'success', title: 'Paycheck', message: '$125 from Los Santos Police.' },
      { type: 'warning', title: 'Unusual spending', message: 'Dana Whitlock moved $60,000 in a single withdrawal.' }, { type: 'error', title: 'Payment failed', message: 'No money was moved.' },
      { type: 'info', message: 'Your rank is now Sergeant.' }, { type: 'success', message: '$5,000 deposited.' }, { type: 'warning', message: 'You moved too far away from the person hiring you.' }, { type: 'error', message: 'The safe does not hold that much.' },
    ];
    for (const sample of samples) { Toast.show(sample); await wait(450); }
  }

  function invite() {
    Invite.show({ company: 'Los Santos Police', rank: 'Officer', salary: 75, currency: '$', by: 'Marcus Hale', leaving: 'Bean Cafe', seconds: 30, accent: '8 175 162', acceptKey: 'Y', declineKey: 'Back' });
  }

  const bar = document.createElement('div');
  bar.style.cssText = 'position:fixed;left:calc(16 * var(--u));top:calc(16 * var(--u));display:flex;gap:calc(6 * var(--u));z-index:70';
  bar.innerHTML = [['boss', 'Boss'], ['wardrobe', 'Wardrobe'], ['creator', 'Creator'], ['toasts', 'Toasts'], ['invite', 'Invite']].map(([key, label]) => `<button class="btn sm" data-preview="${key}">${label}</button>`).join('');
  bar.addEventListener('click', (event) => {
    const key = event.target.dataset.preview;
    if (key === 'toasts') toasts();
    else if (key === 'invite') invite();
    else if (key) open(key);
  });
  document.body.append(bar);
  document.body.classList.add('preview');
  open(new URLSearchParams(window.location.search).get('mode') || 'boss');
})();
