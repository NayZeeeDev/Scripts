/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — TIERS · VAULT · PENDING · DASHBOARD
   Loaded after app.js and uses its helpers (S, money, esc, post…).
   ═══════════════════════════════════════════════════════════ */

const tierOn = () => !!(S.data && S.data.tier && S.data.config.features && S.data.config.features.tiers !== false);
const kitIcon = (name, fa, size) =>
  `<span class="cs-icon" style="--s:${size || 48}"><i class="fa-solid fa-${fa}"></i></span>`;
const fa = (n) => `<i class="fa-solid fa-${n}"></i>`;
const pctOf = (a, b) => b > 0 ? Math.max(0, Math.min(100, (a / b) * 100)) : 0;

const PERK = {
  taxi:     { icon: 'taxi',       text: (v) => `${Math.round(v * 100)}% off taxis and ride-share` },
  property: { icon: 'house',      text: (v) => `${Math.round(v * 100)}% off garages and property` },
  customs:  { icon: 'car',        text: (v) => `${Math.round(v * 100)}% off vehicle customs and liveries` },
  interest: { icon: 'piggy-bank', text: () => `The Vault earns ${ratePct(S.data.config.savingsRate)}% every payout` }
};
function perkList(perks) {
  const out = Object.keys(perks || {}).filter(k => PERK[k] && perks[k])
    .map(k => `<div class="perk">${fa(PERK[k].icon)}<span>${esc(PERK[k].text(perks[k]))}</span></div>`);
  return out.length ? out.join('') : `<div class="perk none">${fa('minus')}<span>No perks yet</span></div>`;
}

/* ── the capacity ring ── */
function capRing(pct, centre, label, tone) {
  const R = 58, C = 2 * Math.PI * R, on = Math.max(0, Math.min(100, pct));
  return `<div class="cap-ring ${tone || ''}">
    <svg viewBox="0 0 132 132"><circle class="trk" cx="66" cy="66" r="${R}" fill="none" stroke-width="10"/>
      <circle class="val" cx="66" cy="66" r="${R}" fill="none" stroke-width="10" stroke-linecap="round"
        stroke-dasharray="${C.toFixed(1)}" stroke-dashoffset="${S.quiet ? (C * (1 - on / 100)).toFixed(1) : C.toFixed(1)}"
        data-to="${(C * (1 - on / 100)).toFixed(1)}"/></svg>
    <div class="mid"><b>${centre}</b><span>${esc(label)}</span></div></div>`;
}
function playRings() {
  requestAnimationFrame(() => requestAnimationFrame(() => {
    document.querySelectorAll('.cap-ring .val[data-to]').forEach(c => c.setAttribute('stroke-dashoffset', c.dataset.to));
  }));
}

/* ═══════════════ OVERVIEW ═══════════════ */
/** The card on the overview: the first one, or an invitation to order. */
function overviewCard() {
  const cards = visibleCards();
  const card = cards[0];
  if (!card) {
    return `<section class="panel ov-card">
      <div class="p-head"><div><h2>My card</h2></div></div>
      <div class="p-body tight"><div class="empty">${ICON.card}<b>No card yet</b><span>A card works at ATMs and terminals around the city.</span></div>
        <button class="btn-teal wide" data-act="card-order">Order a card</button></div></section>`;
  }
  const live = card.status === 'active';
  const status = live ? 'Active' : card.status === 'stolen' ? 'Reported' : 'Frozen';
  const use = card.kind === 'debit' ? pctOf(card.spent, card.limit) : pctOf(card.balance, card.credit);
  return `<section class="panel ov-card">
    <div class="p-head"><div><h2>My card</h2></div>
      <button class="btn-ghost" data-act="goto" data-page="cards">${cards.length > 1 ? `All ${cards.length}` : 'Manage'}</button></div>
    <div class="p-body tight">
      ${cardFace(card)}
      <div class="cs-cells" style="--cols:3">
        <div><small>Status</small><span class="${live ? 'ok' : 'warn'}">${status}</span></div>
        <div><small>Type</small><span>${esc(cap(card.kind))}</span></div>
        <div><small>${card.kind === 'debit' ? 'Left to spend' : 'Credit left'}</small><span>${short(card.kind === 'debit' ? Math.max(0, card.limit - card.spent) : card.available)}</span></div>
      </div>
      <div class="cs-bar thin"><i style="width:${use.toFixed(1)}%"></i></div>
    </div></section>`;
}

