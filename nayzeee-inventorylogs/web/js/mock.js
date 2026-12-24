'use strict';
/* ═══ Browser preview ═══════════════════════════════════════════════════════
   Outside the game (no window.invokeNative) every panel request is answered here with sample
   data, so each page can be opened and checked in a normal browser. In game this file does nothing. */
(function () {
  if (typeof window.invokeNative === 'function') return;

  const now = Math.floor(Date.now() / 1000);
  const ago = s => now - s;
  const ok = data => ({ ok: true, data });
  const pick = (a, i) => a[i % a.length];

  const ITEMS = [
    ['water', 'Water', 500], ['burger', 'Burger', 220], ['bandage', 'Bandage', 115], ['phone', 'Phone', 190], ['lockpick', 'Lockpick', 160],
    ['money', 'Money', 0], ['black_money', 'Dirty Money', 0], ['weed_bag', 'Weed Bag', 100], ['goldbar', 'Gold Bar', 1000], ['diamond', 'Diamond', 50],
    ['radio', 'Radio', 300], ['repairkit', 'Repair Kit', 2500], ['WEAPON_PISTOL', 'Pistol', 1130], ['ammo-9', '9mm Ammo', 7], ['armour', 'Body Armour', 3000],
  ];
  const itemList = ITEMS.map(([name, label, weight]) => ({ name, label, weight, stack: !name.startsWith('WEAPON'), weapon: name.startsWith('WEAPON'), image: null }));
  const label = n => (ITEMS.find(i => i[0] === n) || [n, n])[1];

  const PLAYERS = [
    { id: 1, name: 'Marcus Reed', player: 'NayZeee', charId: 'NZK12345', job: 'Police', jobName: 'police', grade: 'Sergeant' },
    { id: 4, name: 'Lena Ortiz', player: 'lenaa', charId: 'LOX88012', job: 'EMS', jobName: 'ambulance', grade: 'Paramedic' },
    { id: 7, name: 'Dre Washington', player: 'dreW', charId: 'DWA55310', job: 'Mechanic', jobName: 'mechanic', grade: 'Lead' },
    { id: 9, name: 'Sofia Hale', player: 'sofi_h', charId: 'SHA20981', job: 'Unemployed', jobName: 'unemployed', grade: '' },
    { id: 12, name: 'Tommy Vance', player: 'tvance', charId: 'TVA77421', job: 'Taxi', jobName: 'taxi', grade: 'Driver' },
    { id: 15, name: 'Ivy Chen', player: 'ivychen', charId: 'ICH31337', job: 'Lawyer', jobName: 'lawyer', grade: 'Partner' },
  ];
  const TYPES = ['give', 'stash_put', 'stash_take', 'drop', 'pickup', 'trunk_put', 'shop', 'craft', 'created', 'money', 'admin_give', 'glovebox_take', 'suspicious'];
  const DETAIL = {
    give: (a, b, i, n) => `${a} gave ${b} ${label(i)} x${n}`, stash_put: (a, b, i, n) => `${a} put ${label(i)} x${n} in stash police_locker`,
    stash_take: (a, b, i, n) => `${a} took ${label(i)} x${n} from stash gang_stash`, drop: (a, b, i, n) => `${a} dropped ${label(i)} x${n}`,
    pickup: (a, b, i, n) => `${a} picked up ${label(i)} x${n}`, trunk_put: (a, b, i, n) => `${a} put ${label(i)} x${n} in trunk 8KZR291`,
    shop: (a, b, i, n) => `${a} bought ${label(i)} x${n} at 24/7 #3 for $${n * 6}`, craft: (a, b, i, n) => `${a} crafted ${label(i)} x${n} at the mechanic bench`,
    created: (a, b, i, n) => `my_jobs gave ${a} ${label(i)} x${n} (delivery payout)`, money: (a, b, i, n) => `${a} received $${n * 120} from my_jobs (paycheck)`,
    admin_give: (a, b, i, n) => `Staff NayZeee gave ${a} ${label(i)} x${n}`, glovebox_take: (a, b, i, n) => `${a} took ${label(i)} x${n} from glovebox 3PLM118`,
    suspicious: (a, b, i, n) => `${label(i)} x${n} created by unknown_resource for ${a}`,
  };
  const LOGS = Array.from({ length: 140 }, (_, k) => {
    const p = pick(PLAYERS, k * 7), q = pick(PLAYERS, k * 3 + 1), t = pick(TYPES, k * 5 + (k >> 2)), it = pick(ITEMS, k * 11)[0], n = 1 + (k * 13) % 24;
    return { id: 9000 - k, type: t, time: ago(k * 410 + 30), source_name: p.name, source_identifier: p.charId, source_id: p.id,
      target_name: t === 'give' ? q.name : null, target_identifier: t === 'give' ? q.charId : null, target_id: t === 'give' ? q.id : null,
      item_name: it, item_label: label(it), item_count: n, metadata: it.startsWith('WEAPON') ? JSON.stringify({ serial: 'NZ' + (48210 + k), durability: 84, ammo: 12 }) : null,
      inventory_from: t.endsWith('_take') ? 'police_locker' : String(p.id), inventory_to: t.endsWith('_put') ? 'trunk8KZR291' : t === 'give' ? String(q.id) : null,
      coords: `${(215.4 + k).toFixed(2)}, ${(-810.1 - k).toFixed(2)}, 30.73`, resource: t === 'created' || t === 'money' ? 'my_jobs' : t === 'suspicious' ? 'unknown_resource' : null,
      details: DETAIL[t](p.name, q.name, it, n) };
  });
  const VEHS = ['8KZR291', '3PLM118', '61XNT002', 'NZ4LIFE'];
  const invOf = id => [
    { slot: 1, name: 'phone', label: 'Phone', count: 1, metadata: { number: '555-0134' } }, { slot: 2, name: 'water', label: 'Water', count: 4, metadata: {} },
    { slot: 3, name: 'burger', label: 'Burger', count: 2, metadata: {} }, { slot: 4, name: 'WEAPON_PISTOL', label: 'Pistol', count: 1, metadata: { serial: 'NZ48210', durability: 76, ammo: 12 } },
    { slot: 5, name: 'ammo-9', label: '9mm Ammo', count: 48, metadata: {} }, { slot: 6, name: 'bandage', label: 'Bandage', count: 6, metadata: {} },
    { slot: 7, name: 'lockpick', label: 'Lockpick', count: 2, metadata: { durability: 40 } }, { slot: 9, name: 'radio', label: 'Radio', count: 1, metadata: {} },
    { slot: 10, name: 'money', label: 'Money', count: 2450 + id * 10, metadata: {} }, { slot: 12, name: 'repairkit', label: 'Repair Kit', count: 1, metadata: {} },
  ];
  let prefs = { notify: true, sounds: true, flags: true, dupes: true, staff: true };

  /* editor sample files */
  const ED_FILES = {
    items: { label: 'Items', kind: 'item', keyed: true, path: 'ox_inventory/data/items.lua', name: 'items.lua',
      entries: ITEMS.filter(i => !i[0].startsWith('WEAPON') && !i[0].startsWith('ammo')).map(([key, l, w]) => ({ key, label: l, weight: w, stack: true, usable: ['water', 'burger', 'bandage'].includes(key), degrade: key === 'burger' ? 1440 : undefined })) },
    weapons: { label: 'Weapons', kind: 'weapon', keyed: true, categories: true, path: 'ox_inventory/data/weapons.lua', name: 'weapons.lua',
      collections: [{ id: 'Weapons', count: 3 }, { id: 'Components', count: 2 }, { id: 'Ammo', count: 2 }],
      entries: [{ key: 'WEAPON_PISTOL', label: 'Pistol', weight: 1130, ammo: 'ammo-9' }, { key: 'WEAPON_SMG', label: 'SMG', weight: 3084, ammo: 'ammo-9' }, { key: 'WEAPON_KNIFE', label: 'Knife', weight: 300 }] },
    shops: { label: 'Shops', kind: 'shop', keyed: true, path: 'ox_inventory/data/shops.lua', name: 'shops.lua',
      entries: [{ key: 'General', label: '24/7 Store', items: 3, locations: 10, blip: true }, { key: 'Ammunation', label: 'Ammunation', items: 6, locations: 4, groups: false }, { key: 'PoliceArmoury', label: 'Police Armoury', items: 8, locations: 1, groups: true }] },
    stashes: { label: 'Stashes', kind: 'stash', keyed: false, path: 'ox_inventory/data/stashes.lua', name: 'stashes.lua',
      entries: [{ key: 1, label: 'Police lockers', name: 'policelocker', slots: 70, owner: true }, { key: 2, label: 'EMS storage', name: 'emsstash', slots: 50 }] },
    crafting: { label: 'Crafting', kind: 'crafting', keyed: false, path: 'ox_inventory/data/crafting.lua', name: 'crafting.lua',
      entries: [{ key: 1, label: 'Mechanic bench', name: 'mechanic', recipes: 3, locations: 2 }] },
  };
  const ED_VALUES = {
    water: { label: 'Water', weight: 500, client: { status: { thirst: 200000 }, anim: 'drinking', prop: 'bottle', usetime: 2500, notification: 'You quenched your thirst' } },
    General: { name: '24/7 Store', blip: { id: 59, colour: 69, scale: 0.8 }, inventory: [{ name: 'burger', price: 10 }, { name: 'water', price: 10 }, { name: 'phone', price: 450 }], targets: [{ loc: { __vec3: [25.06, -1347.32, 29.5] }, length: 0.7, width: 0.5, heading: 0, minZ: 29.5, maxZ: 29.9, distance: 1.5 }] },
  };
  const entryValue = (file, key) => ED_VALUES[key] || (file === 'shops' ? { name: String(key), inventory: [{ name: 'water', price: 5 }], targets: [] }
    : file === 'stashes' ? { name: 'policelocker', label: 'Police lockers', slots: 70, weight: 70000, owner: true, coords: { __vec3: [461.8, -996.4, 30.7] }, groups: { police: 0 } }
    : file === 'crafting' ? { name: 'mechanic', label: 'Mechanic bench', items: [{ name: 'repairkit', count: 1, duration: 5000, ingredients: { goldbar: 1, lockpick: 2 } }], points: [{ __vec3: [-347.2, -133.7, 39] }] }
    : { label: (ITEMS.find(i => i[0] === key) || [0, key])[1], weight: (ITEMS.find(i => i[0] === key) || [0, 0, 100])[2] });
  const luaOf = v => JSON.stringify(v, null, '\t').replace(/"(\w+)":/g, '$1 =').replace(/\{\s*"__vec3": \[([^\]]*)\]\s*\}/g, 'vec3($1)').replace(/\[/g, '{').replace(/\]/g, '}');

  function request(name, d) {
    switch (name) {
      case 'boot': return ok({
        version: '3.2.0', me: { id: 1, name: 'NayZeee', perms: { view: true, manage: true, global: true, editor: true, rollback: true, wipe: true } },
        server: 'Los Santos RP', framework: 'qbx', oxFramework: 'qbx',
        inventory: { id: 'ox_inventory', label: 'ox_inventory', resource: 'ox_inventory', version: '2.47.9', running: true, storage: true, logging: true, target: true, uniqueKeys: ['serial'],
          pages: [{ key: 'ed_items', label: 'Items', icon: 'fas fa-box', files: [{ id: 'items', label: 'Items' }] }, { key: 'ed_weapons', label: 'Weapons', icon: 'fas fa-gun', files: [{ id: 'weapons', label: 'Weapons' }] },
            { key: 'ed_shops', label: 'Shops', icon: 'fas fa-store', files: [{ id: 'shops', label: 'Shops' }] }, { key: 'ed_stashes', label: 'Stashes', icon: 'fas fa-warehouse', files: [{ id: 'stashes', label: 'Stashes' }] },
            { key: 'ed_crafting', label: 'Crafting', icon: 'fas fa-screwdriver-wrench', files: [{ id: 'crafting', label: 'Crafting' }] }] },
        bridge: { live: true, version: 3, crafting: true, target: true }, editor: true, imageMaxKB: 256,
        types: [{ id: 'all', label: 'Everything' }, { id: 'admin', label: 'Staff actions' }, { id: 'suspicious', label: 'Flagged' }, { id: 'give', label: 'Player to player' }, { id: 'drop', label: 'Dropped' },
          { id: 'stash_put', label: 'Stash deposit' }, { id: 'stash_take', label: 'Stash withdrawal' }, { id: 'trunk_put', label: 'Trunk deposit' }, { id: 'shop', label: 'Shop purchase' }, { id: 'craft', label: 'Crafting' },
          { id: 'created', label: 'Item created' }, { id: 'money', label: 'Money' }, { id: 'admin_give', label: 'Staff gave' }, { id: 'pickup', label: 'Picked up' }, { id: 'glovebox_take', label: 'Glovebox withdrawal' }],
        colors: { drop: '#e5484d', pickup: '#3dd68c', give: '#58a6ff', take: '#f0b43c', stash_put: '#f0b43c', stash_take: '#f0b43c', trunk_put: '#8e4ec6', glovebox_take: '#12a594', shop: '#f0b43c', craft: '#d6409f', created: '#08afa2', suspicious: '#e5484d', money: '#58a6ff', admin_give: '#3dd68c' },
        perPage: 50, liveSeconds: 5, imagepath: 'img', rollback: true, globalMax: 1000, remoteView: true, prefs, notifyEnabled: true });
      case 'items:list': return ok(itemList);
      case 'prefs:set': prefs = { ...prefs, ...d }; return ok(prefs);
      case 'dashboard': return ok({
        day: 3842, total: 182904, players: 64, online: 41, suspicious: 3, admin: 27,
        hourly: Array.from({ length: 24 }, (_, i) => ({ h: Math.floor(Date.now() / 3600000) - i, c: Math.round(80 + 70 * Math.sin(i / 3) + (i % 5) * 18) })),
        types: [['give', 912], ['stash_put', 640], ['shop', 588], ['money', 470], ['created', 402], ['drop', 233], ['craft', 120]].map(([type, c]) => ({ type, c })),
        items: [['water', 612, 1840], ['burger', 430, 1022], ['money', 380, 284000], ['ammo-9', 212, 4120], ['bandage', 160, 520]].map(([item_name, c, moved]) => ({ item_name, label: label(item_name), c, moved })),
        actors: PLAYERS.slice(0, 5).map((p, i) => ({ name: p.name, identifier: p.charId, c: 220 - i * 31 })),
        resources: [['my_jobs', 402], ['ox_inventory', 288], ['qb-drugs', 140], ['lb-phone', 52]].map(([resource, c]) => ({ resource, c })),
        flagged: LOGS.filter(l => l.type === 'suspicious').slice(0, 4), money: { inflow: 1284000, outflow: 961500 },
        spikes: [{ name: 'Tommy Vance', total: 310000, time: ago(1800) }], recent: LOGS.slice(0, 6) });
      case 'logs:list': {
        const f = d.filters || {}, q = (f.player || '').toLowerCase(), it = (f.item || '').toLowerCase();
        const rows = LOGS.filter(l => (f.type === 'all' || !f.type || l.type === f.type || (f.type === 'admin' && l.type.startsWith('admin'))) && (!q || (l.source_name + l.source_identifier).toLowerCase().includes(q)) && (!it || (l.item_name + l.item_label).toLowerCase().includes(it)) && (!f.from || l.time >= f.from));
        const per = 50, page = Math.max(1, d.page || 1);
        return ok({ logs: rows.slice((page - 1) * per, page * per), total: rows.length, page, pages: Math.max(1, Math.ceil(rows.length / per)) });
      }
      case 'logs:since': return ok([]);
      case 'logs:export': return ok(LOGS.slice(0, 50));
      case 'logs:wipe': return ok(0);
      case 'audit:list': return ok({ rows: Array.from({ length: 18 }, (_, i) => ({ id: 400 - i, admin_name: pick(['NayZeee', 'Onibear', 'Kai'], i), action: pick(['admin_give', 'editor_update', 'admin_remove', 'rollback_inventory', 'global_give', 'editor_import'], i), target: pick(['NZK12345', 'items.lua', 'LOX88012', 'everyone', 'weed_bag'], i), details: JSON.stringify(pick([{ item: 'water', count: 5 }, { entry: 'burger', ops: 2 }, { snapshot: 41 }], i)), time: ago(i * 2600) })), total: 18, page: 1, pages: 1 });
      case 'players:online': return ok(PLAYERS.map(p => ({ ...p, ping: 40 + p.id * 3 })));
      case 'players:search': return ok(PLAYERS.map((p, i) => ({ charId: p.charId, name: p.name, player: p.player, job: p.job, seen: ago(i * 5000), online: i < 4 ? p.id : null })).concat([{ charId: 'OLD00911', name: 'Ray Booker', player: 'rayb', job: 'Unemployed', seen: ago(86400 * 6) }]));
      case 'inventory:get': {
        const t = d.target || {}, p = PLAYERS.find(x => x.id === t.id || x.charId === t.charId) || { id: null, name: t.name || t.charId, charId: t.charId, player: null };
        const items = invOf(p.id || 3);
        return ok({ target: { online: !!p.id, id: p.id, charId: p.charId, name: p.name, player: p.player }, items, weight: 14200, maxWeight: 30000, slots: 50 });
      }
      case 'player:timeline': return ok(LOGS.filter((_, i) => i % 3 === 0).slice(0, 20));
      case 'inventory:give': case 'inventory:set': case 'inventory:remove': case 'inventory:removeFrom': case 'inventory:wipe': return ok(true);
      case 'inventory:view': return ok({ id: d.inv, label: d.inv, live: !/^trunk/.test(d.inv), items: invOf(2).slice(0, 7) });
      case 'storage:list': return ok({ rows: [['police_locker:NZK12345', 'police_locker', 'stash', 'NZK12345', 14, 212], ['gang_stash', 'gang_stash', 'stash', null, 22, 1460], ...VEHS.map((v, i) => ['trunk' + v, v, i % 2 ? 'glovebox' : 'trunk', null, 4 + i, 30 + i * 12]), ['bag_88123', 'bag_88123', 'stash', 'SHA20981', 6, 18]]
        .map(([id, l, kind, owner, stacks, count]) => ({ id, label: l, kind, owner, stacks, count })).filter(r => !d.kind || d.kind === 'all' || r.kind === d.kind), total: 7 });
      case 'global:scan': return ok({ item: d.item, total: 63, totals: { online: 21, offline: 30, stashes: 9, vehicles: 3 },
        online: PLAYERS.slice(0, 3).map((p, i) => ({ id: p.id, name: p.name, charId: p.charId, count: 9 - i * 3 })), offline: [{ charId: 'OLD00911', name: 'Ray Booker', count: 30 }],
        stashes: [{ id: 'gang_stash', name: 'gang_stash', owner: null, count: 9 }], vehicles: [{ id: 'trunk8KZR291', key: '8KZR291', where: 'trunk', count: 3 }] });
      case 'global:remove': return ok({ total: 63, inventories: 7 });
      case 'global:give': return ok({ given: 41, players: 41, full: [{ id: 9, name: 'Sofia Hale' }] });
      case 'snapshots:list': return ok(Array.from({ length: 10 }, (_, i) => ({ id: 60 - i, players: 38 - i, time: ago(i * 300 + 120) })));
      case 'snapshots:get': return ok({ id: d.id, kind: 'inventory', time: ago(420), players: PLAYERS.map((p, i) => ({ charId: p.charId, name: p.name, player: p.player, summary: 12 + i, online: i < 4 })) });
      case 'snapshots:compare': return ok({ kind: 'inventory', name: 'Marcus Reed', time: ago(420), online: true, before: invOf(1), now: invOf(1).map(i => i.name === 'money' ? { ...i, count: i.count - 800 } : i).filter(i => i.name !== 'radio') });
      case 'snapshots:take': return ok(true);
      case 'snapshots:rollback': return ok({ restored: d.charId ? 1 : 6, skipped: 0, lost: 0 });
      case 'eco:money': return ok({ bridged: true, bucket: d.range === '24h' ? 3600 : 86400,
        totals: { inflow: 4820000, outflow: 3911000, n: 2412, unattributed: 214000 },
        flow: Array.from({ length: d.range === '24h' ? 24 : 7 }, (_, i) => ({ b: (d.range === '24h' ? Math.floor(Date.now() / 3600000) : Math.floor(Date.now() / 86400000)) - (d.range === '24h' ? 23 : 6) + i, inflow: 120000 + (i * 37000) % 160000, outflow: 90000 + (i * 29000) % 140000 })),
        sources: [['my_jobs', 1820000], ['qb-drugs', 960000], ['lb-phone', 510000], ['qbx_core', 410000], ['ox_inventory', 220000]].map(([k, total]) => ({ k, total })),
        sinks: [['ox_inventory', 1440000], ['qb-vehicleshop', 1210000], ['qb-houses', 690000], ['lb-phone', 180000]].map(([k, total]) => ({ k, total })),
        accounts: [{ account: 'bank', inflow: 3100000, outflow: 2700000 }, { account: 'money', inflow: 1520000, outflow: 1100000 }, { account: 'black_money', inflow: 200000, outflow: 111000 }] });
      case 'eco:moneyDetail': return ok({ breakdown: [{ k: 'Paycheck', total: 920000 }, { k: 'Delivery payout', total: 610000 }, { k: 'Bonus', total: 290000 }], accounts: [{ account: 'bank', total: 1410000 }, { account: 'money', total: 410000 }], players: PLAYERS.slice(0, 4).map((p, i) => ({ name: p.name, identifier: p.charId, n: 40 - i * 6, total: 380000 - i * 70000 })) });
      case 'eco:items': return ok([['my_jobs', 402, 1840, 12, 51], ['qb-drugs', 140, 2210, 4, 18], ['lb-phone', 52, 52, 1, 40]].map(([k, n, total, kinds, players]) => ({ k, n, total, kinds, players })));
      case 'eco:itemsDetail': return ok({ items: [['weed_bag', 90, 1400], ['water', 40, 200]].map(([item_name, n, total]) => ({ item_name, label: label(item_name), n, total })), players: PLAYERS.slice(0, 3).map((p, i) => ({ name: p.name, identifier: p.charId, n: 30 - i * 8, total: 400 - i * 90 })) });
      case 'eco:player': return ok({ income: [{ k: 'my_jobs', total: 84000 }, { k: 'qbx_core', total: 21000 }], spending: [{ k: 'ox_inventory', total: 12400 }, { k: 'qb-vehicleshop', total: 95000 }], items: [{ k: 'my_jobs', item_name: 'water', label: 'Water', n: 12, total: 24 }] });
      case 'dupe:status': case 'dupe:scan': {
        const last = { time: ago(900), took: 2400, counts: { online: 41, offline: 812, stashes: 220, vehicles: 395 },
          dupes: [{ item: 'WEAPON_PISTOL', key: 'serial', value: 'NZ48210', where: [{ kind: 'player', id: '7', label: 'Dre Washington (7)', slot: 4 }, { kind: 'stash', id: 'gang_stash', label: 'gang_stash', slot: 12 }] }],
          movers: [{ item: 'goldbar', prev: 140, total: 260, diff: 120, pct: 86 }, { item: 'diamond', prev: 80, total: 96, diff: 16, pct: 20 }, { item: 'weed_bag', prev: 2400, total: 2210, diff: -190, pct: -8 }] };
        if (name === 'dupe:scan') return ok(last);
        return ok({ enabled: true, every: 30, keys: ['serial'], last, flags: LOGS.filter(l => l.type === 'suspicious').slice(0, 3), attempts: [{ ...LOGS[3], type: 'dupe_attempt', details: 'Tommy Vance moved Gold Bar between trunk 8KZR291 and himself 18 times in 9s' }], supply: [{ ...LOGS[5], type: 'supply_spike', item_name: 'goldbar', item_label: 'Gold Bar', details: 'Gold Bar grew 86% since the last scan (140 → 260)' }] });
      }
      case 'dupe:remove': return ok(true);
      case 'supply:item': return ok(Array.from({ length: 14 }, (_, i) => ({ time: ago((13 - i) * 43200), total: 120 + i * 9 + (i > 10 ? 60 : 0) })));
      case 'staff:board': return ok({ limits: { itemsPerDay: 500, moneyPerDay: 1000000 }, staff: [['NayZeee', 'license:1a2b', 142, 60, 22, 2, 41, 4, 3, 2140, 0], ['Onibear', 'license:9f8e', 88, 31, 10, 0, 40, 2, 0, 640, 250000], ['Kai', 'license:77aa', 31, 20, 8, 1, 0, 0, 1, 4100, 9000000]]
        .map(([n, id, total, gives, removes, wipes, edits, rollbacks, globals, items, money], i) => ({ name: n, id, total, gives, removes, wipes, edits, rollbacks, globals, items, money, last: ago(i * 3600 + 400) })) });
      case 'ed:status': return ok({ bridge: { live: true, version: 3, crafting: true }, resource: 'ox_inventory', inventory: 'ox_inventory', oxVersion: '2.47.9', restartable: ['ox_inventory'], imagepath: 'img', imageMaxKB: 256, images: true,
        files: Object.entries(ED_FILES).map(([id, f]) => ({ id, label: f.label, name: f.name, path: f.path, kind: f.kind, raw: false, size: 18200 + id.length * 900, exists: true })) });
      case 'ed:list': { const f = ED_FILES[d.file]; if (!f) return { ok: false, err: 'Unknown file.' }; return ok({ file: d.file, hash: 'mock', kind: f.kind, keyed: f.keyed, raw: false, path: f.path, name: f.name, collections: f.collections, collection: f.collections ? (d.collection || f.collections[0].id) : undefined, entries: f.entries }); }
      case 'ed:get': { const v = entryValue(d.file, d.key); return ok({ hash: 'mock', key: d.key, source: luaOf(v), value: v, fn: false, kind: ED_FILES[d.file]?.kind }); }
      case 'ed:raw:get': return ok({ source: `return {\n\t['water'] = {\n\t\tlabel = 'Water',\n\t\tweight = 500,\n\t},\n}\n`, hash: 'mock', path: ED_FILES[d.file]?.path, name: ED_FILES[d.file]?.name });
      case 'ed:backups': return ok([{ id: 12, time: ago(3600), admin: 'NayZeee', action: 'update', size: 18420 }, { id: 11, time: ago(86400), admin: 'Edited outside the game', action: 'disk', size: 18110 }]);
      case 'ed:backup:get': return ok({ source: 'return {}\n', current: 'return {}\n' });
      case 'ed:check': return ok({ ok: true });
      case 'ed:import:check': return ok({ added: ['weed_bag', 'coke_brick'], replaced: [], skipped: ['water'], invalid: [], total: 3 });
      case 'ed:preview': return ok({ source: luaOf(d.value || {}) });
      case 'ed:save': case 'ed:create': case 'ed:delete': case 'ed:raw:save': case 'ed:backup:restore': case 'ed:import':
        return ok({ hash: 'mock2', key: d.key, apply: { ok: true, live: true }, added: [], replaced: [], skipped: [], invalid: [] });
      case 'ed:apply': return ok({ ok: true, live: true });
      case 'ed:restart': case 'me:coords': return ok(name === 'me:coords' ? { x: 215.4, y: -810.1, z: 30.7, w: 90 } : true);
    }
    return { ok: false, err: `Preview has no sample data for ${name}` };
  }

  window.MOCK = async (ev, data) => {
    await new Promise(r => setTimeout(r, 120));
    if (ev === 'rpc') return request(data.name, data.data || {});
    if (ev === 'close') setTimeout(() => window.postMessage({ action: 'open', ui: { scale: 1, accent: '#08afa2', danger: '#e5484d', sounds: false } }, '*'), 600);
    if (ev === 'upload') return { ok: true, msg: 'Picture saved and shown to players now.', data: { live: true } };
    return { ok: true };
  };
  // open straight away so the preview shows the panel
  window.addEventListener('load', () => window.postMessage({ action: 'open', ui: { scale: 1, accent: '#08afa2', danger: '#e5484d', sounds: false } }, '*'));
})();
