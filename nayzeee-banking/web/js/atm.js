/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — in-world ATM screen (DUI)

   This file is a pure renderer. It has no cursor, no click handler
   and no way to reach Lua — the client decides which of the
   machine's own buttons is being looked at and sends it here to
   light up. Every press, PIN digit and confirmation is handled in
   Lua, which also means none of it is reachable from the player's
   console, and the PIN itself never exists in the browser.
   ═══════════════════════════════════════════════════════════ */

const A = {
  view: 'boot',
  currency: '$',
  currencyRight: false,
  sides: {},
  hover: null
};

/* ═══════════════════════════════════════════════════════════
   WHERE THE PAGE LANDS ON THE TEXTURE

   These prop textures are atlases — the screen face is only a patch
   of the sheet. Drawing the page across the whole sheet is what makes
   it come out squashed and off to one side. Lua sends the patch and
   the page scales itself into it, so no layout has to know.
   ═══════════════════════════════════════════════════════════ */
function applyIsland(island, outside) {
  const box = el('island');
  if (!box) return;

  if (outside) document.body.style.background = outside;

  const i = island || { x: 0, y: 0, w: 1, h: 1 };
  const full = !i || (i.x === 0 && i.y === 0 && i.w === 1 && i.h === 1);

  if (full) {
    box.style.transform = '';
    box.style.width = '';
    box.style.height = '';
    return;
  }

  // The page keeps its own pixel size and is scaled down into the
  // patch, so type stays crisp rather than being laid out tiny.
  box.style.width = '100vw';
  box.style.height = '100vh';
  box.style.transformOrigin = 'top left';
  box.style.transform =
    `translate(${(i.x * 100).toFixed(3)}vw, ${(i.y * 100).toFixed(3)}vh) ` +
    `scale(${i.w.toFixed(4)}, ${i.h.toFixed(4)})`;
}

/* ── helpers ──────────────────────────────────────────────── */
const money = (n) => {
  const num = Math.round(Number(n) || 0);
  const v = Math.abs(num).toLocaleString('en-US').replace(/,/g, ' ');
  const sign = num < 0 ? '−' : '';
  return A.currencyRight ? `${sign}${v}${A.currency}` : `${sign}${A.currency}${v}`;
};

const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) =>
  ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const el = (id) => document.getElementById(id);

/** Kit title: uppercase, the last word outlined. */
function setTitle(node, text) {
  if (!node) return;
  const words = String(text == null ? '' : text).trim().toUpperCase().split(/\s+/);
  if (words.length < 2) { node.textContent = words[0] || ''; return; }
  const last = words.pop();
  node.innerHTML = `${esc(words.join(' '))} <span class="o">${esc(last)}</span>`;
}

/* the step shown on the status strip */
const STEPS = {
  boot: 'Welcome', insert: 'Insert card', pin: 'Enter PIN', home: 'Main menu',
  statement: 'Statement', amount: 'Amount', transfer: 'Transfer', busy: 'Working', done: 'Complete'
};
function setStep(text) {
  const s = el('stripStep');
  if (s) s.textContent = text;
}

