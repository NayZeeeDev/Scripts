/* Browser preview only — sample answers for the phone app's callbacks. Never loaded in game. */
(function () {
  'use strict';
  const now = Date.now();
  const tvs = [
    { id: 'a', label: 'Living Room TV', dist: 3.2, power: true, volume: 0.6, media: { title: 'Midnight Drive: 3 Hour Synthwave Mix', kind: 'youtube', brand: 'youtube', startedAt: now - 754000, duration: 10800 }, remoteLost: true },
    { id: 'c', label: 'Bahama Bar: Left', dist: 14.6, power: true, volume: 0.8, media: { title: 'Late Night Racing League', kind: 'twitch', brand: 'twitch', live: true, startedAt: now - 2000000 } },
    { id: 'b', label: 'Bedroom CRT', dist: 9.8, power: false, volume: 0.4, media: false },
  ];
  window.PhoneMock = (name, d) => {
    if (name === 'phone:list') return { now: Date.now(), brand: {}, tvs };
    const t = tvs.find((x) => x.id === (d && d.id));
    if (name === 'control' && t) {
      if (d.action === 'toggle' && t.media) { t.media.paused = !t.media.paused; t.media.pausedAt = (Date.now() - t.media.startedAt) / 1000; if (!t.media.paused) t.media.startedAt = Date.now() - t.media.pausedAt * 1000; }
      if (d.action === 'mute') t.muted = !t.muted;
      if (d.action === 'power') t.power = !t.power;
      if (d.action === 'volStep') t.volume = Math.max(0, Math.min(1, t.volume + (d.data > 0 ? 0.05 : -0.05)));
      if (d.action === 'tune') return { ok: d.data <= 4 };
      if ((d.action === 'play' || d.action === 'queue') && !/^https?:\/\//.test(d.data.url)) return { ok: false };
    }
    return { ok: true };
  };
})();