/** One line of "Your account": a name, how full it is, and the page behind it. */
function ovLine(icon, label, value, note, pct, page, tone) {
  return `<button class="ov-line ${tone || ''}" ${page ? `data-act="goto" data-page="${page}"` : 'disabled'}>
    <i class="fa-solid fa-${icon}"></i>
    <span><small>${esc(label)}</small><b>${value}</b></span><em>${note}</em>
    ${pct == null ? '' : `<u><s style="width:${pct.toFixed(1)}%"></s></u>`}</button>`;
}

function pageDashboard() {
  const d = S.data;
  const acc = account(d.primary) || { label: '—', balance: 0, number: '' };
  const hour = new Date().getHours();
  const greet = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';
  const first = (d.player.name || '').split(' ')[0];
  const t = tierOn() ? d.tier : null;
  const atm = isATM();
  const pend = t ? (t.pendingTotal || 0) : 0;

  // against a week ago, from the same days the chart draws
  const days = balanceDays();
  const then = days.length > 7 ? days[days.length - 8].v : null;
  const diff = then == null ? 0 : acc.balance - then;
  const capPct = t && t.checkingCap > 0 ? pctOf(acc.balance, t.checkingCap) : null;

  const lines = [];
  if (capPct != null) lines.push(ovLine('gauge-high', 'Checking limit', money(t.checkingCap), `${Math.round(capPct)}% used`, capPct, 'tiers', capPct >= 85 ? 'amber' : ''));
  lines.push(t ? ovLine('vault', 'Vault', money(t.vault), `of ${short(t.savingsCap)}`, pctOf(t.vault, t.savingsCap), 'savings')
    : ovLine('piggy-bank', 'Savings', money(d.summary.savings), '', null, 'savings'));
  if (t) lines.push(ovLine('crown', 'Membership', esc(t.label), t.next ? `${short(Math.max(0, t.next.unlockAt - t.vault))} to ${esc(t.next.label)}` : 'Top tier',
    t.next ? pctOf(t.vault, t.next.unlockAt) : 100, atm ? null : 'tiers'));
  if (pend > 0) lines.push(ovLine('hourglass-half', 'Waiting for room', money(pend), `${(t.pending || []).length} payment${(t.pending || []).length === 1 ? '' : 's'}`, null, 'pending', 'amber'));

  return `
    <div class="head"><div><h1>Overview</h1><p>${greet}, ${esc(first)}. Here is where your money stands.</p></div></div>

    <div class="ov">
      <div class="stack">
        <section class="panel ov-main">
          <div class="ov-top">
            <div class="ov-bal">
              <span class="cs-eyebrow">Available balance</span>
              <div class="dh-num" ${S.quiet ? '' : `data-countup="${acc.balance}"`}>${money(acc.balance)}</div>
              <p>${diff ? `<b class="${diff > 0 ? 'up' : 'down'}">${fa(diff > 0 ? 'arrow-trend-up' : 'arrow-trend-down')}${diff > 0 ? '+' : ''}${money(diff)}</b> in 7 days` : 'No change in 7 days'}
                <i></i> ${money(d.player.cash)} cash on you</p>
            </div>
            <div class="ov-acts">
              <button class="primary" data-act="deposit">${fa('arrow-down')}Deposit</button>
              <button data-act="withdraw">${fa('arrow-up')}Withdraw</button>
              <button data-act="transfer">${fa('right-left')}Transfer</button>
              ${t && !atm ? `<button data-act="goto" data-page="savings">${fa('lock')}Lock away</button>` : ''}
            </div>
          </div>
          <div class="ov-flow">
            <div><h2>Money over time</h2><p id="flowSub">${FLOW[flowKey()].sub}</p></div>
            <div class="flow-tot" id="flowTot">${flowTotals()}</div>
            <div class="flow-seg">${Object.keys(FLOW).map(k => `<button class="${flowKey() === k ? 'on' : ''}" data-act="flow" data-flow="${k}">${FLOW[k].label}</button>`).join('')}</div>
          </div>
          <div class="chart ${S.quiet ? '' : 'anim'}" id="flowChart">${flowBars()}</div>
        </section>

        <section class="panel ov-recent">
          <div class="p-head"><div><h2>Recent activity</h2></div>
            <button class="btn-ghost" data-act="goto" data-page="transactions">View all</button></div>
          <div class="p-body" id="recent">${skeletonRows(3)}</div>
        </section>
      </div>

      <div class="stack">
        ${atm ? '' : overviewCard()}
        <section class="panel ov-acct">
          <div class="p-head"><div><h2>Your account</h2></div></div>
          <div class="p-body tight">
            ${lines.join('')}
            <div class="ov-mo"><div><small>In this month</small><b class="in">${money(d.summary.income)}</b></div><div><small>Out this month</small><b>${money(d.summary.spending)}</b></div></div>
            <button class="ov-num" data-act="copy" data-value="${esc(acc.number)}" title="Copy">${esc(acc.number)}${fa('copy')}</button>
          </div>
        </section>
      </div>
    </div>`;
}

