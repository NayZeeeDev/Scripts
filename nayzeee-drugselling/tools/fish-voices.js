#!/usr/bin/env node
/*
 * nayzeee-drugselling - Fish Audio voice generator
 *
 * Reads the fence dialogue lines from config.lua and turns every line into an MP3 with the
 * Fish Audio voice you picked for that fence (Config.Fences.<id>.voice.id). The files land in
 * html/voices/<fence>/<hash>.mp3 and the conversation plays them automatically.
 *
 * Usage (from the nayzeee-drugselling folder, Node 18+):
 *   Windows PowerShell:  $env:FISH_API_KEY="your key";  node tools/fish-voices.js
 *   Windows cmd:         set FISH_API_KEY=your key   &&  node tools/fish-voices.js
 *   Linux / macOS:       FISH_API_KEY=your key node tools/fish-voices.js
 *
 * Easiest on Windows: double-click tools/make-voices.bat and paste the key.
 *
 * Options:
 *   --check        before a release: is every line voiced? No API calls, nothing is changed
 *   --dry          list what would be generated, no API calls
 *   --only=vonny   only one fence (comma list allowed)
 *   --force        regenerate files that already exist
 *   --keep         don't delete MP3s whose line no longer exists in config.lua
 *
 * Keep the API key in your terminal only. Never paste it into config.lua or any resource file.
 * Restart the resource afterwards so players download the new files.
 */
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const OUT = path.join(ROOT, 'html', 'voices');
const args = Object.fromEntries(process.argv.slice(2).map((a) => {
    const m = a.replace(/^--/, '').split('=');
    return [m[0], m[1] === undefined ? true : m[1]];
}));

