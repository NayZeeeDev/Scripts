'use strict';
// Company profile and the audit log. The settings form is shared with the job creator.

const Settings = {
  /** isAdmin adds the fields only administrators may change. */
  html(data, isAdmin) {
    const stashes = [{ value: 0, label: 'First available' }, ...data.stashes.map((stash) => ({ value: stash.id, label: stash.label }))];
    const canChangeLogo = !data.logoLocked || UI.me.isAdmin;
    return `
      <div class="card" style="flex:none"><div class="card-head"><div class="head grow">Branding</div></div><div class="card-body stack">
        <div class="row" style="gap: calc(18 * var(--u));align-items:flex-start"><span class="logo big" id="cLogo">${picture(data.logo, 'building')}</span><div class="stack grow">
          <div class="form2">${field('Company name', input('label', data.label, { max: 60 }))}${field('Logo image link', input('logo', data.logo, { icon: 'image', max: 300, placeholder: 'https://', disabled: !canChangeLogo }), canChangeLogo ? '' : 'Locked by an administrator')}</div>
          ${UI.me.isAdmin ? toggleRow('logoLocked', 'Lock logo', 'Only administrators can change it while this is on', data.logoLocked) : ''}</div></div>
        <div class="field"><span class="label">Theme colour</span><div class="swatches">${UI.config.accentPresets.map((hex) => `<button type="button" class="swatch" style="background:${hex}" data-swatch="${hex}"></button>`).join('')}<div style="width: calc(130 * var(--u))">${input('accent', data.accent, { max: 7 })}</div></div></div></div></div>
      <div class="card" style="flex:none"><div class="card-head"><div class="head grow">Access</div></div><div class="card-body stack">
        <div class="field"><span class="label">Ranks that can open the boss menu</span><div class="row wrap" style="gap: calc(8 * var(--u))">${data.grades.map((grade) => `<button type="button" class="pill ${data.bossGrades.includes(grade.grade) ? 'on' : ''}" data-boss="${grade.grade}" ${grade.editable ? '' : 'disabled style="opacity:.6;pointer-events:none"'}>${esc(grade.label)}</button>`).join('')}</div></div>
        ${isAdmin ? `<div class="form2">${field('Society account', input('society', data.society, { icon: 'building-columns', max: 60 }), 'Changing this switches to another balance')}${field('Job type', input('type', data.type, { icon: 'tag', max: 30, placeholder: 'leo, ems, mechanic' }), 'Used by other scripts, optional')}</div>` : ''}</div></div>
      <div class="card" style="flex:none"><div class="card-head"><div class="head grow">Operations</div></div><div class="card-body stack">
        <div class="form2">${field('Default delivery stash', select('defaultStash', stashes, data.defaultStash))}${field('Delivery time (minutes)', input('deliveryMinutes', data.deliveryMinutes, { type: 'number', max: 5 }))}</div>
        ${toggleRow('societyPayroll', 'Pay staff from the society account', 'When off, the city covers paychecks', data.societyPayroll)}</div></div>`;
  },
  bind(root) {
    const accent = $('[data-field=accent]', root);
    const paint = () => $$('[data-swatch]', root).forEach((swatch) => {
      const isOn = swatch.dataset.swatch.toLowerCase() === accent.value.toLowerCase();
      swatch.classList.toggle('on', isOn);
      swatch.innerHTML = isOn ? icon('check') : '';
    });
    const preview = () => { const triplet = Theme.fromHex(accent.value); if (triplet) Theme.apply(triplet); paint(); };
    accent.oninput = preview;
    paint();
    const logo = $('[data-field=logo]', root);
    logo.onchange = () => { $('#cLogo').innerHTML = picture(/^https:\/\//.test(logo.value) ? logo.value : '', 'building'); };
    root.addEventListener('click', (event) => {
      const swatch = event.target.closest('[data-swatch]');
      if (swatch) { accent.value = swatch.dataset.swatch; preview(); }
      event.target.closest('[data-boss]')?.classList.toggle('on');
    });
  },
  read(root) {
    const values = readForm(root);
    values.bossGrades = $$('[data-boss].on', root).map((button) => Number(button.dataset.boss));
    values.defaultStash = Number(values.defaultStash);
    values.deliveryMinutes = Number(values.deliveryMinutes);
    return values;
  },
  async save(root, button) {
    return busy(button, async () => {
      const done = await api('profile:save', Settings.read(root));
      if (done?.job) App.setJob(done.job);
      return done;
    });
  },
  deleteJob(data, onDone) {
    Modal.confirm({
      title: 'Delete company', label: 'Delete company', text: `Everyone at ${data.label} becomes unemployed. Ranks, points, outfits, orders and the safe (${fmt.money(data.balance)}) are removed. The ledger and audit log stay in the database.`,
      body: field(`Type ${esc(data.name)} to confirm`, input('confirm', '', { max: 40 })),
      run: async (values) => {
        const selected = await api('creator:select', { name: data.name });
        const done = selected && await api('creator:delete', { confirm: values.confirm });
        if (done) onDone();
        return done;
      },
    });
  },
};

Pages.profile = {
  title: 'Company profile', subtitle: 'Branding, access and defaults', icon: 'building', group: 'Company', topics: [], saves: true,
  allowed: () => UI.me.isOwner,
  mount(root) {
    root.innerHTML = `<div class="tiles" id="cTiles"></div><div class="stack scroll grow" id="cForm" style="padding-right: calc(6 * var(--u))"></div>
      <div class="row" style="flex:none"><span class="grow">${UI.me.asAdmin ? `<button class="btn danger" data-do="remove">${icon('trash')}Delete company</button>` : ''}</span><button class="btn primary" data-do="save">Save changes</button></div>`;
    onAction(root, { save: () => this.save(), remove: () => Settings.deleteJob(this.data, () => App.openCreator()) });
  },
  async load() {
    const data = await api('profile:get');
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    const tile = (label, value) => `<div class="tile"><span class="label">${label}</span><span class="big">${value}</span></div>`;
    $('#cTiles').innerHTML = tile('Total orders', fmt.number(data.summary.orders)) + tile('Total employees', fmt.number(data.summary.employees)) + tile('Total payroll cost', fmt.money(data.summary.payroll)) + tile('Lifetime revenue', fmt.money(data.summary.revenue));
    $('#cForm').innerHTML = Settings.html(data, false);
    Settings.bind($('#cForm'));
  },
  async save() { if (await Settings.save($('#cForm'), $('[data-do=save]'))) this.load(); },
  leave() { Theme.apply(UI.job.accent); },
};

/* Audit log -------------------------------------------------------------- */

const AUDIT = {
  hire: ['Hired', 'user-plus'], invite: ['Offline invite', 'envelope'], fire: ['Fired', 'user-minus'], promote: ['Promoted', 'arrow-up'], demote: ['Demoted', 'arrow-down'],
  salary: ['Salary', 'sack-dollar'], permissions: ['Permissions', 'key'], deposit: ['Deposit', 'arrow-down'], withdraw: ['Withdrawal', 'arrow-up'], transfer: ['Transfer', 'right-left'],
  bonus: ['Bonus', 'gift'], order: ['Order', 'cart-shopping'], order_cancel: ['Order cancelled', 'ban'], delivery: ['Delivery', 'truck'], restock_save: ['Template saved', 'boxes-stacked'],
  restock_delete: ['Template removed', 'boxes-stacked'], outfit_add: ['Outfit added', 'shirt'], outfit_edit: ['Outfit edited', 'shirt'], outfit_delete: ['Outfit removed', 'shirt'],
  grade_add: ['Rank added', 'layer-group'], grade_edit: ['Rank edited', 'layer-group'], grade_delete: ['Rank removed', 'layer-group'], settings: ['Settings', 'sliders'],
  job_create: ['Company created', 'building'], item_save: ['Catalog item', 'box'], item_delete: ['Catalog item removed', 'box'], point_save: ['Point placed', 'location-dot'],
  point_delete: ['Point removed', 'location-dot'], alert: ['Alert', 'triangle-exclamation'],
};

Pages.audit = {
  title: 'Audit log', subtitle: 'A permanent record nobody can edit', icon: 'clipboard-list', group: 'Company', topics: ['audit'],
  allowed: () => UI.me.isOwner,
  mount(root) {
    this.filter = { search: '', alertsOnly: false, page: 1 };
    root.innerHTML = `<div class="bar-row">${searchBox('Name, action or detail')}<button class="pill" data-do="alerts">${icon('triangle-exclamation')}Alerts only</button></div>
      <div class="table scroll col"><table><thead><tr><th>When</th><th>Action</th><th>By</th><th>Affected</th><th>Details</th></tr></thead><tbody id="aRows"></tbody></table><div id="aEmpty" class="col"></div></div>
      <div class="pager"><span id="aCount" class="num"></span><div class="row"><button class="btn icon sm" data-do="prev">${icon('chevron-left')}</button><span id="aPage" class="num"></span><button class="btn icon sm" data-do="next">${icon('chevron-right')}</button></div></div>`;
    const search = $('[data-search]', root);
    let timer;
    search.oninput = () => { clearTimeout(timer); timer = setTimeout(() => { this.filter.search = search.value; this.filter.page = 1; this.load(); }, 300); };
    onAction(root, {
      alerts: (button) => { this.filter.alertsOnly = button.classList.toggle('on'); this.filter.page = 1; this.load(); },
      prev: () => { this.filter.page -= 1; this.load(); }, next: () => { this.filter.page += 1; this.load(); },
    });
  },
  async load(auto) {
    const data = await api('audit:list', { ...this.filter, auto });
    if (!data || !App.isShowing(this)) return;
    $('#aRows').innerHTML = data.rows.map((row) => {
      const [label, name] = AUDIT[row.action] || [row.action, 'circle'];
      return `<tr><td class="num soft" style="white-space:nowrap">${fmt.stamp(row.at)}</td><td><span class="chip ${row.severity === 'alert' ? 'warn' : ''}">${icon(name)}${esc(label)}</span></td><td>${esc(row.actor)}</td><td>${esc(row.target) || '<span class="muted">–</span>'}</td><td class="soft" style="overflow-wrap:anywhere">${esc(row.details)}</td></tr>`;
    }).join('');
    $('#aEmpty').innerHTML = data.rows.length ? '' : empty('clipboard-list', 'Nothing recorded for this search.');
    $('#aCount').textContent = plural(data.total, 'entry', 'entries');
    $('#aPage').textContent = `${data.page} / ${data.pages}`;
    $('[data-do=prev]').disabled = data.page <= 1;
    $('[data-do=next]').disabled = data.page >= data.pages;
  },
};