/* ═══════════════ MEMBERSHIP ═══════════════ */
function pageTiers() {
  const t = S.data.tier;
  if (!t) return `<div class="head"><div><h1>Membership</h1><p>Account tiers are switched off on this server.</p></div></div>`;
  const nxt = t.next;
  const toGo = nxt ? Math.max(0, nxt.unlockAt - t.vault) : 0;

  const cards = t.levels.map((l, i) => {
    const n = i + 1;
    const state = n === t.index ? 'on' : n < t.index ? 'done' : 'locked';
    const icon = state === 'on' ? 'crown' : state === 'done' ? 'circle-check' : 'lock';
    const foot = state === 'on' ? 'Your tier' : state === 'done' ? 'Reached'
      : `Unlocks at ${money(l.unlockAt)} in the Vault`;
    return `<div class="mb-tier ${state}">
      <div class="lvl"><em>LEVEL ${String(n).padStart(2, '0')}</em>${fa(icon)}</div>
      <h3>${esc(l.label)}</h3><div class="tg">${esc(l.tag || '')}</div>
      <div class="caps"><div><small>Checking cap</small><b>${short(l.checkingCap)}</b></div>
        <div><small>Vault cap</small><b>${short(l.savingsCap)}</b></div></div>
      <div class="perks">${perkList(l.perks)}</div>
      <div class="foot">${esc(foot)}</div>
    </div>`;
  }).join('');

  return `
    <div class="head">
      <div><span class="cs-eyebrow teal">Membership</span><h1>Account tier</h1>
        <p>Lock money in the Vault to climb. Each tier raises what checking and the Vault can hold and unlocks discounts around the city.</p></div>
      <div class="head-act"><button class="btn-teal" data-act="goto" data-page="savings">${fa('vault')} Open the Vault</button></div>
    </div>

    <section class="panel mb-hero">
      <div class="mb-crown">${kitIcon('crown', 'crown', 100)}</div>
      <div class="mb-title">
        <span class="cs-eyebrow teal">Level ${String(t.index).padStart(2, '0')} of ${String(t.levels.length).padStart(2, '0')}</span>
        <h2>${esc(t.label)}</h2>
        <p>${esc(t.tag || '')} · checking up to ${money(t.checkingCap)}, Vault up to ${money(t.savingsCap)}</p>
      </div>
      <div class="mb-next">
        ${nxt ? `<div class="row-l"><span>Next · ${esc(nxt.label)}</span><b>${money(t.vault)} / ${money(nxt.unlockAt)}</b></div>
          <div class="cs-bar"><i style="width:${pctOf(t.vault, nxt.unlockAt).toFixed(1)}%"></i></div>
          <small>${toGo > 0 ? `Lock ${money(toGo)} more in the Vault to reach ${esc(nxt.label)}.` : `Ready: ${esc(nxt.label)} unlocks on your next Vault move.`}</small>`
        : `<div class="row-l"><span>Top tier</span><b>Maxed out</b></div>
          <div class="cs-bar"><i style="width:100%"></i></div><small>Every perk this bank offers is yours.</small>`}
      </div>
    </section>

    <div class="mb-ladder">${cards}</div>`;
}

