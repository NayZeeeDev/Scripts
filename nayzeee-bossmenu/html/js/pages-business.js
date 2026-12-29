'use strict';
// Store with deliveries and restock templates, and the business safe.

const ORDER_STATUS = {
  pending: ['On the way', 'info'], delivering: ['Unloading', 'info'], delivered: ['Delivered', 'ok'], cancelled: ['Cancelled', ''],
};
const ORDER_SOURCE = { manual: 'Cart', template: 'Template', schedule: 'Schedule', lowstock: 'Low stock' };

/** The cart survives closing the menu. It only remembers ids and amounts; prices always come from the server. */
const Cart = {
  get key() { return `cart:${UI.job.name}`; },
  read() {
    try { return JSON.parse(localStorage.getItem(Cart.key)) || {}; } catch { return {}; }
  },
  write(lines) { localStorage.setItem(Cart.key, JSON.stringify(lines)); },
  set(id, quantity) {
    const lines = Cart.read();
    if (quantity > 0) lines[id] = quantity; else delete lines[id];
    Cart.write(lines);
  },
};

Pages.store = {
  title: 'Store', subtitle: 'Supplies, deliveries and restocking', icon: 'cart-shopping', group: 'Operations', topics: ['orders', 'finance', 'company'],
  allowed: () => can('orderSupplies'),
  mount(root) {
    this.tab = 'catalog';
    this.search = '';
    this.category = 'all';
    root.innerHTML = `<div class="tabs" id="sTabs"></div><div class="split"><div class="stack" id="sMain"></div><div class="card" id="sCart"></div></div>`;
    onAction(root, {
      tab: (button) => { this.tab = button.dataset.tab; this.renderMain(); this.renderTabs(); },
      category: (button) => { this.category = button.dataset.category; this.renderProducts(); },
      add: (button) => this.change(Number(button.dataset.id), 1),
      less: (button) => this.change(Number(button.dataset.id), -1),
      remove: (button) => { Cart.set(button.dataset.id, 0); this.renderProducts(); this.renderCart(); },
      clear: () => { Cart.write({}); this.renderProducts(); this.renderCart(); },
      pay: (button) => this.pay(button),
      cancel: (button) => this.cancel(this.data.orders.find((order) => order.id === button.dataset.id)),
      newTemplate: () => this.openTemplate(null),
      editTemplate: (button) => this.openTemplate(this.template(button)),
      runTemplate: (button) => this.runTemplate(this.template(button)),
      deleteTemplate: (button) => this.deleteTemplate(this.template(button)),
    });
    // redraws while typing and puts the cursor back, so leaving the box never redraws under a click
    root.addEventListener('input', (event) => {
      const { quantity } = event.target.dataset;
      const value = Math.min(this.data?.maxQuantity, parseAmount(event.target.value));
      if (!quantity || !value) return;
      Cart.set(quantity, value);
      this.renderProducts();
      this.renderCart();
      const box = $(`[data-quantity="${quantity}"]`);
      box.focus();
      box.setSelectionRange(box.value.length, box.value.length);
    });
    root.addEventListener('focusout', (event) => {
      const { quantity } = event.target.dataset;
      if (quantity) event.target.value = Cart.read()[quantity] || 1;
    });
  },
  template(button) { return this.data.templates.find((entry) => entry.id === Number(button.dataset.id)); },
  async load(auto) {
    const data = await api('store:get', { auto });
    if (!data || !App.isShowing(this)) return;
    data.offset = data.now - Date.now() / 1000;
    const isFirst = !this.data;
    this.data = data;
    this.renderTabs();
    this.renderCart();
    if (isFirst || this.tab !== 'catalog') this.renderMain(); else this.renderProducts();
  },
  isLocked(item) { return !UI.me.asAdmin && UI.me.grade < item.minGrade; },
  gradeName(number) { return this.data.grades.find((grade) => grade.grade === number)?.label || `Grade ${number}`; },
  minutes(item) { return item.deliveryMinutes >= 0 ? item.deliveryMinutes : this.data.deliveryMinutes; },
  change(id, step) {
    const next = (Cart.read()[id] || 0) + step;
    if (next > this.data.maxQuantity) return;
    Cart.set(id, next);
    this.renderCart();
    this.renderProducts();
  },
  lines() {
    const cart = Cart.read();
    return this.data.items.filter((item) => cart[item.id] && !this.isLocked(item)).map((item) => ({ ...item, qty: cart[item.id] }));
  },
  renderTabs() {
    const open = this.data.orders.filter((order) => order.status === 'pending' || order.status === 'delivering').length;
    const tab = (key, label, count) => `<button data-do="tab" data-tab="${key}" class="${this.tab === key ? 'on' : ''}">${label}<span class="count">${count}</span></button>`;
    $('#sTabs').innerHTML = tab('catalog', 'Catalog', this.data.items.length) + tab('deliveries', 'Deliveries', open) + tab('restock', 'Restock templates', this.data.templates.length);
  },
  renderMain() {
    const main = $('#sMain');
    if (this.tab === 'deliveries') { main.innerHTML = `<div class="card grow"><div class="list scroll grow col">${this.data.orders.map((order) => this.orderRow(order)).join('') || empty('truck', 'No deliveries yet.')}</div></div>`; return; }
    if (this.tab === 'restock') { this.renderTemplates(); return; }
    main.innerHTML = `<div class="bar-row">${searchBox('Search items')}</div><div class="row wrap" id="sCategories"></div><div class="grid scroll grow" id="sProducts"></div>`;
    const search = $('[data-search]', main);
    search.value = this.search;
    search.oninput = () => { this.search = search.value; this.renderProducts(); };
    this.renderProducts();
    App.updateHints();
  },
  renderProducts() {
    if (this.tab !== 'catalog') return;
    const counts = {};
    this.data.items.forEach((item) => { counts[item.category] = (counts[item.category] || 0) + 1; });
    const pill = (key, label, count) => `<button class="pill ${this.category === key ? 'on' : ''}" data-do="category" data-category="${esc(key)}">${esc(label)}<span class="n">${count}</span></button>`;
    $('#sCategories').innerHTML = pill('all', 'All', this.data.items.length) + Object.keys(counts).sort().map((key) => pill(key, key[0].toUpperCase() + key.slice(1), counts[key])).join('');
    const cart = Cart.read();
    const items = this.data.items.filter((item) => (this.category === 'all' || item.category === this.category) && matches(this.search, item.label, item.item));
    $('#sProducts').innerHTML = items.map((item) => {
      const locked = this.isLocked(item);
      return `<div class="product ${locked ? 'locked' : ''}"><div class="pic">${itemPicture(item.item)}${item.minGrade > 0 ? `<span class="chip ${locked ? 'warn' : ''}">${icon(locked ? 'lock' : 'lock-open')}${esc(this.gradeName(item.minGrade))}+</span>` : ''}</div>
        <div class="row"><span class="grow clip">${esc(item.label)}</span><b class="num">${fmt.money(item.price)}</b></div>
        <div class="row"><span class="muted grow">${icon('truck')} ${fmt.eta(this.minutes(item))}</span>${cart[item.id] && !locked ? `<span class="chip accent">${cart[item.id]} in cart</span>` : ''}</div>
        <button class="btn sm block" data-do="add" data-id="${item.id}" ${locked ? 'disabled' : ''}>${icon('plus')}Add</button></div>`;
    }).join('') || empty('box-open', this.data.items.length ? 'No items match.' : 'The catalog is empty. An administrator can add items.');
  },
  renderCart() {
    const lines = this.lines();
    const total = lines.reduce((sum, line) => sum + line.price * line.qty, 0);
    const eta = Math.max(0, ...lines.map((line) => this.minutes(line)));
    const chosen = $('[data-select=stash]')?.dataset.value || this.data.defaultStash || this.data.stashes[0]?.id;
    const isShort = total > this.data.balance;
    $('#sCart').innerHTML = `<div class="card-head"><div class="head">Your cart</div><span class="count">${lines.length}</span><span class="grow"></span><button class="btn sm" data-do="clear" ${lines.length ? '' : 'disabled'}>Clear</button></div>
      <div class="list scroll grow col">${lines.map((line) => `<div class="item"><span class="ic sm plain">${itemPicture(line.item)}</span><div class="grow"><div class="t clip">${esc(line.label)}</div><div class="m num">${fmt.money(line.price * line.qty)}</div></div>
        <div class="stepper"><button data-do="less" data-id="${line.id}">${icon('minus')}</button><input data-quantity="${line.id}" value="${line.qty}" maxlength="4"><button data-do="add" data-id="${line.id}" ${line.qty >= this.data.maxQuantity ? 'disabled' : ''}>${icon('plus')}</button></div>
        <button class="btn icon sm danger" data-do="remove" data-id="${line.id}">${icon('trash')}</button></div>`).join('') || empty('cart-shopping', 'Add items from the catalog.')}</div>
      <div class="card-body stack" style="border-top: 1px solid var(--line-soft)">
        <div class="sum total"><span>Total price</span><b>${fmt.money(total)}</b></div><div class="sum"><span>Estimated delivery</span><b>${lines.length ? fmt.eta(eta) : '–'}</b></div>
        <div class="sum"><span>Society balance</span><b class="${isShort ? 'neg' : ''}">${fmt.money(this.data.balance)}</b></div>
        ${field('Delivery stash', select('stash', this.data.stashes.map((stash) => ({ value: stash.id, label: stash.label })), chosen, { placeholder: 'No stash placed yet' }))}
        <button class="btn primary block" data-do="pay" ${lines.length && !isShort && this.data.stashes.length ? '' : 'disabled'}>${isShort ? 'Not enough in the safe' : 'Pay from society'}</button></div>`;
    $$('#sCart .ic img').forEach((image) => { image.style.cssText = 'max-width:80%;max-height:80%'; });
  },
  pay(button) {
    return busy(button, async () => {
      const lines = this.lines().map((line) => ({ id: line.id, qty: line.qty }));
      const done = await api('store:pay', { stash: Number($('[data-select=stash]').dataset.value), lines });
      if (!done) return;
      Cart.write({});
      this.load(true);
    });
  },
  orderRow(order) {
    const isOpen = order.status === 'pending' || order.status === 'delivering';
    const untouched = order.items.length === order.pending.length;
    const [label, tone] = ORDER_STATUS[order.status];
    const stash = this.data.stashes.find((entry) => entry.id === order.stash)?.label || 'Company stash';
    const span = Math.max(1, order.deliverAt - order.createdAt);
    const done = Math.min(100, Math.max(0, ((Date.now() / 1000 + this.data.offset - order.createdAt) / span) * 100));
    return `<div class="item" style="padding-block: calc(14 * var(--u))"><span class="ic ${order.status === 'delivered' ? 'success' : isOpen ? 'info' : 'plain'}">${icon(order.status === 'cancelled' ? 'ban' : 'truck')}</span>
      <div class="grow"><div class="row"><span class="t num">${esc(order.id)}</span><span class="chip ${tone}">${label}</span><span class="chip">${ORDER_SOURCE[order.source] || 'Order'}</span></div>
        <div class="soft clip">${order.items.map((line) => `${line.qty}x ${esc(line.label)}`).join(', ')}</div><div class="m">${esc(order.orderedBy)} · ${fmt.stamp(order.createdAt)} · ${esc(stash)}</div>
        ${isOpen ? `<div class="meter" style="max-width: calc(420 * var(--u))"><span style="width:${done}%"></span></div>` : ''}</div>
      <div class="col" style="text-align:right"><b class="num">${fmt.money(order.total)}</b>${isOpen ? `<span class="num soft" data-until="${order.deliverAt - this.data.offset}">${fmt.duration(order.deliverAt - this.data.offset - Date.now() / 1000)}</span>` : `<span class="muted num">${order.deliveredAt ? fmt.stamp(order.deliveredAt) : ''}</span>`}</div>
      ${isOpen && untouched ? `<button class="btn sm danger" data-do="cancel" data-id="${esc(order.id)}">Cancel</button>` : ''}</div>`;
  },
  cancel(order) {
    Modal.confirm({
      title: 'Cancel order', icon: 'ban', label: 'Cancel order', text: `${order.id} is stopped and ${fmt.money(order.total)} goes back into the safe.`,
      run: async () => { const done = await api('store:cancel', { id: order.id }); this.load(true); return done; },
    });
  },
  renderTemplates() {
    const about = (entry) => (entry.mode === 'schedule' ? `Every ${plural(entry.everyHours, 'hour')}, next ${fmt.stamp(entry.nextRun)}` : entry.mode === 'lowstock' ? 'Orders when stock drops below the minimum' : 'Runs when you press order');
    const cost = (entry) => entry.items.reduce((sum, line) => sum + (this.data.items.find((item) => item.id === line.id)?.price || 0) * line.qty, 0);
    const names = (entry) => entry.items.map((line) => `${line.qty}x ${this.data.items.find((item) => item.id === line.id)?.label || 'removed item'}`).join(', ');
    $('#sMain').innerHTML = `<div class="bar-row"><span class="soft grow">Save standard supplies once, then reorder them by hand, on a schedule or when a stash runs low.</span><button class="btn primary" data-do="newTemplate" ${this.data.items.length && this.data.stashes.length ? '' : 'disabled'}>${icon('plus')}New template</button></div>
      <div class="card grow"><div class="list scroll grow col">${this.data.templates.map((entry) => `<div class="item" style="padding-block: calc(14 * var(--u))"><span class="ic info">${icon(entry.mode === 'schedule' ? 'clock-rotate-left' : entry.mode === 'lowstock' ? 'arrow-trend-down' : 'boxes-stacked')}</span>
        <div class="grow"><div class="t">${esc(entry.name)}</div><div class="soft clip">${esc(names(entry))}</div><div class="m num">${about(entry)}</div></div><b class="num">${fmt.money(cost(entry))}</b>
        <button class="btn sm primary" data-do="runTemplate" data-id="${entry.id}">Order now</button><button class="btn icon sm" data-do="editTemplate" data-id="${entry.id}">${icon('pen')}</button><button class="btn icon sm danger" data-do="deleteTemplate" data-id="${entry.id}">${icon('trash')}</button></div>`).join('') || empty('boxes-stacked', 'No templates yet.')}</div></div>`;
  },
  runTemplate(entry) {
    Modal.open({
      title: 'Order template', icon: 'boxes-stacked', size: 'slim', body: `<p class="soft">Order everything in ${esc(entry.name)} now and pay from the society account?</p>`,
      submit: { label: 'Order', run: async () => { const done = await api('store:runTemplate', { id: entry.id }); if (done) this.load(true); return !done; } },
    });
  },
  deleteTemplate(entry) {
    Modal.confirm({
      title: 'Delete template', label: 'Delete', text: `${entry.name} stops ordering and is removed.`,
      run: async () => { const done = await api('store:deleteTemplate', { id: entry.id }); if (done) this.load(true); return done; },
    });
  },
  openTemplate(entry) {
    const known = Object.fromEntries((entry?.items || []).map((line) => [line.id, line]));
    const usable = this.data.items.filter((item) => !this.isLocked(item));
    // a new template starts from whatever is in the cart
    const start = entry ? known : Object.fromEntries(this.lines().map((line) => [line.id, { qty: line.qty, min: 0 }]));
    const sync = (modal) => {
      const { mode } = readForm(modal.body);
      $('[data-hours]', modal.body).hidden = mode !== 'schedule';
      $$('[data-min]', modal.body).forEach((cell) => { cell.hidden = mode !== 'lowstock'; });
    };
    Modal.open({
      title: entry ? 'Edit template' : 'New template', icon: 'boxes-stacked', size: 'wide',
      body: `<div class="form2">${field('Name', input('name', entry?.name, { max: 50, placeholder: 'Weekly medical supplies' }))}${field('Delivery stash', select('stash', this.data.stashes.map((stash) => ({ value: stash.id, label: stash.label })), entry?.stash || this.data.defaultStash || this.data.stashes[0]?.id))}
        ${field('Runs', select('mode', [{ value: 'manual', label: 'By hand' }, { value: 'schedule', label: 'On a schedule' }, { value: 'lowstock', label: 'When stock is low' }], entry?.mode || 'manual'))}<div data-hours>${field('Every (hours)', input('everyHours', entry?.everyHours || 24, { type: 'number', max: 3 }))}</div></div>
        <div class="table scroll" style="max-height: calc(320 * var(--u))"><table><thead><tr><th>Item</th><th class="right">Order amount</th><th class="right" data-min>Reorder below</th></tr></thead><tbody>${usable.map((item) => `<tr data-line="${item.id}"><td>${esc(item.label)} <span class="muted num">${fmt.money(item.price)}</span></td>
          <td class="right"><label class="input" style="width: calc(90 * var(--u)); height: calc(30 * var(--u)); margin-left:auto"><input data-qty value="${start[item.id]?.qty || ''}" placeholder="0" maxlength="4"></label></td><td class="right" data-min><label class="input" style="width: calc(90 * var(--u)); height: calc(30 * var(--u)); margin-left:auto"><input data-minimum value="${start[item.id]?.min || ''}" placeholder="0" maxlength="5"></label></td></tr>`).join('')}</tbody></table></div>`,
      onOpen: (modal) => { sync(modal); modal.body.addEventListener('change', () => sync(modal)); },
      submit: { label: 'Save template', run: async (values, modal) => {
        const items = $$('[data-line]', modal.body).map((line) => ({ id: Number(line.dataset.line), qty: parseAmount($('[data-qty]', line).value) || 0, min: parseAmount($('[data-minimum]', line).value) || 0 })).filter((line) => line.qty > 0);
        if (!items.length) { Toast.show({ type: 'warning', message: 'Set an amount for at least one item.' }); return true; }
        const done = await api('store:saveTemplate', { id: entry?.id, name: values.name, stash: Number(values.stash), mode: values.mode, everyHours: Number(values.everyHours), items });
        if (done) this.load(true);
        return !done;
      } },
    });
  },
};

