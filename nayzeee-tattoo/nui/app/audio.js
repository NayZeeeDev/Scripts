/* NAYZEEE TATTOO · audio
   Lightweight WebAudio player for the 3D sounds client/audio.lua positions.

   Every sound is one or more LAYERS that run in sync (sample-accurate,
   gapless loops via AudioBufferSourceNode.loop) through a per-sound gain and
   stereo panner:
       layer gains ─┐
                    ├─> master gain (distance) ─> stereo pan ─> out
       layer gains ─┘
   The tattoo machine has two layers, 'idle' and 'skin'; switching crossfades
   them in ~70 ms so the pitch change when the needle touches skin never clicks.

   Messages
     audio:play  { id, layers: { name: { file, volume } }, active, loop, gain, pan }
     audio:layer { id, active }
     audio:mix   { list: [ { id, gain, pan } ] }   ~10 Hz from Lua
     audio:stop  { id }
   Callback
     audio:ended { id }   one-shot finished */
(() => {
  let ctx = null;
  const buffers = new Map();   // file → Promise<AudioBuffer|null>
  const sounds = new Map();    // id → sound
  const SMOOTH = 0.05;         // seconds, gain / pan smoothing
  const XFADE = 0.07;

  const audio = () => {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
    return ctx;
  };

  const load = file => {
    if (!buffers.has(file)) {
      buffers.set(file, fetch(`sounds/${file}`)
        .then(r => (r.ok ? r.arrayBuffer() : Promise.reject(r.status)))
        .then(b => audio().decodeAudioData(b))
        .catch(e => { console.warn('[nzt audio] could not load', file, e); return null; }));
    }
    return buffers.get(file);
  };

  function stop(id, fade = 0.08) {
    const s = sounds.get(id);
    if (!s) return;
    sounds.delete(id);
    const t = ctx.currentTime;
    s.master.gain.cancelScheduledValues(t);
    s.master.gain.setTargetAtTime(0, t, fade / 3);
    setTimeout(() => {
      Object.values(s.layers).forEach(l => { try { l.src.stop(); } catch (_) {} l.src.disconnect(); });
      s.master.disconnect(); s.pan.disconnect();
    }, fade * 1000 + 60);
  }

  async function play(d) {
    stop(d.id, 0.03);
    const c = audio();
    const master = c.createGain();
    const pan = c.createStereoPanner ? c.createStereoPanner() : null;
    master.gain.value = d.gain ?? 0;
    if (pan) { pan.pan.value = d.pan ?? 0; master.connect(pan).connect(c.destination); }
    else master.connect(c.destination);
    const names = Object.keys(d.layers || {});
    const active = names.includes(d.active) ? d.active : names[0];
    const s = { id: d.id, master, pan: pan || { pan: { setTargetAtTime() {} }, disconnect() {} }, layers: {}, active, loop: !!d.loop };
    sounds.set(d.id, s);

    const entries = Object.entries(d.layers || {});
    const decoded = await Promise.all(entries.map(([, def]) => load(def.file)));
    if (sounds.get(d.id) !== s) return; // stopped / replaced while loading

    const start = c.currentTime + 0.01;
    entries.forEach(([name, def], i) => {
      const buf = decoded[i];
      if (!buf) return;
      const src = c.createBufferSource();
      src.buffer = buf;
      src.loop = s.loop;
      const g = c.createGain();
      g.gain.value = name === s.active ? def.volume : 0;
      src.connect(g).connect(master);
      src.start(start);
      s.layers[name] = { src, g, vol: def.volume };
      if (!s.loop && name === s.active) {
        src.onended = () => {
          if (sounds.get(d.id) === s) { sounds.delete(d.id); master.disconnect(); NZ.post('audio:ended', { id: d.id }); }
        };
      }
    });
  }

  function layer(d) {
    const s = sounds.get(d.id);
    if (!s || s.active === d.active) return;
    s.active = d.active;
    const t = ctx.currentTime;
    Object.entries(s.layers).forEach(([name, l]) => {
      l.g.gain.cancelScheduledValues(t);
      l.g.gain.setTargetAtTime(name === d.active ? l.vol : 0, t, XFADE / 3);
    });
  }

  function mix(d) {
    if (!ctx) return;
    const t = ctx.currentTime;
    (d.list || []).forEach(m => {
      const s = sounds.get(m.id);
      if (!s) return;
      s.master.gain.setTargetAtTime(Math.max(0, m.gain), t, SMOOTH);
      s.pan.pan.setTargetAtTime(Math.max(-1, Math.min(1, m.pan || 0)), t, SMOOTH);
    });
  }

  NZ.on('audio:play', play);
  NZ.on('audio:layer', layer);
  NZ.on('audio:mix', mix);
  NZ.on('audio:stop', d => stop(d.id));

  // preview / debugging from the browser console
  window.NZT_AUDIO = { play, layer, mix, stop, sounds };
})();