/* ═══════════════ VAULT ═══════════════ */
function vaultRoom() {
  const t = S.data.tier;
  const acc = account(S.data.primary) || { balance: 0 };
  return Math.max(0, Math.min(Math.floor(acc.balance), Math.floor(t.savingsCap - t.vault)));
}

function vaultPreview(amount) {
  const t = S.data.tier;
  const acc = account(S.data.primary) || { balance: 0 };
  const after = t.vault + amount;
  let reach = t.index;
  t.levels.forEach((l, i) => { if (after >= l.unlockAt && i + 1 > reach) reach = i + 1; });
  return `<div><small>Checking after</small><span>${money(acc.balance - amount)}</span></div>
    <div><small>Vault after</small><span class="cs-money">${money(after)}</span></div>
    <div><small>Tier after</small><span>${reach > t.index ? `${fa('crown')} ` : ''}${esc(t.levels[reach - 1].label)}</span></div>`;
}

function pageSavingsOrVault() {
  return tierOn() ? pageVault() : pageSavings();
}

function pageVault() {
  const t = S.data.tier;
  const room = vaultRoom();
  if (S.vaultAmt == null || S.vaultAmt > room) S.vaultAmt = Math.min(room, Math.max(0, Math.round(room / 2)));
  const amt = S.vaultAmt;
  const full = t.vault >= t.savingsCap;
  const nxt = t.next;
  const rel = t.release;

  return `
    <div class="head">
      <div><span class="cs-eyebrow teal">Pay yourself first</span><h1>The Vault</h1>
        <p>Money locked here cannot be spent, withdrawn, fined, taken for bail or lost when you go down.</p></div>
      <div class="head-act"><button class="btn-line" data-act="goto" data-page="tiers">${fa('crown')} ${esc(t.label)} tier</button></div>
    </div>

    <div class="vt-grid">
      <div class="stack">
        <section class="panel vt-hero">
          <div class="vt-lock">${kitIcon('lock', 'lock', 96)}</div>
          <div>
            <span class="cs-eyebrow">${t.lock ? 'Locked for good' : 'Locked · release with a penalty'}</span>
            <div class="vt-num" ${S.quiet ? '' : `data-countup="${t.vault}"`}>${money(t.vault)}</div>
            <div class="vt-bar">
              <div class="cs-bar"><i style="width:${pctOf(t.vault, t.savingsCap).toFixed(1)}%"></i></div>
              <div class="lbl"><span>${full ? 'Full for this tier' : `${money(t.savingsCap - t.vault)} of room`}</span><b>${money(t.savingsCap)} cap</b></div>
            </div>
            ${nxt ? `<div class="vt-bar">
              <div class="cs-bar thin"><i style="width:${pctOf(t.vault, nxt.unlockAt).toFixed(1)}%"></i></div>
              <div class="lbl"><span>Next tier · ${esc(nxt.label)}</span><b>${money(nxt.unlockAt)}</b></div></div>` : ''}
          </div>
        </section>

        <section class="panel" style="flex:1;min-height:0">
          <div class="p-head"><div><h2>Vault activity</h2><p>Every move in and out</p></div>
            <button class="btn-ghost" data-act="goto" data-page="transactions">${fa('receipt')} Ledger</button></div>
          <div class="p-body" id="vaultTx">${skeletonRows(3)}</div>
        </section>
      </div>

      <section class="panel">
        <div class="p-head"><div><h2>Lock money away</h2><p>From checking into the Vault</p></div></div>
        <div class="p-body tight vt-move">
          <div class="vt-amt"><b id="vtAmt">${money(amt)}</b><span>of ${money(room)} you can lock</span></div>
          <div class="cs-range"><input type="range" min="0" max="${room}" step="1" value="${amt}" data-act="vault-range"
            style="--p:${room ? (amt / room * 100).toFixed(1) : 0}%" ${room ? '' : 'disabled'}></div>
          <div class="vt-presets">${[0.25, 0.5, 0.75, 1].map(f => `<button class="cs-mini" data-act="vault-preset" data-f="${f}" ${room ? '' : 'disabled'}>${f === 1 ? 'Max' : Math.round(f * 100) + '%'}</button>`).join('')}</div>
          <div class="cs-cells sm vt-preview" id="vtPrev">${vaultPreview(amt)}</div>
          <button class="cs-hold vt-go" data-hold="vault" ${room && amt > 0 ? '' : 'disabled'}>
            <span class="fill"></span><span class="txt">${full ? 'Vault is full' : 'Lock it away'}</span>
            <span class="meta">Hold <span class="pct">0%</span></span></button>
          ${t.lock ? `<p class="note" style="font-size:calc(11 * var(--u));color:var(--ink-3)">${fa('triangle-exclamation')} This cannot be undone.</p>`
            : `<button class="btn-line wide" data-act="vault-release" ${t.vault > 0 && !(rel.wait > 0) ? '' : 'disabled'}>${fa('lock-open')}
                ${rel.wait > 0 ? `Opens in ${Math.ceil(rel.wait / 3600)} h` : `Release to checking · ${ratePct(rel.penalty)}% penalty`}</button>`}
          <div class="vt-rules">
            <div class="vt-rule">${fa('shield-halved')}<div><b>Out of reach</b><span>Fines, bail and dying only ever take cash or checking.</span></div></div>
            
            <div class="vt-rule ${t.lock ? 'red' : ''}">${fa(t.lock ? 'lock' : 'lock-open')}<div><b>${t.lock ? 'No way back out' : 'Release with a penalty'}</b>
              <span>${t.lock ? 'ATMs, tellers, shops and cards cannot touch it. Only lock what you mean to keep.'
                : `Once every ${rel.cooldownHours} h, minus ${ratePct(rel.penalty)}% of what you take.`}</span></div></div>
            <div class="vt-rule">${fa('piggy-bank')}<div><b>Interest</b><span>${(t.perks || {}).interest
              ? `Your Vault earns ${ratePct(S.data.config.savingsRate)}% every payout.` : `Paid on the ${esc(t.levels[t.levels.length - 1].label)} tier.`}</span></div></div>
          </div>
        </div>
      </section>
    </div>`;
}

