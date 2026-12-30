/* Tessera interface: camera, input, animation and panels. All rules live in engine.js. */
{
'use strict';
const E = Tessera, { HW, HH } = Art, $ = i => document.getElementById(i);
const cv = $('board'), ctx = cv.getContext('2d'), calm = matchMedia('(prefers-reduced-motion:reduce)');
const store = { get(k, d) { try { return JSON.parse(localStorage.getItem('tessera-' + k)) ?? d; } catch { return d; } }, set(k, v) { try { localStorage.setItem('tessera-' + k, JSON.stringify(v)); } catch {} } };
const esc = s => String(s).replace(/[&<>"']/g, m => '&#' + m.charCodeAt(0) + ';');
const ME = 0;
let S = null, demo = null, busy = false, sel = null, run = 0, W = 0, H = 0, dpr = 1;
let cam = { x: 0, y: 0, z: 1 }, warned = false, lastSave = null;
let sound = store.get('sound', true), tips = store.get('tips', true);
const V = () => S || demo;
const tribe = p => E.TRIBES[V().players[p].tribe];
const people = p => p === ME ? 'You' : tribe(p).name;

/* ---------- sound: a wooden knock, pitched by what happened ---------- */
let ac;
function tok(f = 420, v = .16, n = 1) {
  if (!sound || calm.matches && n > 1) return;
  try {
    ac = ac || new AudioContext(); if (ac.state === 'suspended') ac.resume();
    for (let i = 0; i < n; i++) { const t = ac.currentTime + i * .09, o = ac.createOscillator(), g = ac.createGain(); o.type = 'triangle'; o.frequency.setValueAtTime(f * (1 + i * .25), t); o.frequency.exponentialRampToValueAtTime(f * .6 * (1 + i * .25), t + .08); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.001, t + .11); o.connect(g).connect(ac.destination); o.start(t); o.stop(t + .12); }
  } catch {}
}

/* ---------- camera ---------- */
const wx = (x, y) => (x - y) * HW, wy = (x, y) => (x + y) * HH;
const toScreen = (x, y) => [(wx(x, y) - cam.x) * cam.z + W / 2, (wy(x, y) - cam.y) * cam.z + H / 2];
function toTile(px, py) {
  const a = ((px - W / 2) / cam.z + cam.x) / HW, b = ((py - H / 2) / cam.z + cam.y) / HH;
  return [Math.round((a + b) / 2), Math.round((b - a) / 2)];
}
function clamp() {
  const n = V().n; cam.z = Math.min(2, Math.max(.35, cam.z));
  cam.x = Math.min(n * HW * .9, Math.max(-n * HW * .9, cam.x)); cam.y = Math.min(n * HH * 2, Math.max(-HH * 2, cam.y));
}
let glide = null;
function lookAt(x, y, force) {
  const [sx, sy] = toScreen(x, y), low = $('dock').offsetHeight || 80;
  if (!force && sx > 60 && sx < W - 60 && sy > 110 && sy < H - low - 50) return Promise.resolve();
  const to = { x: wx(x, y), y: wy(x, y) + (low - 60) / 2 / cam.z };
  if (calm.matches) { Object.assign(cam, to); clamp(); paint(); return Promise.resolve(); }
  return new Promise(r => { glide = { fx: cam.x, fy: cam.y, ...to, t: performance.now(), r }; paint(); });
}
function resize() {
  dpr = Math.min(2, devicePixelRatio || 1); W = innerWidth; H = innerHeight; cv.width = W * dpr; cv.height = H * dpr;
  if (!S && demo) frameDemo(); paint();
}
function frameDemo() { const wide = W >= 900; cam.z = wide ? Math.max(.8, W / 1500) : Math.max(.42, Math.min(W / 760, H / 1500)); cam.x = wide ? 6 * HW * .5 : 0; cam.y = demo.n * HH - (wide ? H * .06 / cam.z : 0); if (!wide) cam.y += (H / 2 - (135 + demo.n * HH * cam.z)) / cam.z; }

/* ---------- drawing ---------- */
let shown = null, flips = new Map(), pos = new Map(), ghosts = [], pops = [], raf = 0, hints = null;
const paint = () => { if (!raf) raf = requestAnimationFrame(draw); };
const ease = t => 1 - (1 - t) ** 3;
function syncSeen(x, y) { // tiles that were just uncovered turn over, nearest first
  const s = V(), seen = s.players[ME].seen, now = performance.now();
  if (!shown || shown.length !== seen.length) { shown = seen.slice(); return; }
  for (let i = 0; i < seen.length; i++) if (seen[i] && !shown[i]) { shown[i] = 1; if (!calm.matches) flips.set(i, now + (x == null ? 0 : Math.min(9, Math.hypot(i % s.n - x, (i / s.n | 0) - y)) * 70)); }
}
function draw(now) {
  raf = 0; const s = V(); if (!s) return; let live = false;
  if (glide) { const t = Math.min(1, (now - glide.t) / 380), k = ease(t); cam.x = glide.fx + (glide.x - glide.fx) * k; cam.y = glide.fy + (glide.y - glide.fy) * k; clamp(); if (t >= 1) { const r = glide.r; glide = null; r(); } else live = true; }
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.fillStyle = '#f4b93a'; ctx.fillRect(0, 0, W, H);
  Art.use(ctx); const n = s.n, z = cam.z, me = s.players[ME], all = s === demo;
  const place = (x, y) => { const [sx, sy] = toScreen(x, y); ctx.setTransform(dpr * z, 0, 0, dpr * z, sx * dpr, sy * dpr); return [sx, sy]; };
  place((n - 1) / 2, (n - 1) / 2); // the board's shadow on the table
  const hw = n * HW, hh = n * HH; Art.P('rgba(140,80,0,.32)', 0, -hh + 34, hw + 10, 30, 0, hh + 42, -hw + 10, 30);
  const units = new Map();
  for (const u of s.units) {
    if (!all && !shown[E.ix(s, u.x, u.y)]) continue;
    const p = pos.get(u.id) || u, i = Math.ceil(p.y - .01) * n + Math.ceil(p.x - .01);
    if (!units.has(i)) units.set(i, []); units.get(i).push([u, p]);
  }
  const labels = [], bars = [];
  for (let d = 0; d <= 2 * n - 2; d++) for (let x = Math.max(0, d - n + 1); x <= Math.min(d, n - 1); x++) {
    const y = d - x, i = y * n + x, t = s.map[i], [sx, sy] = place(x, y);
    if (sx < -70 * z || sx > W + 70 * z || sy < -40 * z || sy > H + 90 * z) continue;
    let face = all || shown[i]; const f = flips.get(i);
    if (f != null) {
      const k = (now - f) / 340; live = true;
      if (k >= 1) flips.delete(i);
      else if (k < 0) face = 0;
      else { ctx.translate(0, -Math.sin(k * Math.PI) * 26); ctx.scale(1, Math.max(.06, Math.abs(1 - 2 * k))); if (k < .5) face = 0; }
    }
    if (!face) { Art.back(); continue; }
    Art.ground(t); const c = E.cityAt(s, x, y), own = t.c == null ? -1 : E.ownerOf(s, t), wet = E.isWater(t);
    if (t.road || c) roads(s, t, all);
    if (own >= 0) border(s, t, own, wet ? 5 : 0);
    if (sel && !all && sel.x === x && sel.y === y) { ctx.save(); ctx.translate(0, wet ? 5 : 0); Art.L('#fff', 4, 0, -HH * .86, HW * .86, 0, 0, HH * .86, -HW * .86, 0, 0, -HH * .86); ctx.restore(); }
    if (c) { Art.city(tribe(c.o).color, c.lvl, c.walls, c.cap); labels.push(c); } else Art.content(t, all || E.has(s, ME, 'climbing'));
    if (hints && hints.move.has(i)) { Art.O(Art.INK, 0, 14, 11, 7); Art.O('#fff', 0, 11, 11, 7); }
    if (hints && hints.work.has(i)) badge(28, -4, '+', '#0f7f63');
    for (const [u, p] of units.get(i) || []) unitAtPos(s, u, p, all, bars, now) && (live = true);
  }
  ghosts = ghosts.filter(g => { const k = (now - g.t) / 420; if (k >= 1) return false; live = true; place(g.x, g.y); ctx.globalAlpha = 1 - k; ctx.translate(0, -k * 18); ctx.rotate(k * .9); Art.unit(g.k, tribe(g.o).color, g.wet, g.lvl); ctx.globalAlpha = 1; return true; });
  for (const c of labels) label(s, c, place, all);
  for (const b of bars) { ctx.setTransform(...b.m); b.f(); }
  if (hints) for (const [i, r] of hints.hit) { const t = s.map[i]; place(t.x, t.y); Art.L('#fff', 8, 0, -HH * .92, HW * .92, 0, 0, HH * .92, -HW * .92, 0, 0, -HH * .92); Art.L('#d42a45', 4.5, 0, -HH * .92, HW * .92, 0, 0, HH * .92, -HW * .92, 0, 0, -HH * .92); badge(0, -58, r.kill ? 'Defeat' : '−' + r.dmg, '#d42a45'); if (r.ret) badge(0, 24, 'You −' + r.ret, Art.INK); }
  pops = pops.filter(p => { const k = (now - p.t) / 900; if (k >= 1) return false; live = true; place(p.x, p.y); ctx.globalAlpha = Math.min(1, 2.5 - 2.5 * k); badge(0, -44 - ease(Math.max(0, k)) * 26, p.s, p.c); ctx.globalAlpha = 1; return true; });
  void me; if (live) paint();
}
function badge(x, y, t, col) {
  ctx.font = '700 15px Rubik,sans-serif'; const w = Math.max(20, ctx.measureText(t).width + 12);
  ctx.beginPath(); ctx.roundRect(x - w / 2, y - 11, w, 21, 10.5); ctx.fillStyle = col; ctx.fill(); ctx.lineWidth = 2; ctx.strokeStyle = '#fff'; ctx.stroke();
  ctx.fillStyle = '#fff'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(t, x, y + .5);
}
function roads(s, t, all) {
  let any = 0;
  for (const q of E.around(s, t.x, t.y, 1)) if ((q.road || E.cityAt(s, q.x, q.y)) && (all || shown[E.ix(s, q.x, q.y)])) { any = 1; const dx = wx(q.x - t.x, q.y - t.y) / 2, dy = wy(q.x - t.x, q.y - t.y) / 2; Art.L('#8a5a2e', 9, 0, 1, dx, dy + 1); Art.L('#fff3dc', 6.5, 0, 0, dx, dy); }
  if (!any && t.road) Art.O('#fff3dc', 0, 0, 8, 5);
}
function border(s, t, o, dy) {
  const k = .9, a = HW * k, b = HH * k, col = tribe(o).color, e = [[0, -1, 0, -b, a, 0], [1, 0, a, 0, 0, b], [0, 1, 0, b, -a, 0], [-1, 0, -a, 0, 0, -b]];
  for (const [x, y, x1, y1, x2, y2] of e) { const q = E.at(s, t.x + x, t.y + y); if (!q || E.ownerOf(s, q) !== o) Art.L(col, 4, x1, y1 + dy, x2, y2 + dy); }
}
function unitAtPos(s, u, p, all, bars, now) {
  const t = E.at(s, Math.round(p.x), Math.round(p.y)) || E.at(s, u.x, u.y), wet = E.isWater(t), [sx, sy] = toScreen(p.x, p.y), z = cam.z;
  const mine = u.o === ME && !all, picked = sel && sel.id === u.id && !pos.has(u.id), inCity = !!E.cityAt(s, t.x, t.y);
  const lift = (picked ? 9 : 0) + (inCity ? -9 : -7) + (p.h || 0), sh = p.s ? Math.sin(now / 14) * 3 : 0;
  ctx.setTransform(dpr * z, 0, 0, dpr * z, (sx + (sh + (inCity ? 20 : 0)) * z) * dpr, (sy - (lift - (inCity ? 3 : 0)) * z) * dpr);
  if (picked) Art.O('rgba(53,22,64,.35)', 0, 10, 20, 9);
  const lvl = E.has(s, u.o, 'navigation') ? 2 : E.has(s, u.o, 'sailing') ? 1 : 0;
  const spent = mine && s.cur === ME && !busy && !E.canMove(s, u) && !E.targets(s, u).length;
  Art.unit(u.k, tribe(u.o).color, wet, lvl, spent);
  if (!all) {
    const m = ctx.getTransform();
    bars.push({ m: [m.a, m.b, m.c, m.d, m.e, m.f], f() {
      const low = u.hp <= u.max * .4; ctx.font = '700 13px Rubik,sans-serif'; ctx.beginPath(); ctx.roundRect(-29, -9, 20, 17, 8); ctx.fillStyle = low ? '#d42a45' : Art.INK; ctx.fill(); ctx.lineWidth = 1.8; ctx.strokeStyle = u.vet ? '#ffce3d' : '#fff'; ctx.stroke(); ctx.fillStyle = '#fff'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(u.hp, -19, 0);
      if (mine && s.cur === ME && !busy && E.canCapture(s, u)) badge(0, u.k === 'colossus' ? -84 : -56, 'Claim', '#0f7f63');
    } });
  }
  return !!p.s;
}
function label(s, c, place, all) {
  if (cam.z < .5) return;
  place(c.x, c.y); const k = Math.max(1, .8 / cam.z); ctx.translate(0, HH + 6); ctx.scale(k, k);
  ctx.font = '500 13px Rubik,sans-serif'; const w = ctx.measureText(c.name).width + 34, col = tribe(c.o).color;
  ctx.beginPath(); ctx.roundRect(-w / 2, -9, w, 19, 6); ctx.fillStyle = Art.INK; ctx.fill();
  ctx.beginPath(); ctx.roundRect(-w / 2, -9, 21, 19, 6); ctx.fillStyle = col; ctx.fill(); ctx.lineWidth = 1.6; ctx.strokeStyle = '#fff'; ctx.stroke();
  ctx.fillStyle = '#fff'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(c.lvl, -w / 2 + 10.5, 1); ctx.fillText(c.name, 10, 1);
  if (c.o === ME && !all) { const n = c.lvl + 1, g = 3, pw = (w - g * (n - 1)) / n; for (let i = 0; i < n; i++) { ctx.beginPath(); ctx.roundRect(-w / 2 + i * (pw + g), 13, pw, 6, 2); ctx.fillStyle = i < c.pop ? '#ffce3d' : '#fff'; ctx.fill(); ctx.lineWidth = 1.2; ctx.strokeStyle = Art.INK; ctx.stroke(); } }
}

/* ---------- playing back what the engine did ---------- */
const wait = ms => new Promise(r => setTimeout(r, calm.matches ? 0 : ms));
function tween(ms, f) { if (calm.matches) { f(1); return Promise.resolve(); } return new Promise(r => { const t0 = performance.now(), g = run, st = () => { if (g !== run) return r(); const k = Math.min(1, (performance.now() - t0) / ms); f(k); paint(); k < 1 ? requestAnimationFrame(st) : r(); }; st(); }); }
const pop = (x, y, s, c) => pops.push({ x, y, s, c, t: performance.now() });
function toast(msg, bad) { const d = document.createElement('div'); d.textContent = msg; if (bad) d.className = 'bad'; const b = $('toasts'); b.append(d); while (b.children.length > 3) b.firstChild.remove(); setTimeout(() => d.remove(), 3400); }
async function play(ev) {
  const s = S, n = s.n, g = run, sees = i => shown[i] || s.players[ME].seen[i];
  for (const e of ev) if (!pos.has(e.id)) { if (e.k === 'move') pos.set(e.id, { x: e.path[0] % n, y: e.path[0] / n | 0 }); if (e.k === 'hit') pos.set(e.id, { x: e.fx, y: e.fy }); }
  for (const e of ev) {
    if (g !== run) return;
    const mine = e.o === ME || e.p === ME;
    if (e.k === 'move') {
      if (mine || e.path.some(i => sees(i))) {
        const end = e.path[e.path.length - 1]; if (!mine && sees(end)) await lookAt(end % n, end / n | 0);
        for (let k = 1; k < e.path.length; k++) { const a = e.path[k - 1], b = e.path[k], p = pos.get(e.id) || {}; pos.set(e.id, p); await tween(mine ? 150 : 120, t => { p.x = a % n + (b % n - a % n) * t; p.y = (a / n | 0) + ((b / n | 0) - (a / n | 0)) * t; p.h = Math.sin(t * Math.PI) * 10; }); tok(300, .1); if (mine) syncSeen(b % n, b / n | 0); }
      }
      pos.delete(e.id);
    }
    if (e.k === 'hit') {
      if (sees(e.y * n + e.x) || sees(e.fy * n + e.fx)) {
        if (!mine) await lookAt(e.x, e.y);
        const p = pos.get(e.id) || {}; pos.set(e.id, p); const far = e.rg > 1, amt = far ? .12 : .55, v = E.unitAt(s, e.x, e.y);
        await tween(130, t => { p.x = e.fx + (e.x - e.fx) * amt * t; p.y = e.fy + (e.y - e.fy) * amt * t; });
        tok(170, .3, e.kill ? 2 : 1); pop(e.x, e.y, '−' + e.dmg, '#d42a45'); if (e.ret) pop(e.fx, e.fy, '−' + e.ret, Art.INK);
        if (e.kill) ghosts.push({ x: e.x, y: e.y, o: e.vo, k: e.uk, wet: E.isWater(E.at(s, e.x, e.y)), lvl: 0, t: performance.now() }); else if (v && v.o === e.vo) { const q = { x: e.x, y: e.y, s: 1 }; pos.set(v.id, q); setTimeout(() => { if (pos.get(v.id) === q) pos.delete(v.id); paint(); }, 220); }
        await tween(160, t => { p.x = e.fx + (e.x - e.fx) * amt * (1 - t); p.y = e.fy + (e.y - e.fy) * amt * (1 - t); });
        await wait(e.vo === ME ? 260 : 60);
      }
      pos.delete(e.id);
    }
    if (e.k === 'level' && e.p === ME) { pop(e.x, e.y, 'Level ' + e.lvl, '#0f7f63'); tok(520, .16, 3); }
    if (e.k === 'work' && mine) { tok(480, .14); syncSeen(e.x, e.y); }
    if (e.k === 'ruin' && mine) { toast(e.msg); tok(560, .16, 3); syncSeen(e.x, e.y); }
    if (e.k === 'vet' && mine) toast('Your ' + E.UNITS[e.unit].n.toLowerCase() + ' is a veteran, with 5 more health');
    if (e.k === 'tech' && mine) { toast('You learned ' + E.TECH[e.tech].n); tok(600, .15, 2); }
    if (e.k === 'train' && mine) tok(380, .16);
    if (e.k === 'link' && mine) toast(E.cityById(s, e.city).name + ' is linked to your capital by road');
    if (e.k === 'met' && (e.a === ME || e.b === ME)) toast('You met the ' + tribe(e.a === ME ? e.b : e.a).name);
    if (e.k === 'wonder') toast((mine ? 'You' : 'The ' + tribe(e.p).name) + ' built the ' + E.WONDERS[e.w].n);
    if (e.k === 'capture') {
      if (e.p === ME) { toast(e.from < 0 ? 'You founded ' + e.name : 'You took ' + e.name); tok(500, .18, 3); syncSeen(e.x, e.y); }
      else if (e.from === ME) { await lookAt(e.x, e.y); toast('The ' + tribe(e.p).name + ' took ' + e.name, 1); tok(150, .3, 2); }
    }
    if (e.k === 'fall' && e.p !== ME) toast('The ' + tribe(e.p).name + ' are out of the game');
    if (e.k === 'peace' && (e.a === ME || e.b === ME)) toast('Peace with the ' + tribe(e.a === ME ? e.b : e.a).name);
    if (e.k === 'denounce' && e.b === ME) toast('The ' + tribe(e.a).name + ' will break your treaty next turn', 1);
    if (e.k === 'war' && (e.a === ME || e.b === ME)) toast('War with the ' + tribe(e.a === ME ? e.b : e.a).name, 1);
    if (e.k === 'over') continue;
  }
}
async function act(f) { // one player action: change the state, then show it
  if (busy || !S || S.over || S.cur !== ME) return false;
  const g = run; busy = true; hints = null; const ok = f(); refresh(); await play(E.drain());
  if (g !== run) return ok;
  pos.clear(); syncSeen(); busy = false; save(); refresh();
  if (S.over) finish(); else rewards();
  return ok;
}
async function endTurn() {
  if (busy || !S || S.over) return;
  const cap = E.unitsOf(S, ME).find(u => E.canCapture(S, u));
  if (cap && !warned) { warned = true; pickUnit(cap); toast('This unit can claim the place it stands on. Tap End turn again to skip.'); return; }
  const g = run; busy = true; warned = false; sel = null; hints = null; tok(260, .2);
  E.endTurn(S); refresh();
  let last = performance.now();
  while (!S.over && S.cur !== ME) {
    $('b-end').lastChild.data = tribe(S.cur).name + '…';
    while (E.aiStep(S)) { const ev = E.drain(); if (ev.length) await play(ev); if (g !== run) return; if (performance.now() - last > 30) { await new Promise(r => setTimeout(r)); last = performance.now(); if (g !== run) return; } if (S.over) break; }
    await play(E.drain()); if (g !== run) return;
    if (!S.over) E.endTurn(S);
  }
  await play(E.drain()); if (g !== run) return;
  pos.clear(); syncSeen(); busy = false; save(); refresh();
  if (S.over) return finish();
  const inc = E.income(S, ME), cap0 = E.citiesOf(S, ME)[0]; if (cap0) pop(cap0.x, cap0.y, '+' + inc + ' gold', '#a86400');
  const siege = E.citiesOf(S, ME).find(c => { const u = E.unitAt(S, c.x, c.y); return u && E.hostile(S, u.o, ME); });
  if (siege) toast('Enemies hold ' + siege.name + '. Drive them out or lose the city.', 1);
  paint(); offers();
}

/* ---------- selection ---------- */
function setHints() {
  hints = null; if (!S || busy || S.cur !== ME || S.over) return;
  hints = { move: new Set(), hit: new Map(), work: new Set() };
  const u = sel && sel.id && S.units.find(q => q.id === sel.id);
  if (u && u.o === ME) { for (const i of E.reach(S, u).keys()) hints.move.add(i); for (const v of E.targets(S, u)) hints.hit.set(E.ix(S, v.x, v.y), E.predict(S, u, v)); }
  else for (const t of S.map) if (t.c != null && E.ownerOf(S, t) === ME && !E.unitAt(S, t.x, t.y) && E.worksAt(S, ME, t.x, t.y).some(w => w.ok && w.pop && !w.k.startsWith('w:'))) hints.work.add(E.ix(S, t.x, t.y));
}
function refresh() {
  if (!S) return;
  if (sel) { if (sel.id) { const u = S.units.find(q => q.id === sel.id); if (u) { sel.x = u.x; sel.y = u.y; } else sel = null; } }
  setHints(); const P = S.players[ME];
  $('gold').textContent = P.gold; $('inc').textContent = '+' + E.income(S, ME);
  $('turn').textContent = S.mode === 'score' ? S.turn + '/' + S.limit : S.turn; $('score').textContent = E.score(S, ME).toLocaleString('en');
  const mine = S.cur === ME && !busy && !S.over;
  for (const i of ['b-tech', 'b-tribes', 'b-next', 'b-end']) $(i).disabled = !mine;
  $('b-end').lastChild.data = busy && S.cur !== ME ? tribe(S.cur).name + '…' : 'End turn';
  $('b-tech').classList.toggle('dot', mine && Object.keys(E.TECH).some(k => E.techOpen(S, ME, k) && E.techCost(S, ME, k) <= P.gold));
  $('b-tribes').classList.toggle('dot', S.offers.length > 0);
  $('b-next').disabled = !mine || !ready().length;
  sheet(); tip(); paint();
}
const ready = () => E.unitsOf(S, ME).filter(u => E.canCapture(S, u) || (E.canMove(S, u) && E.reach(S, u).size) || E.targets(S, u).length).sort((a, b) => E.canCapture(S, b) - E.canCapture(S, a));
function pickUnit(u) { sel = { x: u.x, y: u.y, id: u.id }; tok(440, .1); lookAt(u.x, u.y); refresh(); }
function nextUnit() { if (busy) return; const r = ready(); if (!r.length) return; const i = r.findIndex(u => sel && u.id === sel.id); pickUnit(r[(i + 1) % r.length]); }
function tap(px, py) {
  if (!S) return; const [x, y] = toTile(px, py), t = E.at(S, x, y);
  if (!t || busy) { if (!t && !busy) { sel = null; refresh(); } return; }
  const i = E.ix(S, x, y), u = sel && sel.id && S.units.find(q => q.id === sel.id), here = shown[i] && E.unitAt(S, x, y);
  if (u && u.o === ME && hints) {
    if (hints.hit.has(i)) return act(() => E.attack(S, u, here));
    if (hints.move.has(i)) return act(() => E.move(S, u, x, y));
  }
  if (sel && sel.x === x && sel.y === y) { if (here && !sel.id) sel = { x, y, id: here.id }; else if (here && sel.id) sel = { x, y }; else sel = null; }
  else sel = here ? { x, y, id: here.id } : { x, y };
  tok(440, .1); refresh();
}
const coin = n => `<i class="coin"></i>${n}`;
function chip(a, img, name, small, no, big) { return `<button class="chip ${no ? 'no' : ''} ${big ? 'big' : ''}" data-a="${a}"><img src="${img}" alt="">${name}<small>${small}</small></button>`; }
const TN = { deep: 'Deep ocean', shore: 'Shallow water', field: 'Field', forest: 'Forest', mountain: 'Mountain' }, RN = { fruit: 'fruit', crop: 'crops', game: 'wild game', ore: 'ore', fish: 'fish', pearl: 'pearls' };
const BN = b => (E.WORKS[b] || E.WONDERS[b]).n;
function sheet() {
  const el = $('sheet'), keep = el.querySelector('.row')?.scrollLeft; if (!sel) { el.hidden = true; return; }
  const { x, y } = sel, t = E.at(S, x, y), seen = shown[E.ix(S, x, y)], c = seen && E.cityAt(S, x, y), u = sel.id && S.units.find(q => q.id === sel.id), own = E.ownerOf(S, t), mine = S.cur === ME && !busy;
  let img, name, sub, row = '', note = '';
  if (u) {
    const st = E.stats(S, u), boat = st !== E.UNITS[u.k], bonus = E.defBonus(S, u); img = Art.unitIcon(u.k, tribe(u.o).color);
    name = (u.vet ? 'Veteran ' : '') + (boat ? st.n + ' (' + E.UNITS[u.k].n.toLowerCase() + ' aboard)' : st.n);
    sub = `${u.o === ME ? '' : tribe(u.o).name + '. '}Health ${u.hp}/${u.max}, attack ${st.atk}, defence ${st.def}${bonus > 1 ? ' ×' + bonus : ''}, moves ${st.mv}${st.rg > 1 ? ', range ' + st.rg : ''}`;
    if (u.o === ME && mine) {
      if (E.canCapture(S, u)) row = chip('capture', c ? Art.cityIcon(tribe(c.o).color, c.lvl, 0, 0) : Art.tileIcon({ ...t, r: null }, 1), c ? 'Take ' + esc(c.name) : 'Claim village', 'Uses this unit’s turn', 0, 1);
      else if ((t.village || (c && E.hostile(S, c.o, ME)))) note = 'Hold this tile until your next turn, then claim it.';
      else if (!E.canMove(S, u) && !hints?.hit.size) note = 'Done for this turn.';
      else if (tips && S.turn < 4 && E.canMove(S, u)) note = 'Tap a white peg to move there. Look for villages.';
      else if (u.hp < u.max && !u.moved && !u.hit) note = 'Leave a hurt unit still for a turn and it recovers health.';
      if (c && c.o === ME) note += (note ? ' ' : '') + 'Tap the tile again to open the city.';
    }
  } else if (c) {
    img = Art.cityIcon(tribe(c.o).color, c.lvl, c.walls, c.cap); name = esc(c.name);
    sub = c.o === ME ? `Level ${c.lvl}, ${c.pop}/${c.lvl + 1} people to grow. Earns ${E.cityIncome(S, c)} gold. Room for ${Math.max(0, E.slots(S, c))} more units.` : `${tribe(c.o).name} city, level ${c.lvl}${c.walls ? ', walled' : ''}`;
    if (c.o === ME && mine) { const l = E.trainable(S, c), why = l[0].why; note = why ? why + '.' : ''; row = l.map(k => chip(k.locked ? 'tech:' + k.tech : k.ok ? 'train:' + k.k : 'no:' + (why || 'You need ' + k.cost + ' gold'), Art.unitIcon(k.k, tribe(ME).color), k.n, k.locked ? 'Needs ' + E.TECH[k.tech].n : coin(k.cost), !k.ok)).join(''); }
  } else if (!seen) { el.hidden = true; sel = null; return; }
  else {
    const ore = E.has(S, ME, 'climbing'); img = Art.tileIcon({ ...t, r: t.r === 'ore' && !ore ? null : t.r }, 1);
    name = t.village ? 'Village' : t.ruin ? 'Ruins' : t.b ? BN(t.b) : TN[t.t] + (t.r && (t.r !== 'ore' || ore) ? ' with ' + RN[t.r] : '');
    sub = t.village ? 'Stand a unit here, then claim it next turn to found a city.' : t.ruin ? 'Send any unit in to see what is left.' : t.r === 'pearl' ? 'With Pearling, a boat that reaches them brings 8 gold.' : own < 0 ? 'Unclaimed land' : own === ME ? 'Belongs to ' + esc(E.cityById(S, t.c).name) : tribe(own).name + ' land';
    if (mine) row = E.worksAt(S, ME, x, y).filter(w => !w.k.startsWith('w:') || !w.locked).sort((a, b) => a.locked - b.locked).map(w => chip(w.locked ? 'tech:' + w.tech : w.ok ? 'work:' + w.k : 'no:' + (S.players[ME].gold < w.cost ? 'You need ' + w.cost + ' gold' : 'An enemy stands here'), Art.workIcon(w.k), w.n, w.locked ? 'Needs ' + E.TECH[w.tech].n : (w.cost ? coin(w.cost) : 'Free') + (w.pop ? ` <span>+${w.pop} ${w.pop > 1 ? 'people' : 'person'}</span>` : w.k === 'clear' ? '<span>+1 gold</span>' : ''), !w.ok)).join('');
  }
  el.hidden = false;
  el.innerHTML = `<div class="top"><img src="${img}" alt=""><div><b class="n">${name}</b><p>${sub}</p></div><button class="x" data-a="close" aria-label="Close"><svg><use href="#i-x"/></svg></button></div>${note ? `<p class="note">${note}</p>` : ''}${row ? `<div class="row">${row}</div>` : ''}`;
  if (keep) { const r = el.querySelector('.row'); if (r) r.scrollLeft = keep; }
}
$('sheet').onclick = e => {
  const b = e.target.closest('[data-a]'); if (!b || busy) return; const [a, v] = b.dataset.a.split(/:(.*)/), { x, y } = sel;
  if (a === 'close') { sel = null; refresh(); }
  if (a === 'no') { toast(v); tok(160, .12); }
  if (a === 'tech') techs(v);
  if (a === 'train') act(() => E.train(S, E.cityAt(S, x, y), v));
  if (a === 'work') act(() => E.doWork(S, ME, x, y, v));
  if (a === 'capture') act(() => E.capture(S, S.units.find(u => u.id === sel.id)));
};

/* ---------- first-game tips ---------- */
function tip() {
  const el = $('tip'); let m = '';
  if (tips && S.cur === ME && !busy && !S.over && S.turn < 12 && !sel) {
    const us = E.unitsOf(S, ME), u = sel && sel.id && us.find(q => q.id === sel.id), P = S.players[ME];
    if (us.some(q => E.canCapture(S, q))) m = u && E.canCapture(S, u) ? 'Claim it now. New cities bring more gold.' : 'A unit is ready to claim a village. Tap it.';
    else if (S.turn < 3 && us.some(q => E.canMove(S, q))) m = 'Tap your piece to pick it up.';
    else if (hints && hints.work.size && !u) m = 'Tap a tile marked + to feed your city and help it grow.';
    else if (S.turn > 1 && S.turn < 8 && Object.keys(E.TECH).some(k => E.techOpen(S, ME, k) && E.techCost(S, ME, k) <= P.gold)) m = 'You can afford new knowledge. Open Research.';
    else if (S.turn < 5 && !u) m = P.gold >= 2 && E.citiesOf(S, ME).some(c => E.trainable(S, c).some(k => k.ok)) ? 'Tap your city to train another unit.' : 'All done? End your turn to earn gold.';
  }
  el.hidden = !m; if (m) el.firstChild.textContent = m;
}
$('tip').querySelector('button').onclick = () => { tips = false; store.set('tips', false); tip(); toast('Tips are off. Turn them on again from the menu.'); };

/* ---------- dialogs ---------- */
const dlg = $('dlg'), body = $('dlg-body'); let onDlg = null, locked = false;
function open(html, fn, lock) { body.innerHTML = html; onDlg = fn; locked = !!lock; if (!dlg.open) dlg.showModal(); body.scrollTop = 0; }
const head = t => `<div class="head"><h2>${t}</h2><button class="x" data-d="close" aria-label="Close"><svg><use href="#i-x"/></svg></button></div>`;
dlg.addEventListener('cancel', e => { if (locked) e.preventDefault(); });
dlg.onclick = e => { if (e.target === dlg) { if (!locked) dlg.close(); return; } const b = e.target.closest('[data-d]'); if (!b) return; if (b.dataset.d === 'close') return dlg.close(); onDlg && onDlg(b.dataset.d); };

function techs(focus) {
  const P = S.players[ME]; let cur = focus || Object.keys(E.TECH).find(k => E.techOpen(S, ME, k) && E.techCost(S, ME, k) <= P.gold) || Object.keys(E.TECH).find(k => E.techOpen(S, ME, k)) || 'foraging';
  if (focus) while (!E.techOpen(S, ME, cur) && !E.has(S, ME, cur) && E.TECH[cur].req) cur = E.TECH[cur].req;
  const btn = k => { const T = E.TECH[k], own = E.has(S, ME, k), op = E.techOpen(S, ME, k), c = E.techCost(S, ME, k); return `<button data-d="t:${k}" aria-pressed="${k === cur}" class="${own ? 'own' : op && c <= P.gold ? 'can' : ''}">${T.n}<small>${own ? 'Known' : op ? c + ' gold' : 'After ' + E.TECH[T.req].n}</small></button>`; };
  const show = () => {
    const y = body.scrollTop, T = E.TECH[cur], own = E.has(S, ME, cur), op = E.techOpen(S, ME, cur), c = E.techCost(S, ME, cur);
    open(head('Research') + `<p class="lead">You have ${P.gold} gold. Prices rise with every city you own.</p>` + E.BRANCHES.map(([, a, b, d]) => `<div class="tech"><div>${btn(a)}</div><div>${b.map(btn).join('')}</div><div>${d.map(btn).join('')}</div></div>`).join('')
      + `<div class="buy"><div><h3>${T.n}</h3><p>${T.d}</p></div><button class="go" data-d="buy" ${own || !op || c > P.gold ? 'disabled' : ''}>${own ? 'Known' : !op ? 'Locked' : c > P.gold ? c - P.gold + ' gold short' : 'Learn for ' + c}</button></div>`, d => {
      if (d === 'buy') { dlg.close(); act(() => E.research(S, ME, cur)); } else { cur = d.slice(2); tok(440, .08); show(); body.querySelector('[aria-pressed=true]').focus({ preventScroll: true }); }
    }); body.scrollTop = y;
  }; show();
}
function rewards() { // a city that levelled up asks for a choice
  const c = E.citiesOf(S, ME).find(c => c.up.length); if (!c) return offers();
  open(`<h2>${esc(c.name)} reached level ${c.up[0]}</h2><p class="lead">Choose what the city builds.</p><div class="opts">${E.rewardChoices(c.up[0]).map(r => `<button class="opt" data-d="${r}"><img src="${Art.rewIcon(r)}" alt=""><b>${E.REWARDS[r].n}</b>${E.REWARDS[r].d}</button>`).join('')}</div>`, r => { dlg.close(); act(() => E.chooseReward(S, c, r)).then(() => { syncSeen(c.x, c.y); paint(); }); }, true);
}
function offers() {
  const p = S.offers[0]; if (p == null || dlg.open || busy) return;
  open(`<h2>The ${tribe(p).name} offer peace</h2><div class="ppl"><div><img src="${Art.unitIcon('warrior', tribe(p).color)}" alt=""><p>Neither side can attack while a treaty holds. Either can end it with one turn’s notice.</p></div></div><div class="opts"><button class="go warn" data-d="no">Refuse</button><button class="go" data-d="yes">Sign the treaty</button></div>`, d => { dlg.close(); act(() => { S.offers.shift(); if (d === 'yes') E.sign(S, p, ME); }); }, true);
}
function ranking() {
  const r = S.players.map((_, i) => ({ i, v: E.score(S, i) })).sort((a, b) => b.v - a.v), top = Math.max(1, r[0].v);
  return r.map(({ i, v }) => ({ i, v, html: `<div class="bar" style="width:${v / top * 100}%;background:${tribe(i).color};box-shadow:0 0 0 1.5px #fff"></div>` }));
}
function tribes() {
  const row = ({ i, v, html }) => {
    const T = tribe(i), P = S.players[i], known = i === ME || E.met(S, ME, i); let b = '', say;
    if (!known) return `<div><img src="${Art.tileIcon({ x: 0, y: 0, t: 'deep', bio: 0 }, 1)}" alt=""><div><h3>Unknown tribe</h3><p>You have not met them yet.</p></div><span></span></div>`;
    const tr = S.treaty[[Math.min(i, ME), Math.max(i, ME)].join('-')];
    if (i === ME) say = 'Your tribe'; else if (P.dead) say = 'Out of the game'; else if (tr) { say = tr.end != null ? 'Treaty ends next turn' : 'At peace since turn ' + tr.since; if (tr.end == null) b = `<button class="go warn" data-d="war:${i}">Break treaty</button>`; }
    else { const k = E.power(S, i) / Math.max(1, E.power(S, ME)); say = 'At war. ' + (k > 1.25 ? 'Stronger than you' : k < .8 ? 'Weaker than you' : 'About as strong as you'); b = `<button class="go" data-d="ask:${i}">Offer peace</button>`; }
    return `<div><img src="${Art.unitIcon('warrior', T.color)}" alt=""><div><h3>${T.name}, ${v.toLocaleString('en')}</h3><p>${say}. ${(n => n + (n === 1 ? ' city' : ' cities'))(E.citiesOf(S, i).length)}.</p>${html}</div>${b || '<span></span>'}</div>`;
  };
  open(head('Tribes') + `<div class="ppl">${ranking().map(row).join('')}</div>`, d => {
    const [a, q] = d.split(':'), i = +q; dlg.close();
    act(() => { if (a === 'war') { E.denounce(S, ME, i); toast('Your treaty with the ' + tribe(i).name + ' ends when your next turn begins'); } else { const r = E.propose(S, ME, i); if (r === 'no') toast('The ' + tribe(i).name + ' refuse. They think they are winning.', 1); if (r === 'wait') toast('You asked recently. Try again in a few turns.'); } });
  });
}
function help() {
  const C = tribe(ME).color, row = (img, t) => `<div><img src="${img}" alt=""><p>${t}</p></div>`;
  open(head('How to play') + `<div class="help">${[
    [Art.unitIcon('rider', C), '<b>Explore.</b> Moving a unit turns over the tiles around it. Look for villages and ruins.'],
    [Art.tileIcon({ x: 0, y: 0, t: 'field', bio: 2, village: 1 }, 1), '<b>Expand.</b> End a move on a village or enemy city, survive until your next turn, then claim it.'],
    [Art.workIcon('farm'), '<b>Grow.</b> Tiles marked + add people. A full bar raises the city’s level, its gold, and offers a reward.'],
    [Art.unitIcon('swordsman', C), '<b>Fight.</b> The number over an enemy is the damage you will deal. The one below is what you take back. Hurt units hit softer.'],
    [Art.cityIcon(C, 2, 1, 0), '<b>Defend.</b> Units are harder to hurt in cities, more so behind walls, and in forests or mountains with the right knowledge.'],
    [Art.workIcon('w:temple'), '<b>Wonders.</b> Four exist, and each can be built once in the whole world, on an empty field in your land, for 20 gold.'],
  ].map(r => row(...r)).join('')}</div><p class="lead">Drag to pan and pinch to zoom. On a keyboard: N next unit, T research, E end turn, arrows pan, plus and minus zoom.</p>`);
}
function menu() {
  open(head('Menu') + `<div class="menu"><button class="go" data-d="help">How to play</button><button class="go alt" data-d="sound">Sound is ${sound ? 'on' : 'off'}</button><button class="go alt" data-d="tips">Tips are ${tips ? 'on' : 'off'}</button><button class="go alt" data-d="quit">Leave to title screen</button></div><p class="lead">Your game saves in this browser at every turn. You can continue it from the title screen.</p>`, d => {
    if (d === 'help') help(); if (d === 'sound') { sound = !sound; store.set('sound', sound); tok(); menu(); } if (d === 'tips') { tips = !tips; store.set('tips', tips); menu(); tip(); } if (d === 'quit') { dlg.close(); title(); }
  });
}
function finish() {
  store.set('save', null); lastSave = null; const o = S.over, won = o.win === ME, r = ranking(), place = r.findIndex(q => q.i === ME) + 1;
  const best = store.get('best', 0), sc = E.score(S, ME), rec = won && sc > best; if (rec) store.set('best', sc);
  if (won) tok(440, .2, 5); else tok(200, .2, 3); shown = S.players[ME].seen.slice(); S.players[ME].seen.fill(1); syncSeen(S.n / 2, S.n / 2); paint();
  open(`<h2>${won ? (o.why === 'score' ? 'You win on score' : 'The whole board is yours') : S.players[ME].dead ? 'Your last city has fallen' : 'You finish ' + ['first', 'second', 'third', 'fourth'][place - 1]}</h2><p class="lead">${won ? (rec ? 'Your best winning score yet.' : 'Your best winning score is ' + best.toLocaleString('en') + '.') : 'The ' + tribe(o.win).name + ' take this one.'}</p><div class="ppl">${r.map(({ i, v, html }) => `<div><img src="${Art.unitIcon('warrior', tribe(i).color)}" alt=""><div><h3>${i === ME ? 'You' : tribe(i).name}</h3>${html}</div><b>${v.toLocaleString('en')}</b></div>`).join('')}</div><div class="opts"><button class="go alt" style="background:var(--plum2)" data-d="close">See the map</button><button class="go" data-d="again">Play again</button></div>`, () => { dlg.close(); title(); });
}

/* ---------- title screen ---------- */
const F = {
  mode: [['score', 'Best score in 30 turns'], ['conquest', 'Conquer everyone']], rivals: [[1, '1'], [2, '2'], [3, '3']], diff: [[0, 'Gentle'], [1, 'Even'], [2, 'Fierce']], size: [[11, 'Small'], [14, 'Medium'], [18, 'Large']], kind: [['continent', 'Continent'], ['isles', 'Islands']],
};
const opt = Object.assign({ tribe: 0, mode: 'score', rivals: 2, diff: 0, size: 11, kind: 'continent' }, store.get('setup', {}));
$('f-tribe').insertAdjacentHTML('beforeend', E.TRIBES.map((t, i) => `<label><input type="radio" id="tribe-${t.id}" name="tribe" value="${i}"><img src="${Art.unitIcon(['warrior', 'archer', 'defender', 'rider'][i], t.color)}" alt="">${t.name}</label>`).join(''));
for (const k in F) $('f-' + k).insertAdjacentHTML('beforeend', '<div>' + F[k].map(([v, n]) => `<label><input type="radio" id="${k}-${v}" name="${k}" value="${v}">${n}</label>`).join('') + '</div>');
const form = document.querySelector('#start form');
function syncForm() {
  for (const k in opt) { const e = form.querySelector(`[name=${k}][value="${opt[k]}"]`); if (e) e.checked = true; }
  const T = E.TRIBES[opt.tribe]; $('blurb').textContent = T.people + '. ' + T.blurb; const nm = k => F[k].find(q => q[0] === opt[k])[1].toLowerCase();
  $('setup').textContent = `${opt.rivals} ${opt.rivals > 1 ? 'rivals' : 'rival'}, ${nm('diff')}, ${nm('size')}`;
}
form.onchange = e => { const k = e.target.name; opt[k] = isNaN(+e.target.value) ? e.target.value : +e.target.value; store.set('setup', opt); tok(440, .1); syncForm(); };
form.onsubmit = e => { e.preventDefault(); begin(E.newGame(opt)); };
$('b-continue').onclick = () => { const s = store.get('save', null) || lastSave; if (s) begin(s); };
function begin(s) {
  run++; S = s; busy = false; sel = null; warned = false; pos.clear(); flips.clear(); ghosts = []; pops = []; E.drain();
  document.body.classList.remove('title'); const c = E.citiesOf(S, ME)[0] || { x: S.n / 2, y: S.n / 2 };
  cam.z = Math.min(1.15, Math.max(.85, W / 430)); const fresh = S.turn === 1 && E.unitsOf(S, ME).every(u => !u.moved);
  shown = fresh && !calm.matches ? new Array(S.n * S.n).fill(0) : S.players[ME].seen.slice(); syncSeen(c.x, c.y);
  lookAt(c.x, c.y, true); if (glide) { cam.x = glide.x; cam.y = glide.y; glide = null; } tok(330, .18, 3); save(); refresh(); if (E.citiesOf(S, ME).some(q => q.up.length)) rewards(); else offers();
}
function save() { if (S && !S.over && S.cur === ME) { lastSave = JSON.parse(JSON.stringify(S)); store.set('save', S); } }
function title() {
  run++; S = null; busy = false; sel = null; hints = null; pos.clear(); flips.clear(); ghosts = []; pops = []; $('toasts').textContent = '';
  if (!demo) { demo = E.newGame({ seed: 12, size: 11, rivals: 3, tribe: 3, allAI: true, diff: 2 }); while (demo.turn < 17 && !demo.over) { while (E.aiStep(demo)); E.endTurn(demo); } E.drain(); }
  document.body.classList.add('title'); $('b-continue').hidden = !(store.get('save', null) || lastSave); syncForm(); frameDemo(); paint();
}

/* ---------- input ---------- */
const pts = new Map(); let moved = 0, pinch = 0;
cv.onpointerdown = e => { if (!S) return; cv.setPointerCapture(e.pointerId); pts.set(e.pointerId, [e.clientX, e.clientY]); if (pts.size === 1) moved = 0; else moved = 99; pinch = 0; };
cv.onpointermove = e => {
  const p = pts.get(e.pointerId); if (!p) return; const dx = e.clientX - p[0], dy = e.clientY - p[1]; p[0] = e.clientX; p[1] = e.clientY; moved += Math.abs(dx) + Math.abs(dy);
  if (pts.size === 1) { if (moved > 9) { glide && glide.r(); glide = null; cam.x -= dx / cam.z; cam.y -= dy / cam.z; } }
  else { const [a, b] = [...pts.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch) zoom(d / pinch, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2); pinch = d; cam.x -= dx / 2 / cam.z; cam.y -= dy / 2 / cam.z; }
  clamp(); paint();
};
cv.onpointerup = e => { if (!pts.delete(e.pointerId)) return; pinch = 0; if (moved <= 9 && !pts.size) tap(e.clientX, e.clientY); };
cv.onpointercancel = e => { pts.delete(e.pointerId); pinch = 0; };
function zoom(k, px = W / 2, py = H / 2) { const z0 = cam.z, ox = (px - W / 2) / z0 + cam.x, oy = (py - H / 2) / z0 + cam.y; cam.z *= k; clamp(); cam.x = ox - (px - W / 2) / cam.z; cam.y = oy - (py - H / 2) / cam.z; clamp(); paint(); }
cv.addEventListener('wheel', e => { if (!S) return; e.preventDefault(); zoom(Math.exp(-Math.max(-60, Math.min(60, e.deltaY)) * .004), e.clientX, e.clientY); }, { passive: false });
addEventListener('keydown', e => {
  if (!S || dlg.open || e.metaKey || e.ctrlKey || e.altKey) return; const k = e.key.toLowerCase(), pan = { arrowleft: [-60, 0], arrowright: [60, 0], arrowup: [0, -60], arrowdown: [0, 60] }[k];
  if (pan) { cam.x += pan[0] / cam.z; cam.y += pan[1] / cam.z; clamp(); paint(); e.preventDefault(); }
  if (k === '+' || k === '=') zoom(1.2); if (k === '-') zoom(1 / 1.2);
  if (busy) return; if (k === 'n') nextUnit(); if (k === 't') techs(); if (k === 'e') endTurn(); if (k === 'escape') { sel = null; refresh(); }
});
$('b-tech').onclick = () => techs(); $('b-tribes').onclick = tribes; $('b-next').onclick = nextUnit; $('b-end').onclick = endTurn; $('b-menu').onclick = menu;
addEventListener('resize', resize);
document.fonts?.ready.then(paint);

// survives a new version of the page: the running game comes back where it was
const hot = window.claude?.hot; hot?.snapshot(() => ({ s: S && lastSave }));
const boot = d => { resize(); title(); if (d && d.s) begin(d.s); };
hot?.ready ? hot.ready(boot) : boot(hot?.data);
}