function hexToRgb(hex) {
  const h = String(hex || '').replace('#', '');
  const full = h.length === 3 ? h.split('').map(c => c + c).join('') : h;
  const n = parseInt(full, 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

let SITE_NAME = '';   // the machine's bank, once it has told us

/** Same accent contract as the main UI, so one config repaints both. */
function applyTheme(ui) {
  if (!ui) return;
  const root = document.documentElement.style;
  const [r, g, b] = hexToRgb(ui.accent);

  root.setProperty('--teal', ui.accent);
  root.setProperty('--teal-hi', ui.accentLight || ui.accent);
  root.setProperty('--teal-lo', ui.accentDark || ui.accent);
  root.setProperty('--teal-rgb', `${r},${g},${b}`);
  root.setProperty('--teal-wash', `rgba(${r},${g},${b},.14)`);
  root.setProperty('--teal-edge', `rgba(${r},${g},${b},.45)`);
  root.setProperty('--glow', `rgba(${r},${g},${b},.32)`);

  if (ui.danger) {
    // on a red bank's machine a red Exit key would look like every other key: it goes grey
    const near = Math.hypot(...hexToRgb(ui.danger).map((v, i) => v - [r, g, b][i])) < 60;
    if (near) ui = Object.assign({}, ui, { danger: '#c3c9d2' });
    const [dr, dg, db] = hexToRgb(ui.danger);
    // red is only the Exit / Cancel key; warnings stay amber
    root.setProperty('--danger', ui.danger);
    root.setProperty('--danger-rgb', `${dr},${dg},${db}`);
  }

  // Every place the logo can appear. A file that will not load takes
  // the wordmark back, so a missing or broken logo costs nothing.
  const swap = (imgId, markId) => {
    const img = el(imgId), mark = el(markId);
    if (!img) return;

    if (!ui.logo || String(ui.logo).trim() === '') {
      img.classList.add('hidden');
      if (mark) mark.classList.remove('hidden');
      return;
    }

    img.onload = () => { img.classList.remove('hidden'); if (mark) mark.classList.add('hidden'); };
    img.onerror = () => { img.classList.add('hidden'); if (mark) mark.classList.remove('hidden'); };
    img.src = ui.logo;
  };

  swap('homeLogo', 'homeBrand');
  swap('stLogo', 'stBrand');

  // the boot screen shows the badge over the bank's name
  if (ui.name) { setTitle(el('bootName'), ui.name); el('stripName').textContent = String(ui.name).toUpperCase(); }
  const logo = el('bootLogo');
  const mark = el('bootMark');
  // the bank that runs this machine (Config.ATMSites): its own mark and name
  SITE_NAME = ui.badge ? ui.name : '';
  if (ui.badge && typeof bankMark === 'function') mark.innerHTML = bankMark(ui.badge);
  const badge = ui.mark || ui.logo;
  if (badge && String(badge).trim() !== '') {
    logo.src = badge;
    logo.onload = () => { logo.classList.remove('hidden'); mark.classList.add('hidden'); };
    logo.onerror = () => { logo.classList.add('hidden'); mark.classList.remove('hidden'); };
  } else {
    logo.classList.add('hidden');
    mark.classList.remove('hidden');
  }
}

/* ── view switching ───────────────────────────────────────── */
/* Views cross-fade, which means each change leaves timers running. A
   second change arriving mid-fade used to leave the first one's timer
   to fire afterwards and re-show a view that had already been replaced
   — a "Processing" overlay stranded on top of the finished screen,
   with nothing left to clear it.

   Two rules keep that from happening: a new transition cancels any
   still pending, and the step that actually reveals a view takes every
   other one down first. Whatever the timing, exactly one view is up. */
let pending = [];

function show(name) {
  if (A.view === name) return;

  const next = document.querySelector(`.view[data-view="${name}"]`);
  if (!next) return;

  pending.forEach(clearTimeout);
  pending = [];

  const current = document.querySelector('.view.up');
  const changing = current && current !== next;

  if (changing) {
    current.classList.add('out');
    pending.push(setTimeout(() => current.classList.remove('up', 'out'), 180));
  }

  pending.push(setTimeout(() => {
    document.querySelectorAll('.view').forEach(v => {
      if (v !== next) v.classList.remove('up', 'out');
    });

    next.classList.remove('out');
    next.classList.add('up');

  }, changing ? 140 : 0));

  A.view = name;
  if (STEPS[name] && name !== 'amount' && name !== 'done') setStep(STEPS[name]);
}

/* ═══════════════════════════════════════════════════════════
   THE MACHINE'S SIDE BUTTONS

   Four down each edge of the glass, matching the four moulded into
   the prop. Lua says which of them mean something on this screen and
   what to call them; the page just prints the labels beside the real
   buttons and lights one up when Lua says it is being looked at.

   The page has no idea a camera or a crosshair exists.
   ═══════════════════════════════════════════════════════════ */
const SLOTS = ['1', '2', '3', '4'];

function renderSides(sides) {
  A.sides = sides || {};

  ['l', 'r'].forEach(side => {
    const rail = el(side === 'l' ? 'railL' : 'railR');
    if (!rail) return;

    rail.innerHTML = SLOTS.map(n => {
      const id = `side_${side}${n}`;
      const entry = A.sides[id];
      if (!entry) return `<i class="slot" data-id="${id}"></i>`;

      const exit = entry.act === 'exit' || entry.act === 'cancel';
      return `<i class="slot live ${exit ? 'exit' : ''} ${A.hover === id ? 'hot' : ''}" data-id="${id}">
        <b>${esc(entry.label)}</b></i>`;
    }).join('');
  });
}

/** Lua tells us which physical button is under the crosshair. */
function highlight(id) {
  A.hover = id || null;
  document.querySelectorAll('.rail .slot').forEach(n =>
    n.classList.toggle('hot', n.dataset.id === A.hover));

  const pad = el('padHint');
  if (pad) pad.classList.toggle('hot', !!(A.hover && A.hover.startsWith('pin_')));
}

/* ── the card in the machine ─────────────────────────────── */
/* The same rendered card the bank and the inventory show. Without one
   (no card needed, or art missing) the shield and plain text stay. */
function showCardArt(src) {
  [['pinArt', 'pinShield'], ['homeCardArt', null]].forEach(([id, alt]) => {
    const img = el(id);
    if (!img) return;
    const fallback = () => {
      img.classList.add('hidden');
      if (alt) el(alt).classList.remove('hidden');
    };
    if (!src) return fallback();
    img.onerror = fallback;
    img.src = src;
    img.classList.remove('hidden');
    if (alt) el(alt).classList.add('hidden');
  });
}

/* ── renderers ────────────────────────────────────────────── */
function renderPin(length, error) {
  const dots = el('pinDots');
  [...dots.children].forEach((d, i) => d.classList.toggle('on', i < (length || 0)));

  el('pinErr').textContent = error || '';
  if (error) {
    dots.classList.remove('shake');
    void dots.offsetWidth;
    dots.classList.add('shake');
  }
}

function renderHome(d) {
  setTitle(el('homeBrand'), SITE_NAME || d.serverName || 'Banking');
  el('homeBalance').textContent = money(d.balance);
  el('homeCash').textContent = money(d.cash);

  // membership tier and money waiting in Pending, when tiers are on
  const t = d.tier;
  el('homeTierCell').classList.toggle('hidden', !t);
  el('homePendCell').classList.toggle('hidden', !t || !(t.pending > 0));
  if (t) {
    el('homeTier').textContent = t.label || '—';
    el('homePending').textContent = money(t.pending);
  }
  el('homeCardType').textContent = (d.cardType || 'Debit Card').toUpperCase();

  const last = String(d.cardNumber || '').slice(-4) || '••••';
  el('homeCardNo').textContent = `•••• •••• •••• ${last}`;

  // an overdrawn balance says so, rather than just showing a minus
  const bal = el('homeBalance');
  bal.classList.toggle('negative', (d.balance || 0) < 0);

  const od = el('homeOverdraft');
  if (d.overdraft && d.overdraft.on && (d.balance || 0) < 0) {
    od.textContent = `${money(d.overdraft.available)} of your overdraft left`;
    od.classList.remove('hidden');
  } else if (d.overdraft && d.overdraft.on) {
    od.textContent = `${money(d.overdraft.available)} overdraft available`;
    od.classList.remove('hidden');
  } else {
    od.classList.add('hidden');
  }
}

/* ── statement ──────────────────────────────────────────────
   The screen shows the summary and the most recent lines. The
   paper coming out of the slot is the full thing.
   ────────────────────────────────────────────────────────── */
function renderStatement(st) {
  if (!st) return;

  el('stPeriod').textContent = st.period ? st.period.label : '';
  el('stAccount').textContent = '•••• ' + String(st.account.number || '').slice(-4);
  el('stOpen').textContent = money(st.opening);
  el('stClose').textContent = money(st.closing);
  el('stIn').textContent = money(st.income);
  el('stOut').textContent = money(st.spending);

  const recent = (st.rows || []).slice(-6).reverse();
  el('stRows').innerHTML = recent.length
    ? recent.map(r => `
        <div class="st-row ${r.direction === 'in' ? 'in' : ''}">
          <div class="txt"><b>${esc(r.label)}</b><span>${esc(r.stamp)}</span></div>
          <div class="amt ${r.direction === 'in' ? 'in' : ''}">
            ${r.direction === 'in' ? '+' : '−'}${money(r.amount)}</div>
        </div>`).join('')
    : '<div class="st-empty">No movement in this period</div>';
}

function renderAmount(d) {
  el('amountLabel').textContent = d.mode === 'deposit' ? 'Cash on hand' : 'Current Balance';
  setStep(d.mode === 'deposit' ? 'Deposit' : 'Withdraw');
  el('amountBalance').textContent = money(d.mode === 'deposit' ? d.cash : d.balance);

  const input = el('amountInput');
  const raw = d.amount || '';
  input.textContent = raw === '' ? '0' : money(parseInt(raw, 10) || 0);
  input.classList.toggle('empty', raw === '');

  el('amountQuick').innerHTML = (d.quick || [])
    .map(v => `<b>${money(v)}</b>`).join('');
}

function renderTransfer(d) {
  const picking = d.stage === 'payee';
  el('payeePick').classList.toggle('hidden', !picking);
  el('transferToField').classList.toggle('hidden', picking);
  el('transferAmountField').classList.toggle('hidden', picking);
  el('transferHint').classList.toggle('hidden', picking);
  if (picking) {
    el('payeeHint').textContent = d.pages > 1
      ? `Page ${d.page} of ${d.pages} · press the button beside a name, or its number`
      : 'Press the button beside a name, or its number';
    return;
  }

  const to = el('transferTo');
  to.textContent = d.toName || d.to || '—';
  to.classList.toggle('empty', !d.to || d.to === '');
  el('transferNumber').textContent = d.toName && d.to ? d.to : '';

  const amt = el('transferAmount');
  const raw = d.amount || '';
  amt.textContent = raw === '' ? '0' : money(parseInt(raw, 10) || 0);
  amt.classList.toggle('empty', raw === '');

  el('transferHint').textContent = 'Type the amount, then press ENTER';
}

function renderDone(d) {
  const badge = el('doneBadge');
  badge.classList.toggle('bad', !d.ok);
  badge.innerHTML = d.ok
    ? '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round"><path d="M4 12.5 9 17.5 20 6.5"/></svg>'
    : '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-linecap="round"><path d="M12 8v6M12 17.4v.01"/><circle cx="12" cy="12" r="9"/></svg>';

  setTitle(el('doneTitle'), d.title || (d.ok ? 'Done' : 'Declined'));
  setStep(d.ok ? 'Complete' : 'Declined');
  el('doneText').textContent = d.text || '';
  el('doneBalance').textContent = money(d.balance);
}

/* There is no cursor on this screen and no way back to Lua from it.
   The machine's own buttons are the interface: Lua works out which
   one is under the crosshair and tells this page which to light. */

/* ── message bridge ───────────────────────────────────────── */
window.addEventListener('message', (e) => {
  const m = e.data || {};

  switch (m.action) {
    case 'init':
      A.currency = m.currency || '$';
      A.currencyRight = !!m.currencyRight;
      applyTheme(m.ui);
      setTitle(el('bootName'), (m.ui && m.ui.name) || m.serverName || 'Banking');
      el('stripName').textContent = String((m.ui && m.ui.name) || m.serverName || 'Banking').toUpperCase();
      applyIsland(m.island, m.outside);
      show('boot');
      break;

    case 'card':
      showCardArt(m.art);
      break;

    case 'view':
      show(m.view);
      break;

    case 'pin':
      renderPin(m.length, m.error);
      break;

    case 'home':
      renderHome(m);
      show('home');
      break;

    case 'statement':
      renderStatement(m.statement);
      show('statement');
      break;

    case 'amount':
      renderAmount(m);
      show('amount');
      break;

    case 'transfer':
      renderTransfer(m);
      show('transfer');
      break;

    case 'busy':
      setTitle(el('busyText'), m.text || 'Processing');
      show('busy');
      break;

    case 'done':
      renderDone(m);
      show('done');
      break;

    case 'hover':
      highlight(m.button);
      break;

    case 'sides':
      renderSides(m.sides);
      break;

    case 'island':
      applyIsland(m.island);
      break;
  }
});