function setVaultAmt(v) {
  const room = vaultRoom();
  S.vaultAmt = Math.max(0, Math.min(room, Math.round(v)));
  const r = document.querySelector('[data-act="vault-range"]');
  if (r) { r.value = S.vaultAmt; r.style.setProperty('--p', `${room ? (S.vaultAmt / room * 100).toFixed(1) : 0}%`); }
  const a = document.getElementById('vtAmt'); if (a) a.textContent = money(S.vaultAmt);
  const p = document.getElementById('vtPrev'); if (p) p.innerHTML = vaultPreview(S.vaultAmt);
  const go = document.querySelector('[data-hold="vault"]'); if (go) go.disabled = !(S.vaultAmt > 0);
}

async function vaultLock() {
  const amount = S.vaultAmt || 0;
  if (amount <= 0) return;
  const res = await post('nz_bank:vaultDeposit', amount);
  if (reply(res)) { S.vaultAmt = null; await refresh(); }
}

function vaultReleaseModal() {
  const t = S.data.tier, rel = t.release;
  openModal({
    title: 'Release from the Vault',
    text: `Once every ${rel.cooldownHours} h. ${ratePct(rel.penalty)}% of what you take is kept as a penalty.`,
    confirm: 'Release', danger: true,
    body: `<div class="field"><label>Amount</label><input data-name="amount" type="number" min="${rel.min}" max="${t.vault}" placeholder="0"></div>
      <div class="quick"><button data-fill="${Math.floor(t.vault)}">All · ${money(t.vault)}</button></div>`,
    onConfirm: async (v) => {
      const amount = parseInt(v.amount, 10);
      if (!amount || amount <= 0) return toast('Not completed', 'Enter an amount above zero.', true);
      const res = await post('nz_bank:vaultRelease', amount);
      closeModal();
      if (reply(res)) refresh();
    }
  });
}