/* ------------------------------------------------------------------ */
/* minimal Lua table reader (enough for config.lua)                    */
/* ------------------------------------------------------------------ */
function tokenize(src) {
    const t = [];
    let i = 0;
    const n = src.length;
    const longBracket = (at) => {           // returns level or -1 for [[ / [==[
        if (src[at] !== '[') return -1;
        let j = at + 1, lvl = 0;
        while (src[j] === '=') { lvl++; j++; }
        return src[j] === '[' ? lvl : -1;
    };
    const readLong = (at, lvl) => {
        const open = 2 + lvl, close = ']' + '='.repeat(lvl) + ']';
        const end = src.indexOf(close, at + open);
        if (end < 0) throw new Error('unclosed long string');
        let s = src.slice(at + open, end);
        if (s[0] === '\n') s = s.slice(1);
        return { s, next: end + close.length };
    };
    while (i < n) {
        const c = src[i];
        if (/\s/.test(c)) { i++; continue; }
        if (c === '-' && src[i + 1] === '-') {
            const lvl = longBracket(i + 2);
            if (lvl >= 0) { i = readLong(i + 2, lvl).next; continue; }
            while (i < n && src[i] !== '\n') i++;
            continue;
        }
        if (c === '"' || c === "'" || c === '`') {
            let j = i + 1, s = '';
            while (j < n && src[j] !== c) {
                if (src[j] === '\\') {
                    const e = src[j + 1];
                    const map = { n: '\n', t: '\t', r: '\r', '\\': '\\', '"': '"', "'": "'", '\n': '\n', a: '\x07', b: '\b', f: '\f', v: '\v' };
                    if (e in map) { s += map[e]; j += 2; continue; }
                    if (/\d/.test(e)) { const m = /^\d{1,3}/.exec(src.slice(j + 1)); s += String.fromCharCode(+m[0]); j += 1 + m[0].length; continue; }
                    s += e; j += 2; continue;
                }
                s += src[j++];
            }
            t.push({ k: c === '`' ? 'hash' : 'str', v: s });
            i = j + 1;
            continue;
        }
        if (c === '[') {
            const lvl = longBracket(i);
            if (lvl >= 0) { const r = readLong(i, lvl); t.push({ k: 'str', v: r.s }); i = r.next; continue; }
        }
        let m;
        if ((m = /^(0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)/.exec(src.slice(i, i + 40)))) { t.push({ k: 'num', v: Number(m[0]) }); i += m[0].length; continue; }
        if ((m = /^[A-Za-z_][A-Za-z0-9_]*/.exec(src.slice(i, i + 80)))) { t.push({ k: 'name', v: m[0] }); i += m[0].length; continue; }
        if ((m = /^(\.\.\.|\.\.|==|~=|<=|>=|<<|>>|\/\/|::|[{}()\[\]=,;.:+\-*\/%^#<>&|~])/.exec(src.slice(i, i + 3)))) { t.push({ k: 'sym', v: m[0] }); i += m[0].length; continue; }
        i++;
    }
    return t;
}

function parser(tokens) {
    let p = 0;
    const peek = (o = 0) => tokens[p + o];
    const is = (k, v, o = 0) => { const x = peek(o); return x && x.k === k && (v === undefined || x.v === v); };
    const skipBalanced = (open, close) => {
        let d = 0;
        do { if (is('sym', open)) d++; else if (is('sym', close)) d--; p++; } while (d > 0 && p < tokens.length);
    };
    function skipRest() {       // skip an expression we don't understand up to , ; or } at depth 0
        while (p < tokens.length && !(is('sym', ',') || is('sym', ';') || is('sym', '}'))) {
            if (is('sym', '{')) skipBalanced('{', '}');
            else if (is('sym', '(')) skipBalanced('(', ')');
            else if (is('sym', '[')) skipBalanced('[', ']');
            else p++;
        }
        return null;
    }
    function value() {
        const x = peek();
        if (!x) return null;
        let v;
        if (x.k === 'str' || x.k === 'hash' || x.k === 'num') { p++; v = x.v; }
        else if (x.k === 'name' && (x.v === 'true' || x.v === 'false')) { p++; v = x.v === 'true'; }
        else if (x.k === 'name' && x.v === 'nil') { p++; v = null; }
        else if (is('sym', '{')) v = table();
        else if (is('sym', '-') && is('num', undefined, 1)) { p += 2; v = -tokens[p - 1].v; }
        else return skipRest();
        // anything trailing (operators, concatenation, calls) -> unknown
        if (!(is('sym', ',') || is('sym', ';') || is('sym', '}') || is('sym', ']') || p >= tokens.length)) return skipRest();
        return v;
    }
    function table() {
        p++; // {
        const arr = [], obj = {};
        let hasKeys = false;
        while (p < tokens.length && !is('sym', '}')) {
            let key = null;
            if (is('name') && is('sym', '=', 1)) { key = peek().v; p += 2; }
            else if (is('sym', '[')) {
                p++; const k = value(); if (is('sym', ']')) p++; if (is('sym', '=')) p++; key = k;
            }
            const v = value();
            if (key !== null && key !== undefined) { obj[key] = v; hasKeys = true; } else arr.push(v);
            if (is('sym', ',') || is('sym', ';')) p++;
        }
        p++; // }
        if (!hasKeys) return arr;
        arr.forEach((v, i) => { obj[i + 1] = v; });
        return obj;
    }
    function find(dotted) {      // Config.Fences = { ... }
        const parts = dotted.split('.');
        for (p = 0; p < tokens.length; p++) {
            let ok = true, q = p;
            for (let i = 0; i < parts.length; i++) {
                if (!(tokens[q] && tokens[q].k === 'name' && tokens[q].v === parts[i])) { ok = false; break; }
                q++;
                if (i < parts.length - 1) { if (!(tokens[q] && tokens[q].v === '.')) { ok = false; break; } q++; }
            }
            if (ok && tokens[q] && tokens[q].v === '=' && tokens[q + 1] && tokens[q + 1].v === '{') { p = q + 1; return table(); }
        }
        return null;
    }
    return { find };
}

/* ------------------------------------------------------------------ */
/* same hash the client uses: GetHashKey (joaat, ASCII lower-case)     */
/* ------------------------------------------------------------------ */
function joaat(str) {
    const bytes = Buffer.from(str, 'utf8');
    let h = 0;
    for (let b of bytes) {
        if (b >= 65 && b <= 90) b += 32;
        h = (h + b) >>> 0;
        h = (h + (h << 10)) >>> 0;
        h = (h ^ (h >>> 6)) >>> 0;
    }
    h = (h + (h << 3)) >>> 0;
    h = (h ^ (h >>> 11)) >>> 0;
    h = (h + (h << 15)) >>> 0;
    return h.toString(16).padStart(8, '0');
}

/* ------------------------------------------------------------------ */
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function tts(key, model, voice, text, speed) {
    for (let attempt = 1; attempt <= 5; attempt++) {
        const res = await fetch('https://api.fish.audio/v1/tts', {
            method: 'POST',
            headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', model },
            body: JSON.stringify({ text, reference_id: voice, format: 'mp3', mp3_bitrate: 128, latency: 'normal', normalize: true, prosody: { speed } }),
        });
        if (res.ok) return Buffer.from(await res.arrayBuffer());
        let msg = '';
        try { msg = (await res.json()).message || ''; } catch { /* non-json */ }
        if (res.status === 429 || res.status >= 500) { await sleep(1500 * attempt); continue; }
        const hint = { 401: 'bad or missing API key', 402: 'out of API credit', 404: 'voice id not found (check the id in config.lua)' }[res.status] || '';
        throw new Error(`HTTP ${res.status} ${hint} ${msg}`.trim());
    }
    throw new Error('rate limited too many times, try again later');
}

async function main() {
    const src = fs.readFileSync(path.join(ROOT, 'config.lua'), 'utf8');
    const P = parser(tokenize(src));
    const voices = P.find('Config.Voices') || {};
    const fences = P.find('Config.Fences') || {};
    const model = voices.model || 's3-pro';
    const speed = typeof voices.speed === 'number' ? voices.speed : 1.0;
    const only = typeof args.only === 'string' ? new Set(args.only.split(',')) : null;

    const jobs = [];
    const wanted = {};               // fence -> Set(hash)
    for (const [id, f] of Object.entries(fences)) {
        if (!f || typeof f !== 'object' || !f.lines) continue;
        const v = f.voice || {};
        if (!v.id) { console.log(`- ${id}: no voice id set, skipped`); continue; }
        wanted[id] = new Set();
        for (const list of Object.values(f.lines)) {
            for (const line of Array.isArray(list) ? list : Object.values(list || {})) {
                if (typeof line !== 'string' || !line.trim()) continue;
                const h = joaat(line);
                if (wanted[id].has(h)) continue;
                wanted[id].add(h);
                if (only && !only.has(id)) continue;
                // voice.say = { ['English line'] = 'what he actually says' } -> spoken in another language, English stays on screen
                const spoken = (v.say && typeof v.say === 'object' && typeof v.say[line] === 'string') ? v.say[line] : line;
                jobs.push({ id, voice: v.id, text: (v.style ? v.style + ' ' : '') + spoken, line, file: path.join(OUT, id, h + '.mp3') });
            }
        }
    }

    const todo = jobs.filter((j) => args.force || !fs.existsSync(j.file));
    const bytes = todo.reduce((a, j) => a + Buffer.byteLength(j.text), 0);
    if (!args.check) console.log(`${jobs.length} voiced lines, ${todo.length} to generate, ${bytes.toLocaleString('en-US')} bytes of text (model ${model})`);
    if (args.check) {
        let have = [];
        try { have = JSON.parse(fs.readFileSync(path.join(OUT, 'index.json'), 'utf8')); } catch { /* none yet */ }
        const listed = new Set(have);
        const missing = jobs.filter((j) => !fs.existsSync(j.file) || fs.statSync(j.file).size < 200 || !listed.has(`voices/${j.id}/${path.basename(j.file)}`));
        const by = {};
        missing.forEach((j) => { by[j.id] = (by[j.id] || 0) + 1; });
        Object.entries(by).forEach(([id, n]) => console.log(`  ${id}: ${n} missing`));
        console.log(missing.length ? `NOT READY: ${missing.length} of ${jobs.length} lines have no voice. Run the tool before you zip the resource.` : `READY: all ${jobs.length} lines are voiced.`);
        process.exitCode = missing.length ? 1 : 0;
        return undefined;
    }
    if (args.dry) { todo.forEach((j) => console.log(`  [${j.id}] ${path.relative(ROOT, j.file)}  "${j.text}"`)); return writeIndex(wanted, true); }

    const key = process.env.FISH_API_KEY;
    if (todo.length && !key) { console.error('Set FISH_API_KEY in this terminal first (see the top of this file).'); process.exit(1); }

    let ok = 0, fail = 0;
    for (const j of todo) {
        try {
            const mp3 = await tts(key, model, j.voice, j.text, speed);
            fs.mkdirSync(path.dirname(j.file), { recursive: true });
            fs.writeFileSync(j.file, mp3);
            ok++;
            console.log(`  ok  [${j.id}] ${j.line}`);
        } catch (e) {
            fail++;
            console.log(`  ERR [${j.id}] ${j.line}  -> ${e.message}`);
            if (/key|credit/.test(e.message)) break;
        }
    }
    writeIndex(wanted, false);
    console.log(`done: ${ok} generated, ${fail} failed. Restart the resource to send them to players.`);
}

function writeIndex(wanted, dry) {
    const list = [];
    if (fs.existsSync(OUT)) {
        for (const id of fs.readdirSync(OUT)) {
            const dir = path.join(OUT, id);
            if (!fs.statSync(dir).isDirectory()) continue;
            for (const f of fs.readdirSync(dir)) {
                if (!f.endsWith('.mp3')) continue;
                const h = f.slice(0, -4);
                if (!args.keep && (!wanted[id] || !wanted[id].has(h))) {
                    if (!dry) { fs.unlinkSync(path.join(dir, f)); console.log(`  removed old ${id}/${f}`); }
                    continue;
                }
                list.push(`voices/${id}/${f}`);
            }
        }
    }
    if (!dry) {
        fs.mkdirSync(OUT, { recursive: true });
        fs.writeFileSync(path.join(OUT, 'index.json'), JSON.stringify(list.sort(), null, 1));
    }
}

if (require.main === module) main().catch((e) => { console.error(e.message); process.exit(1); });
module.exports = { tokenize, parser, joaat };