/* Business safe ---------------------------------------------------------- */

const FLOW = [
  ['deposits', 'Deposits'], ['payroll', 'Payroll'], ['orders', 'Store orders'], ['transfers', 'Transfers'], ['withdrawals', 'Withdrawals'],
];

Pages.finance = {
  title: 'Safe & finances', subtitle: 'Balance, spending and every transaction', icon: 'vault', group: 'Finance', topics: ['finance', 'company'],
  allowed: () => can('viewTransactions') || can('withdrawFunds') || can('depositFunds'),
  mount(root) {
    this.filter = { search: '', type: '', from: '', to: '', page: 1 };
    const types = [{ value: '', label: 'Every type' }, ...Object.entries(LEDGER).map(([value, [label]]) => ({ value, label }))];
    root.innerHTML = `
      <div class="finance-top">
        <div class="card"><div class="card-body stack grow"><div class="stack" style="gap: calc(4 * var(--u))"><span class="label">Safe balance</span><span class="num" id="fBalance" style="font-size: calc(32 * var(--u));font-weight:700">–</span></div>
          <div class="stack grow" style="gap: calc(8 * var(--u))" id="fWeek"></div>
          ${input('amount', '', { pre: UI.config.currency, placeholder: 'Amount', max: 12 })}<div class="row"><button class="btn grow" data-do="withdraw" ${can('withdrawFunds') ? '' : 'disabled'}>Withdraw</button><button class="btn primary grow" data-do="deposit" ${can('depositFunds') ? '' : 'disabled'}>Deposit</button></div></div></div>
        <div class="card"><div class="card-head"><div class="head grow">Last 7 days</div><div class="legend">${FLOW.map(([key, label]) => `<span><b style="background:var(--c-${key})"></b>${label}</span>`).join('')}</div></div><div class="grow col" id="fChart"></div></div>
        <div class="card"><div class="card-head"><div class="head">Pay a business</div></div><div class="card-body stack" id="fTransfer" style="gap: calc(11 * var(--u))"></div></div>
      </div>
      <div class="card grow"><div class="card-head"><div class="bar-row grow">${searchBox('Name, memo, reference or ID')}${select('type', types, '')}
        <label class="input" style="flex:none;width: calc(158 * var(--u))"><input type="date" data-date="from"></label><label class="input" style="flex:none;width: calc(158 * var(--u))"><input type="date" data-date="to"></label>
        <button class="btn" data-do="csv" ${can('viewTransactions') ? '' : 'disabled'}>${icon('copy')}Copy CSV</button></div></div>
        <div class="scroll grow col"><table><thead><tr><th>ID</th><th>Date</th><th>Type</th><th>Name</th><th>Memo</th><th>Reference</th><th class="right">Amount</th></tr></thead><tbody id="fRows"></tbody></table><div id="fEmpty" class="col grow"></div></div>
        <div class="pager" style="padding: calc(8 * var(--u)) calc(18 * var(--u));border-top:1px solid var(--line-soft)"><span id="fCount" class="num"></span><div class="row"><button class="btn icon sm" data-do="prev">${icon('chevron-left')}</button><span id="fPage" class="num"></span><button class="btn icon sm" data-do="next">${icon('chevron-right')}</button></div></div></div>`;
    const search = $('[data-search]', root);
    let timer;
    const refilter = () => { this.filter.page = 1; this.loadHistory(); };
    search.oninput = () => { clearTimeout(timer); timer = setTimeout(() => { this.filter.search = search.value; refilter(); }, 300); };
    $$('[data-date]', root).forEach((element) => { element.onchange = () => { this.filter[element.dataset.date] = element.value; refilter(); }; });
    $('[data-select=type]', root).addEventListener('change', (event) => { this.filter.type = event.currentTarget.dataset.value; refilter(); });
    const amount = $('[data-field=amount]', root);
    amount.oninput = () => { const value = parseAmount(amount.value); amount.value = value ? fmt.number(value) : ''; };
    const move = (kind) => (button) => busy(button, async () => {
      const value = parseAmount(amount.value);
      if (!value) return Toast.show({ type: 'warning', message: 'Enter an amount first.' });
      if (await api(`finance:${kind}`, { amount: value })) { amount.value = ''; this.load(true); }
    });
    onAction(root, {
      withdraw: move('withdraw'), deposit: move('deposit'), send: () => this.openTransfer(),
      prev: () => { this.filter.page -= 1; this.loadHistory(); }, next: () => { this.filter.page += 1; this.loadHistory(); },
      csv: (button) => busy(button, async () => {
        const data = await api('finance:export', this.filter);
        if (!data) return;
        const done = copyText(data.csv);
        Toast.show(done ? { type: 'success', title: 'Ledger copied', message: `${plural(data.count, 'row')} on your clipboard${data.limited ? ', the newest ones only' : ''}.` } : { type: 'error', message: 'The clipboard is not available.' });
      }),
    });
    Tip.bind($('#fChart'), '.day', (index) => this.tooltip(this.data.days[index]));
  },
  async load(auto) {
    const data = await api('finance:overview', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    $('#fBalance').textContent = fmt.money(data.balance);
    this.renderChart();
    if (!$('#fTransfer').contains(document.activeElement)) this.renderTransfer();
    this.loadHistory(auto);
  },
  sum: (side) => FLOW.reduce((total, [key]) => total + (side[key] || 0), 0),
  tooltip(day) {
    const line = (side, sign) => FLOW.filter(([key]) => side[key]).map(([key, label]) => `<div class="r"><span><b style="background:var(--c-${key})"></b>${label}</span><span>${sign}${fmt.money(side[key])}</span></div>`).join('');
    return `<div class="h">${fmt.day(day.day)}</div>${line(day.inflow, '+')}${line(day.outflow, '-') || (this.sum(day.inflow) ? '' : 'No movement')}`;
  },
  renderChart() {
    const { days } = this.data;
    if (!can('viewTransactions')) { $('#fChart').innerHTML = empty('lock', 'Your rank cannot see transactions.'); return; }
    const inflow = days.reduce((total, day) => total + this.sum(day.inflow), 0);
    const outflow = days.reduce((total, day) => total + this.sum(day.outflow), 0);
    $('#fWeek').innerHTML = `<div class="sum"><span>In, 7 days</span><b class="pos">${fmt.signed(inflow)}</b></div><div class="sum"><span>Out, 7 days</span><b class="neg">${fmt.signed(-outflow)}</b></div>`;
    const top = Math.max(1, ...days.flatMap((day) => [this.sum(day.inflow), this.sum(day.outflow)]));
    const stack = (side) => FLOW.filter(([key]) => side[key]).map(([key]) => `<div class="seg" style="height:${(side[key] / top) * 94}%;background:var(--c-${key})"></div>`).join('');
    $('#fChart').innerHTML = `<div class="flow"><div class="axis"><span>+${fmt.short(top)}</span><span>0</span><span>-${fmt.short(top)}</span></div>${days.map((day, index) => `<div class="day" data-index="${index}"><div class="half up">${stack(day.inflow)}</div><div class="half down">${stack(day.outflow)}</div><div class="d">${fmt.day(day.day)}</div></div>`).join('')}</div>`;
  },
  renderTransfer() {
    const targets = this.data.businesses.map((business) => ({ value: business.name, label: business.label }));
    $('#fTransfer').innerHTML = `${field('Business', select('target', targets, '', { placeholder: targets.length ? 'Choose' : 'No other business exists' }))}${field('Amount', input('transfer', '', { pre: UI.config.currency, max: 12, placeholder: '0' }))}
      ${field('Invoice memo', input('memo', '', { max: 120, placeholder: 'Invoice 114, vehicle repairs' }))}<button class="btn primary block" data-do="send" ${can('withdrawFunds') && targets.length ? '' : 'disabled'}>${icon('paper-plane')}Send</button>`;
  },
  openTransfer() {
    const values = readForm($('#fTransfer'));
    const amount = parseAmount(values.transfer);
    const target = this.data.businesses.find((business) => business.name === values.target);
    if (!target || !amount) return Toast.show({ type: 'warning', message: 'Pick a business and an amount.' });
    Modal.open({
      title: 'Send payment', icon: 'paper-plane', size: 'slim', body: `<p class="soft">Send ${fmt.money(amount)} to ${esc(target.label)}? Both companies get a matching ledger entry.</p>`,
      submit: { label: 'Send', run: async () => {
        const done = await api('finance:transfer', { target: target.name, amount, memo: values.memo });
        if (done) { this.renderTransfer(); this.load(true); }
        return !done;
      } },
    });
  },
  async loadHistory(auto) {
    if (!can('viewTransactions')) { $('#fEmpty').innerHTML = empty('lock', 'Your rank cannot see transactions.'); return; }
    const data = await api('finance:history', { ...this.filter, auto });
    if (!data || !App.isShowing(this)) return;
    $('#fRows').innerHTML = data.rows.map((row) => `<tr><td class="num muted">#${row.id}</td><td class="num soft">${fmt.stamp(row.at)}</td><td><span class="chip">${icon(LEDGER[row.type]?.[1] || 'circle')}${LEDGER[row.type]?.[0] || esc(row.type)}</span></td>
      <td>${esc(row.actor)}</td><td class="soft" style="max-width: calc(330 * var(--u))"><div class="clip" title="${esc(row.memo)}">${esc(row.memo) || '–'}</div></td><td class="num muted">${esc(row.reference) || '–'}</td><td class="right num"><b class="${row.amount < 0 ? 'neg' : 'pos'}">${fmt.signed(row.amount)}</b></td></tr>`).join('');
    $('#fEmpty').innerHTML = data.rows.length ? '' : empty('receipt', 'No transactions match.');
    $('#fCount').innerHTML = `${plural(data.total, 'entry', 'entries')} · <span class="pos">${fmt.signed(data.incoming)}</span> · <span class="neg">${fmt.signed(-data.outgoing)}</span>`;
    $('#fPage').textContent = `${data.page} / ${data.pages}`;
    $('[data-do=prev]').disabled = data.page <= 1;
    $('[data-do=next]').disabled = data.page >= data.pages;
  },
};