/* ═══════════════ PENDING ═══════════════ */
const PEND_ICON = { payroll: 'briefcase', transfer: 'paper-plane', deposit: 'arrow-down', loan: 'coins', pending: 'hourglass-half', bill: 'file-invoice-dollar', savings: 'vault' };

function pagePending() {
  const t = S.data.tier;
  if (!t) return `<div class="head"><div><h1>Pending</h1><p>Account tiers are switched off on this server.</p></div></div>`;
  const acc = account(S.data.primary) || { balance: 0 };
  const room = Math.max(0, t.checkingCap - acc.balance);
  const rows = t.pending || [];
  const total = t.pendingTotal || 0;
  const clear = rows.length === 0;

  const list = clear
    ? `<div class="empty">${ICON.check}<b>Nothing waiting</b><span>Money that arrives while checking is full waits here until there is room.</span></div>`
    : `<div class="pd-list">${rows.map(r => `<div class="pd-row">
        ${fa(PEND_ICON[r.category] || 'hourglass-half')}
        <div><b>${esc(r.label)}</b><small>${r.from_name ? esc(r.from_name) + ' · ' : ''}${esc(r.stamp || '')}</small></div>
        <em>${money(r.amount)}</em>
        <button class="btn-teal" data-act="claim" data-id="${r.id}" ${room > 0 ? '' : 'disabled'}>Claim</button>
      </div>`).join('')}</div>`;

  return `
    <div class="head">
      <div><span class="cs-eyebrow ${clear ? 'teal' : ''}" ${clear ? '' : 'style="color:var(--amber)"'}>${clear ? 'All clear' : 'Checking is full'}</span>
        <h1>Pending money</h1>
        <p>Your ${esc(t.label)} tier holds up to ${money(t.checkingCap)} in checking. Anything past that waits here, safe, until you make room.</p></div>
    </div>

    <section class="panel pd-hero">
      <div class="pd-glass ${clear ? 'clear' : ''}">${kitIcon('hourglass', 'hourglass-half', 90)}</div>
      <div>
        <span class="cs-eyebrow">Waiting for room</span>
        <div class="pd-num ${clear ? 'clear' : ''}">${money(total)}</div>
        <div class="dh-sub"><span class="cs-chip">${fa('layer-group')}${rows.length} payment${rows.length === 1 ? '' : 's'}</span>
          <span class="cs-chip">${fa('gauge-high')}${money(room)} of room in checking</span></div>
      </div>
      <div class="pd-room">
        <button class="btn-teal" data-act="claim-all" ${!clear && room > 0 ? '' : 'disabled'}>${fa('check')} Claim all</button>
        <button class="btn-line" data-act="goto" data-page="savings">${fa('vault')} Make room · Vault</button>
      </div>
    </section>

    <div class="cols">
      <section class="panel">
        <div class="p-head"><div><h2>Held payments</h2><p>Oldest first. Claim moves as much as fits.</p></div></div>
        <div class="p-body tight scroll" style="overflow-y:auto">${list}</div>
      </section>
      <section class="panel">
        <div class="p-head"><div><h2>Making room</h2><p>Three ways to free up checking</p></div></div>
        <div class="p-body tight vt-rules">
          <div class="vt-rule">${fa('vault')}<div><b>Lock it in the Vault</b><span>Frees checking and moves you toward the next tier.</span></div></div>
          <div class="vt-rule">${fa('crown')}<div><b>Climb a tier</b><span>${t.next ? `${esc(t.next.label)} raises the cap to ${money(t.levels[t.index].checkingCap)}.` : 'You are on the top tier.'}</span></div></div>
          <div class="vt-rule">${fa('cart-shopping')}<div><b>Spend or send</b><span>Pay bills, buy something, or transfer to someone.</span></div></div>
        </div>
      </section>
    </div>`;
}

