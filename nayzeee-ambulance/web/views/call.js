/* The newest emergency call for medics on duty. */
UI.view('call', {
  through: true,
  open(_, r) { this.root = r; },
  msg: {
    show(c) {
      const t = UI.t;
      UI.sound.beep(880, 130, .06); setTimeout(() => UI.sound.beep(1170, 190, .06), 160);
      document.querySelector('.v-call').innerHTML = `<div class="cl s${c.severity}"><header>${UI.icon('phone')}<b>${UI.esc(t(c.state === 'arrest' ? 'call.arrest' : 'call.title'))}</b><span class="num">${c.distance >= 1000 ? (c.distance / 1000).toFixed(1) + ' km' : c.distance + ' m'}</span></header>
        <p>${UI.esc(c.injury ? `${t('injury.' + c.injury)} · ${t('region.' + c.region)}` : t('call.unknown'))}</p><small>${UI.esc(c.street || '')}</small><footer><kbd>${UI.esc(c.key)}</kbd>${UI.esc(t('call.respond'))}</footer></div>`;
    },
  },
  async preview() { await UI.open('call'); this.msg.show({ severity: 3, distance: 1240, injury: 'gunshot', region: 'chest', street: 'Strawberry Ave', key: 'J' }); },
});
