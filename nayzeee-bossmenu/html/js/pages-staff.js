'use strict';
// Dashboard, inbox, employees, grades and payroll.

const LEDGER = {
  deposit: ['Deposit', 'arrow-down'], withdraw: ['Withdrawal', 'arrow-up'], payroll: ['Payroll', 'money-check-dollar'], bonus: ['Bonus', 'gift'],
  order: ['Store order', 'cart-shopping'], refund: ['Refund', 'rotate-left'], transfer_in: ['Transfer in', 'right-left'], transfer_out: ['Transfer out', 'right-left'], external: ['External', 'link'],
};
const ledgerRow = (row) => `<div class="item">
  <div class="grow"><div class="t clip">${esc(row.actor)}</div><div class="m clip num">${LEDGER[row.type]?.[0] || esc(row.type)} · #${row.id} · ${fmt.stamp(row.at)}</div></div>
  <b class="num ${row.amount < 0 ? 'neg' : 'pos'}">${fmt.signed(row.amount)}</b></div>`;

/* Dashboard -------------------------------------------------------------- */

Pages.dashboard = {
  title: 'Dashboard', subtitle: 'Your company at a glance', icon: 'house', group: 'Overview', topics: ['finance', 'roster', 'grades', 'company'],
  mount(root) {
    this.search = { people: '', money: '' };
    root.innerHTML = `
      <div class="tiles" id="dTiles"></div>
      <div class="split">
        <div class="stack">
          <div class="card grow"><div class="card-head"><div class="grow"><div class="head">Shift activity</div><div class="muted">Employees who worked each day</div></div><span class="chip">Last 14 days</span></div><div class="col grow" id="dChart"></div></div>
          <div class="card" id="dMoney"></div>
        </div>
        <div class="stack">
          <div class="card grow"><div class="card-head"><div class="head grow">Employees online</div><span class="count" id="dOnlineCount"></span></div>
            <div class="finder">${searchBox('Name or ID')}</div><div class="list scroll grow col" id="dOnline"></div></div>
          <div class="card grow"><div class="card-head"><div class="head grow">Recent transactions</div><span class="count" id="dRecentCount"></span></div>
            <div class="finder">${searchBox('ID, type or name')}</div><div class="list scroll grow col" id="dRecent"></div></div>
        </div>
      </div>`;
    const [people, money] = $$('[data-search]', root);
    people.oninput = () => { this.search.people = people.value; this.renderOnline(); };
    money.oninput = () => { this.search.money = money.value; this.renderRecent(); };
    this.mountMoney();
    Tip.bind($('#dChart'), '.bar', (index) => {
      const day = this.data.activity[index];
      return `<div class="h">${fmt.day(day.day)}</div><div class="r"><span>Employees</span><span>${day.count}</span></div><div class="r"><span>Hours worked</span><span>${fmt.hours(day.seconds)}</span></div>`;
    });
  },
  mountMoney() {
    const box = $('#dMoney');
    if (!can('depositFunds') && !can('withdrawFunds')) { box.hidden = true; return; }
    box.innerHTML = `
      <div class="card-head"><div class="grow"><div class="head">Society management</div><div class="muted">Move money in and out of the safe</div></div><span class="label">Available</span><b class="num" id="dBalance"></b></div>
      <div class="card-body stack"><div class="quick">${(UI.config.quickAmounts || []).map((amount) => `<button class="btn num" data-do="quick" data-amount="${amount}">${fmt.money(amount)}</button>`).join('')}</div>
        <div class="row">${input('amount', '', { pre: UI.config.currency, placeholder: 'Custom amount', max: 12 })}
          <button class="btn" data-do="withdraw" ${can('withdrawFunds') ? '' : 'disabled'}>${icon('arrow-up')}Withdraw</button>
          <button class="btn primary" data-do="deposit" ${can('depositFunds') ? '' : 'disabled'}>${icon('arrow-down')}Deposit</button></div></div>`;
    const amount = $('[data-field=amount]', box);
    amount.oninput = () => { const value = parseAmount(amount.value); amount.value = value ? fmt.number(value) : ''; };
    const move = (kind) => (button) => busy(button, async () => {
      const value = parseAmount(amount.value);
      if (!value) return Toast.show({ type: 'warning', message: 'Enter an amount first.' });
      if (await api(`finance:${kind}`, { amount: value })) { amount.value = ''; this.load(true); }
    });
    onAction(box, { quick: (button) => { amount.value = fmt.number(button.dataset.amount); }, withdraw: move('withdraw'), deposit: move('deposit') });
  },
  async load(auto) {
    const data = await api('dashboard:get', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    this.renderTiles();
    this.renderChart();
    this.renderOnline();
    this.renderRecent();
    if ($('#dBalance')) $('#dBalance').textContent = fmt.money(data.balance);
  },
  renderTiles() {
    const { stats, balance } = this.data;
    const tile = (label, value) => `<div class="tile"><span class="label">${label}</span><span class="big">${value}</span></div>`;
    $('#dTiles').innerHTML = tile('Total employees', stats ? fmt.number(stats.employees) : '–') + tile('Total ranks', stats ? stats.ranks : '–')
      + tile('Society balance', balance === undefined ? '–' : fmt.money(balance)) + tile("Today's revenue", stats ? fmt.signed(stats.revenueToday) : '–');
  },
  renderChart() {
    const days = this.data.activity;
    if (!days) { $('#dChart').innerHTML = empty('lock', 'Your rank cannot see statistics.'); return; }
    const top = Math.max(1, ...days.map((day) => day.count));
    $('#dChart').innerHTML = `<div class="bars">${days.map((day, index) => `<div class="bar" data-index="${index}"><span class="n">${day.count || '–'}</span><div class="track"><div class="fill" style="height:${(day.count / top) * 100}%"></div></div><span class="d">${fmt.day(day.day)}</span></div>`).join('')}</div>`;
  },
  renderOnline() {
    const list = this.data?.online;
    if (!list) { $('#dOnline').innerHTML = empty('lock', 'Your rank cannot see who is online.'); return; }
    const rows = list.filter((row) => matches(this.search.people, row.name, row.serverId, row.citizenid));
    $('#dOnlineCount').textContent = list.length;
    $('#dOnline').innerHTML = rows.map((row) => `<div class="item"><span class="avatar">${esc(fmt.initials(row.name))}</span>
      <div class="grow"><div class="t clip">${esc(row.name)}</div><div class="m clip num">${esc(row.gradeLabel)} · ID ${row.serverId}</div></div>${dutyChip(row)}</div>`).join('') || empty('user-slash', list.length ? 'No match.' : 'Nobody is online right now.');
  },
  renderRecent() {
    const list = this.data?.recent;
    if (!list) { $('#dRecent').innerHTML = empty('lock', 'Your rank cannot see transactions.'); return; }
    const rows = list.filter((row) => matches(this.search.money.replace('#', ''), row.id, row.type.replace('_', ' '), LEDGER[row.type]?.[0], row.actor, row.reference));
    $('#dRecentCount').textContent = list.length;
    $('#dRecent').innerHTML = rows.map(ledgerRow).join('') || empty('receipt', list.length ? 'No match.' : 'No transactions yet.');
  },
};

function dutyChip(row) {
  if (row.online === false) return '<span class="chip">Offline</span>';
  if (row.onDuty && row.idle) return '<span class="chip warn">Idle</span>';
  return row.onDuty ? '<span class="chip ok">On duty</span>' : '<span class="chip info">Off duty</span>';
}

/* Inbox ------------------------------------------------------------------ */

const INBOX_ICONS = { alert: 'triangle-exclamation', hire: 'user-plus', fire: 'user-minus', delivery: 'truck', restock: 'boxes-stacked', transfer: 'right-left', payroll: 'money-check-dollar' };

Pages.inbox = {
  title: 'Inbox', subtitle: 'What happened while you were away', icon: 'inbox', group: 'Overview', topics: ['inbox'],
  mount(root) { root.innerHTML = '<div class="card grow"><div class="list scroll grow col" id="iList"></div></div>'; },
  async load(auto) {
    const data = await api('inbox:list', { auto });
    if (!data || !App.isShowing(this)) return;
    $('#iList').innerHTML = data.rows.map((row) => `<div class="item"><span class="ic ${row.severity}">${icon(INBOX_ICONS[row.kind] || 'info')}</span>
      <div class="grow"><div class="t">${esc(row.title)}</div><div class="soft">${esc(row.message)}</div></div>${row.unread ? '<span class="chip accent">New</span>' : ''}<span class="muted num">${fmt.stamp(row.at)}</span></div>`).join('') || empty('inbox', 'Nothing here yet.');
    if (data.rows.some((row) => row.unread)) await api('inbox:read', { auto });
    App.setUnread(0);
  },
};

/* Employees -------------------------------------------------------------- */

const STATUS_RANK = (row) => (row.online ? (row.onDuty ? (row.idle ? 2 : 3) : 1) : 0);

Pages.employees = {
  title: 'Employees', subtitle: 'Hire, promote, pay and let go', icon: 'user-group', group: 'Team', topics: ['roster', 'grades'],
  allowed: () => ['viewStats', 'hireEmployees', 'fireEmployees', 'promoteEmployees', 'manageSalaries'].some(can),
  columns: [
    { label: 'Name', key: 'name' }, { label: 'Grade ID', key: 'grade' }, { label: 'Grade name', key: 'gradeLabel' }, { label: 'Hours', key: 'seconds' },
    { label: 'Salary', key: 'salary' }, { label: 'Status', key: 'status' }, { label: 'Actions', right: true },
  ],
  mount(root) {
    this.sort = { key: 'grade', dir: -1 };
    this.search = '';
    root.innerHTML = `<div class="bar-row">${searchBox('Name, citizen ID or server ID')}<div id="eStatus">${select('status', [{ value: 'all', label: 'Everyone' }, { value: 'online', label: 'Online' }, { value: 'offline', label: 'Offline' }], 'all')}</div><div id="eGrade"></div>
      <button class="btn primary" data-do="hire" ${can('hireEmployees') ? '' : 'disabled'}>${icon('user-plus')}Hire</button></div>
      <div class="table scroll col"><table><thead><tr id="eHead"></tr></thead><tbody id="eRows"></tbody></table><div id="eEmpty" class="col"></div></div>`;
    $('[data-search]', root).oninput = (event) => { this.search = event.target.value; this.render(); };
    // only the dropdowns: a search box also fires change on blur, and redrawing then would swallow the click that caused it
    root.addEventListener('change', (event) => { if (event.target.dataset.select) this.render(); });
    root.addEventListener('click', (event) => {
      const column = event.target.closest('[data-sort]')?.dataset.sort;
      if (!column) return;
      this.sort = { key: column, dir: this.sort.key === column ? -this.sort.dir : 1 };
      this.render();
    });
    onAction(root, {
      hire: () => this.openHire(),
      menu: (button) => this.openMenu(button, this.find(button)),
      detail: (button) => this.openDetail(this.find(button)),
    });
  },
  find(button) { return this.data.rows.find((row) => row.citizenid === button.dataset.id); },
  async load(auto) {
    const data = await api('employees:list', { auto });
    if (!data || !App.isShowing(this)) return;
    data.rows.forEach((row) => { row.status = STATUS_RANK(row); });
    this.data = data;
    const current = $('[data-select=grade]')?.dataset.value || 'all';
    $('#eGrade').innerHTML = select('grade', [{ value: 'all', label: 'All ranks' }, ...gradeOptions(data.grades)], current);
    this.render();
  },
  render() {
    if (!this.data) return;
    const { status, grade } = readForm($('#page'));
    const rows = sortRows(this.data.rows.filter((row) => matches(this.search, row.name, row.citizenid, row.serverId)
      && (status === 'all' || (status === 'online') === row.online) && (grade === 'all' || String(row.grade) === grade)), this.sort);
    $('#eHead').innerHTML = sortHeader(this.columns, this.sort);
    $('#eRows').innerHTML = rows.map((row) => `<tr>
      <td><div class="row"><span class="avatar">${esc(fmt.initials(row.name))}</span><div class="col"><span>${esc(row.name)}</span><span class="muted num" style="font-size: calc(11 * var(--u))">${row.serverId ? `ID ${row.serverId} · ` : ''}${esc(row.citizenid)}</span></div></div></td>
      <td class="num">${row.grade}</td><td>${esc(row.gradeLabel)}${row.overrides && Object.keys(row.overrides).length ? ` <span class="chip accent" title="Personal permissions">${icon('key')}</span>` : ''}</td>
      <td class="num">${fmt.hours(row.seconds)}</td><td class="num">${fmt.money(row.salary)}${row.customSalary ? ' <span class="chip accent">Custom</span>' : ''}</td>
      <td>${dutyChip(row)}</td>
      <td class="right"><div class="actions"><button class="btn icon sm" data-do="detail" data-id="${esc(row.citizenid)}">${icon('id-badge')}</button><button class="btn icon sm" data-menu data-do="menu" data-id="${esc(row.citizenid)}" ${row.editable ? '' : 'disabled'}>${icon('ellipsis')}</button></div></td></tr>`).join('');
    $('#eEmpty').innerHTML = rows.length ? '' : empty('user-slash', 'No employees match.');
  },
  openMenu(button, row) {
    const entries = [
      { label: 'Promote', icon: 'arrow-up', disabled: !can('promoteEmployees'), run: () => this.shift(row, 'up') },
      { label: 'Demote', icon: 'arrow-down', disabled: !can('promoteEmployees'), run: () => this.shift(row, 'down') },
      { label: 'Set rank', icon: 'layer-group', disabled: !can('promoteEmployees'), run: () => this.openRank(row) },
      { label: 'Set salary', icon: 'sack-dollar', disabled: !can('manageSalaries'), run: () => this.openSalary(row) },
      { label: 'Permissions', icon: 'key', disabled: !UI.me.isOwner, run: () => this.openPermissions(row) },
      { label: 'Fire', icon: 'user-minus', bad: true, disabled: !can('fireEmployees'), run: () => this.openFire(row) },
    ];
    Popup.open(button, entries, (entry) => entry.run());
  },
  async shift(row, direction) {
    if (await api('employees:shift', { citizenid: row.citizenid, direction })) this.load(true);
  },
  who: (row) => `<div class="row"><span class="avatar">${esc(fmt.initials(row.name))}</span><div class="grow"><div>${esc(row.name)}</div><div class="muted">${esc(row.gradeLabel)}</div></div>${dutyChip(row)}</div>`,
  openRank(row) {
    const options = gradeOptions(this.data.grades.filter((grade) => grade.grade < UI.me.grade && grade.grade !== row.grade));
    Modal.open({
      title: 'Set rank', icon: 'layer-group', size: 'slim', body: this.who(row) + field('New rank', select('grade', options, '')),
      submit: { label: 'Save', run: async (values) => {
        if (values.grade === '') { Toast.show({ type: 'warning', message: 'Pick a rank first.' }); return true; }
        const done = await api('employees:setGrade', { citizenid: row.citizenid, grade: Number(values.grade) });
        if (done) this.load(true);
        return !done;
      } },
    });
  },
  openSalary(row) {
    const save = async (payload, modal) => {
      const done = await api('employees:salary', { citizenid: row.citizenid, ...payload });
      if (done) { modal.close(); this.load(true); }
      return !done;
    };
    Modal.open({
      title: 'Set salary', icon: 'sack-dollar', size: 'slim',
      body: `${this.who(row)}<div class="sum"><span>Current pay</span><b>${fmt.money(row.salary)} ${row.customSalary ? '· custom' : '· rank default'}</b></div>
        ${field('New salary per paycheck', input('salary', '', { pre: UI.config.currency, placeholder: `Up to ${fmt.number(UI.config.salaryMax)}`, max: 10 }))}
        <div class="note">${icon('circle-info')}<span>${this.data.societyPayroll ? 'Paid from the society account every payday.' : 'Paid by the city every payday, not from the safe.'}</span></div>
        ${row.customSalary ? '<button class="btn sm" data-reset>Use rank default</button>' : ''}`,
      onOpen: (modal) => { const reset = $('[data-reset]', modal.element); if (reset) reset.onclick = () => busy(reset, () => save({ reset: true }, modal)); },
      submit: { label: 'Set salary', run: (values, modal) => save({ salary: parseAmount(values.salary) }, modal) },
    });
  },
  openPermissions(row) {
    const current = { ...(row.overrides || {}) };
    const state = (key) => (current[key] === undefined ? 'rank' : current[key] ? 'on' : 'off');
    const draw = () => UI.config.permissions.map((entry) => `<div class="toggle-row"><div class="grow"><div class="t">${esc(entry.label)}</div><div class="m">${esc(entry.hint)}</div></div>
      <div class="tri">${[['rank', 'Rank'], ['on', 'Allow'], ['off', 'Block']].map(([value, label]) => `<button type="button" data-key="${entry.key}" data-state="${value}" class="${state(entry.key) === value ? 'on' : ''}">${label}</button>`).join('')}</div></div>`).join('');
    Modal.open({
      title: 'Personal permissions', icon: 'key', size: 'wide', body: `${this.who(row)}<div data-list>${draw()}</div>`,
      onOpen: (modal) => modal.body.addEventListener('click', (event) => {
        const button = event.target.closest('[data-key]');
        if (!button) return;
        if (button.dataset.state === 'rank') delete current[button.dataset.key];
        else current[button.dataset.key] = button.dataset.state === 'on';
        $('[data-list]', modal.body).innerHTML = draw();
      }),
      submit: { label: 'Save', run: async () => {
        const done = await api('employees:permissions', { citizenid: row.citizenid, overrides: current });
        if (done) this.load(true);
        return !done;
      } },
    });
  },
  openFire(row) {
    Modal.confirm({
      title: 'Fire employee', icon: 'user-minus', label: 'Fire', text: `${row.name} loses their job, custom pay and personal permissions.${row.online ? '' : ' They are offline and find out on their next login.'}`,
      run: async () => { const done = await api('employees:fire', { citizenid: row.citizenid }); if (done) this.load(true); return done; },
    });
  },
  async openDetail(row) {
    const data = await api('employees:detail', { citizenid: row.citizenid });
    if (!data) return;
    const tile = (label, value) => `<div class="tile"><span class="label">${label}</span><span class="big" style="font-size: calc(18 * var(--u))">${value}</span></div>`;
    Modal.open({
      title: 'Employee record', icon: 'id-badge', size: 'wide',
      body: `${this.who(row)}<div class="form3">${tile('Total hours', fmt.hours(row.seconds))}${tile('Last 7 days', fmt.hours(data.weekSeconds))}${tile('Working since', data.hiredAt ? fmt.date(data.hiredAt) : '–')}</div>
        <div class="stack"><span class="label">Recent shifts</span><div class="table"><table><thead><tr><th>Clock in</th><th>Clock out</th><th class="right">Active</th><th class="right">Idle</th></tr></thead><tbody>${data.shifts.map((shift) => `<tr><td class="num">${fmt.stamp(shift.clockIn)}</td><td class="num">${shift.clockOut ? fmt.stamp(shift.clockOut) : '<span class="chip ok">Working</span>'}</td><td class="right num">${fmt.hours(shift.active)}</td><td class="right num muted">${fmt.hours(shift.idle)}</td></tr>`).join('')}</tbody></table>${data.shifts.length ? '' : empty('clock', 'No shifts recorded yet.')}</div></div>`,
    });
  },
  async openHire() {
    const found = await api('employees:nearby');
    if (!found) return;
    const ranks = gradeOptions(this.data.grades.filter((grade) => grade.grade < UI.me.grade));
    let picked = null;
    const draw = (players) => players.map((player) => `<button type="button" class="item" style="width:100%;text-align:left" data-player="${player.serverId}"><span class="avatar">${esc(fmt.initials(player.name))}</span><div class="grow"><div class="t clip">${esc(player.name)}</div><div class="m num">ID ${player.serverId} · ${esc(player.job)}</div></div><span class="chip">${player.distance.toFixed(1)} m</span><span class="chip accent" hidden>${icon('check')}</span></button>`).join('')
      || empty('person-circle-question', `Nobody within ${UI.config.hireDistance} metres.`);
    const paint = (modal) => $$('[data-player]', modal.body).forEach((item) => { $('.accent', item).hidden = Number(item.dataset.player) !== picked; });
    Modal.open({
      title: 'Hire employee', icon: 'user-plus',
      body: `<div class="stack"><div class="row"><span class="label grow">Players nearby</span><button class="btn sm" data-refresh>${icon('rotate')}Refresh</button></div><div class="table list scroll col" style="max-height: calc(260 * var(--u)); min-height: calc(150 * var(--u))" data-players>${draw(found.players)}</div></div>
        ${field('Or invite someone offline', input('citizenid', '', { icon: 'id-card', placeholder: 'Citizen ID', max: 80 }), 'They get the invite on their next login.')}
        ${field('Rank', select('grade', ranks, ranks[0]?.value))}`,
      onOpen: (modal) => {
        const list = $('[data-players]', modal.body);
        list.addEventListener('click', (event) => {
          const item = event.target.closest('[data-player]');
          if (!item) return;
          picked = Number(item.dataset.player);
          $('[data-field=citizenid]', modal.body).value = '';
          paint(modal);
        });
        const refresh = $('[data-refresh]', modal.body);
        refresh.onclick = () => busy(refresh, async () => { const next = await api('employees:nearby'); if (next) { list.innerHTML = draw(next.players); paint(modal); } });
        $('[data-field=citizenid]', modal.body).oninput = () => { picked = null; paint(modal); };
      },
      submit: { label: 'Send invite', run: async (values) => {
        const offlineId = values.citizenid.trim();
        if (!picked && !offlineId) { Toast.show({ type: 'warning', message: 'Pick a player or enter a citizen ID.' }); return true; }
        const grade = Number(values.grade);
        return !(await (offlineId ? api('employees:inviteOffline', { citizenid: offlineId, grade }) : api('employees:invite', { serverId: picked, grade })));
      } },
    });
  },
};

/* Grades ----------------------------------------------------------------- */

Pages.grades = {
  title: 'Grades & permissions', subtitle: 'Rank order, pay and what each rank may do', icon: 'layer-group', group: 'Team', topics: ['grades', 'roster', 'company'],
  allowed: () => ['viewStats', 'hireEmployees', 'promoteEmployees', 'manageSalaries'].some(can),
  mount(root) {
    this.search = '';
    root.innerHTML = `<div class="bar-row">${searchBox('Rank name or number')}<button class="btn primary" data-do="add" ${UI.me.isOwner ? '' : 'disabled'}>${icon('plus')}New rank</button></div>
      <div class="table scroll col"><table><thead><tr><th>Grade number</th><th>Grade name</th><th>Starting salary</th><th>Permissions</th><th>Employees</th><th class="right">Actions</th></tr></thead><tbody id="gRows"></tbody></table><div id="gEmpty" class="col"></div></div>`;
    $('[data-search]', root).oninput = (event) => { this.search = event.target.value; this.render(); };
    const find = (button) => this.data.rows.find((row) => row.grade === Number(button.dataset.grade));
    onAction(root, { add: () => this.openEdit(null), edit: (button) => this.openEdit(find(button)), remove: (button) => this.openDelete(find(button)) });
  },
  async load(auto) {
    const data = await api('grades:list', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    this.render();
  },
  render() {
    if (!this.data) return;
    const total = UI.config.permissions.length;
    const rows = this.data.rows.filter((row) => matches(this.search, row.label, row.grade));
    $('#gRows').innerHTML = rows.map((row) => `<tr><td class="num">${row.grade}</td><td>${esc(row.label)} ${row.isOwner ? '<span class="chip accent">Owner</span>' : row.bossAccess ? '<span class="chip">Menu access</span>' : ''}</td>
      <td class="num">${fmt.money(row.salary)}</td><td><span class="chip ${row.active ? 'ok' : ''}">${icon('key')}${row.active}/${total}</span></td><td class="num">${row.employees}</td>
      <td class="right"><div class="actions"><button class="btn icon sm" data-do="edit" data-grade="${row.grade}" ${row.editable ? '' : 'disabled'}>${icon('pen')}</button><button class="btn icon sm danger" data-do="remove" data-grade="${row.grade}" ${row.editable ? '' : 'disabled'}>${icon('trash')}</button></div></td></tr>`).join('');
    $('#gEmpty').innerHTML = rows.length ? '' : empty('layer-group', 'No ranks match.');
  },
  openEdit(row) {
    const next = this.data.rows.reduce((free, other) => (other.grade === free ? free + 1 : free), 0);
    const isNew = !row;
    Modal.open({
      title: isNew ? 'New rank' : 'Edit rank', icon: 'layer-group', size: 'wide',
      body: `<div class="form3">${field('Grade name', input('label', row?.label, { max: 50, placeholder: 'Lieutenant' }))}${field('Grade ID', input('grade', row ? row.grade : next, { type: 'number', max: 3 }))}${field('Starting salary', input('salary', row ? fmt.number(row.salary) : '', { pre: UI.config.currency, max: 10, placeholder: '0' }))}</div>
        ${isNew ? '' : `<div class="note">${icon('circle-info')}<span>Changing the grade ID moves all ${plural(row.employees, 'employee')}, outfits, store locks and menu access with it. If the number is taken, the two ranks trade places.</span></div>`}
        <div>${toggleRow('bossAccess', 'Boss menu access', 'This rank can open the company menu', row?.bossAccess, row?.isOwner)}</div>
        <div><span class="label">Permissions</span>${UI.config.permissions.map((entry) => toggleRow(`perm:${entry.key}`, entry.label, entry.hint, row?.permissions[entry.key], row?.isOwner)).join('')}</div>`,
      submit: { label: isNew ? 'Create rank' : 'Save changes', run: async (values, modal) => {
        const permissions = {};
        UI.config.permissions.forEach((entry) => { permissions[entry.key] = values[`perm:${entry.key}`]; });
        const payload = { grade: Number(values.grade), label: values.label, salary: parseAmount(values.salary || '0'), permissions, bossAccess: values.bossAccess };
        if (!isNew) payload.original = row.grade;
        const occupant = this.data.rows.find((other) => other.grade === payload.grade && other.grade !== row?.grade);
        if (occupant && !isNew) {
          Modal.open({
            title: 'Trade places', icon: 'right-left', size: 'slim', body: `<p class="soft">Number ${payload.grade} belongs to ${esc(occupant.label)}. Swap them, so ${esc(occupant.label)} becomes number ${row.grade}?</p>`,
            submit: { label: 'Swap ranks', run: async () => { const done = await api('grades:save', { ...payload, swap: true }); if (done) { modal.close(); this.load(true); } return !done; } },
          });
          return true;
        }
        const done = await api('grades:save', payload);
        if (done) this.load(true);
        return !done;
      } },
    });
  },
  openDelete(row) {
    const targets = gradeOptions(this.data.rows.filter((other) => other.grade !== row.grade && other.grade < UI.me.grade));
    Modal.confirm({
      title: 'Delete rank', label: 'Delete', text: `${row.label} is removed for good. Its store and stash locks move up to the next rank.`,
      body: row.employees ? field(`Move ${plural(row.employees, 'employee')} to`, select('moveTo', targets, '')) : '',
      run: async (values) => {
        const done = await api('grades:delete', { grade: row.grade, moveTo: values.moveTo ? Number(values.moveTo) : undefined });
        if (done) this.load(true);
        return done;
      },
    });
  },
};

/* Payroll ---------------------------------------------------------------- */

Pages.payroll = {
  title: 'Payroll', subtitle: 'The next payday and bonuses', icon: 'money-check-dollar', group: 'Team', topics: ['roster', 'finance'],
  allowed: () => can('manageSalaries'),
  mount(root) {
    root.innerHTML = `<div class="tiles" id="pTiles"></div><div id="pNote"></div>
      <div class="split"><div class="table scroll col"><table><thead><tr><th>Employee</th><th>Rank</th><th>Status</th><th class="right">Salary</th><th class="right">Earned so far</th><th class="right">At payday</th></tr></thead><tbody id="pRows"></tbody></table><div id="pEmpty" class="col"></div></div>
      <div class="card" style="align-self:start"><div class="card-head"><div class="head grow">Bonus run</div></div><div class="card-body stack" id="pBonus"></div></div></div>`;
    root.addEventListener('change', (event) => { if (event.target.dataset.select === 'target') this.renderTarget(); });
    root.addEventListener('input', () => this.renderCost());
    onAction(root, { pay: (button) => this.pay(button) });
  },
  async load(auto) {
    const data = await api('payroll:forecast', { auto });
    if (!data || !App.isShowing(this)) return;
    const isFirst = !this.data || !$('#pBonus').children.length;
    this.data = data;
    data.offset = data.now - Date.now() / 1000;
    this.render();
    if (isFirst) this.renderBonus();
  },
  render() {
    const { rows, total, balance, funded, nextAt, offset, enabled, minutes } = this.data;
    const active = rows.filter((row) => row.status === 'active').length;
    const isShort = funded && total > balance;
    const tile = (label, value, extra = '') => `<div class="tile"><span class="label">${label}</span><span class="big">${value}</span>${extra}</div>`;
    $('#pTiles').innerHTML = tile('Next payday', enabled ? `<span data-until="${nextAt - offset}">${fmt.duration(nextAt - offset - Date.now() / 1000)}</span>` : 'Off')
      + tile('Next payroll', fmt.money(total), funded && balance ? `<div class="meter ${isShort ? 'short' : ''}"><span style="width:${Math.min(100, (total / Math.max(1, balance)) * 100)}%"></span></div>` : '')
      + tile('Active staff', `${active}<span class="muted" style="font-size: calc(15 * var(--u))"> / ${rows.length} online</span>`) + tile('Paid by', funded ? 'Society' : 'City');
    const note = !enabled ? 'Company paychecks are switched off, so the framework pays salaries.' : isShort ? `The safe holds ${fmt.money(balance)}, which is ${fmt.money(total - balance)} short. Staff keep their hours if payday fails.` : '';
    $('#pNote').innerHTML = note ? `<div class="note warn">${icon('triangle-exclamation')}<span>${note}</span></div>` : '';
    const status = { active: '<span class="chip ok">Active</span>', idle: '<span class="chip warn">Idle</span>', off: '<span class="chip info">Off duty</span>' };
    $('#pRows').innerHTML = rows.map((row) => `<tr><td>${esc(row.name)}</td><td class="soft">${esc(row.gradeLabel)}</td><td>${status[row.status]}</td><td class="right num">${fmt.money(row.salary)}</td>
      <td class="right num soft">${fmt.money(row.earned)}</td><td class="right num"><b>${fmt.money(row.projected)}</b></td></tr>`).join('');
    $('#pEmpty').innerHTML = rows.length ? '' : empty('bed', `Nobody is on shift. Pay runs every ${minutes} minutes.`);
  },
  renderBonus() {
    $('#pBonus').innerHTML = `${field('Who', select('target', [{ value: 'employee', label: 'One employee' }, { value: 'grade', label: 'A whole rank' }], 'employee'))}<div id="pTarget"></div>
      ${field('Amount each', input('amount', '', { pre: UI.config.currency, max: 10, placeholder: `Up to ${fmt.number(this.data.bonusMax)}` }))}${field('Reason', input('memo', '', { max: 80, placeholder: 'Great week' }))}
      <div class="sum total"><span>From the safe</span><b id="pCost">${fmt.money(0)}</b></div><button class="btn primary block" data-do="pay">${icon('gift')}Pay bonus</button>`;
    this.renderTarget();
  },
  renderTarget() {
    const isRank = readForm($('#pBonus')).target === 'grade';
    const people = this.data.rows.filter((row) => row.editable).map((row) => ({ value: row.citizenid, label: row.name }));
    $('#pTarget').innerHTML = isRank ? field('Rank', select('grade', gradeOptions(this.data.grades.filter((grade) => grade.grade < UI.me.grade)), ''))
      : field('Employee', select('citizenid', people, '', { placeholder: people.length ? 'Choose' : 'Nobody below your rank is online' }));
    $('#pTarget').onchange = () => this.renderCost();
    this.renderCost();
  },
  recipients(values) {
    return this.data.rows.filter((row) => row.editable && (values.target === 'grade' ? String(row.grade) === values.grade : row.citizenid === values.citizenid));
  },
  renderCost() {
    const box = $('#pBonus');
    if (!$('#pCost')) return;
    const values = readForm(box);
    $('#pCost').textContent = fmt.money(this.recipients(values).length * (parseAmount(values.amount) || 0));
  },
  pay(button) {
    const values = readForm($('#pBonus'));
    const count = this.recipients(values).length;
    const amount = parseAmount(values.amount);
    if (!count || !amount) return Toast.show({ type: 'warning', message: 'Pick who gets the bonus and how much.' });
    Modal.open({
      title: 'Pay bonus', icon: 'gift', size: 'slim', body: `<p class="soft">${fmt.money(amount)} to ${plural(count, 'employee')}, ${fmt.money(amount * count)} in total from the society account.</p>`,
      submit: { label: 'Pay', run: async () => {
        const done = await api('payroll:bonus', { target: values.target, citizenid: values.citizenid, grade: values.grade === undefined ? undefined : Number(values.grade), amount, memo: values.memo });
        if (done) { this.renderBonus(); this.load(true); }
        return !done;
      } },
    });
    button.blur();
  },
};