/* ═══════════════ ATM FINDER ═══════════════ */
async function findAtm() {
  let res;
  try {
    const r = await fetch(`https://${RES}/findAtm`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' });
    res = await r.json();
  } catch (e) { res = { ok: false, msg: 'Could not reach the map.' }; }
  if (res && res.ok) {
    notify('Waypoint set', `Nearest ATM${res.street ? ' on ' + res.street : ''} · ${res.distance >= 1000 ? (res.distance / 1000).toFixed(1) + ' km' : res.distance + ' m'} away.`, 'success');
  } else {
    notify('ATM finder', (res && res.msg) || 'No ATM found.', 'error');
  }
}

/* ═══════════════ TIER UP ═══════════════ */
function tierUp(data) {
  const shell = document.querySelector('.frame:not(.mgr-frame) .shell');
  if (!shell || !data) return;
  const el = document.createElement('div');
  el.className = 'tierup';
  el.innerHTML = `<div class="box">${kitIcon('crown', 'crown', 150)}<span class="cs-eyebrow teal">Tier unlocked</span>
    <h2>${esc(data.label || '')}</h2><p class="cs-lead">${esc(data.tag || '')}</p></div>`;
  shell.appendChild(el);
  setTimeout(() => el.classList.add('out'), 2400);
  setTimeout(() => el.remove(), 2900);
}

/* ═══════════════ HOLD TO CONFIRM ═══════════════ */
const HOLD_MS = 900;
const HOLD = { vault: vaultLock };
(function holdButtons() {
  let timer = null, start = 0, btn = null;
  const stop = () => {
    if (!btn) return;
    cancelAnimationFrame(timer);
    btn.classList.remove('holding');
    const f = btn.querySelector('.fill'); if (f) f.style.width = '0';
    const p = btn.querySelector('.pct'); if (p) p.textContent = '0%';
    btn = null;
  };
  const tick = (now) => {
    if (!btn) return;
    const k = Math.min(1, (now - start) / HOLD_MS);
    btn.querySelector('.fill').style.width = `${(k * 100).toFixed(1)}%`;
    btn.querySelector('.pct').textContent = `${Math.round(k * 100)}%`;
    if (k >= 1) {
      const run = HOLD[btn.dataset.hold];
      const b = btn; stop();
      b.disabled = true;
      Promise.resolve(run && run(b)).finally(() => { b.disabled = false; });
      return;
    }
    timer = requestAnimationFrame(tick);
  };
  document.addEventListener('mousedown', (e) => {
    const b = e.target.closest('.cs-hold[data-hold]');
    if (!b || b.disabled || e.button !== 0) return;
    btn = b; start = performance.now(); b.classList.add('holding');
    timer = requestAnimationFrame(tick);
  });
  document.addEventListener('mouseup', stop);
  document.addEventListener('mouseleave', stop);
  document.addEventListener('mouseout', (e) => { if (btn && !btn.contains(e.relatedTarget)) stop(); });
})();

/* the Vault slider moves the figure live, without redrawing the page */
document.getElementById('view').addEventListener('input', (e) => {
  if (e.target.dataset.act === 'vault-range') setVaultAmt(parseInt(e.target.value, 10) || 0);
});
