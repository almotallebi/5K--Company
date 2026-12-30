/* Tessera rules engine. No DOM: everything here runs in Node as well as the browser.
   The whole game lives in one plain-JSON state object, so saving is JSON.stringify. */
(function (root) {
'use strict';

const TRIBES = [
  { id: 'sol',  name: 'Solari',  people: 'Dune farmers',       tech: 'foraging', color: '#f0761b', dark: '#a9480a', blurb: 'Start with Foraging. Fruit feeds an early second city level.',
    cities: ['Amberfall', 'Dunemere', 'Sahrin', 'Oriole', 'Kessa', 'Marrow', 'Tamsin', 'Halcyon', 'Zephra', 'Ochre'] },
  { id: 'fjo',  name: 'Fjorn',   people: 'Ice sailors',        tech: 'fishing',  color: '#2c4fd0', dark: '#182f8c', blurb: 'Start with Fishing. Ports and boats from the first turn.',
    cities: ['Skerrow', 'Hvalund', 'Isvik', 'Norrholt', 'Brimhavn', 'Tjarn', 'Eldskar', 'Runevik', 'Osmund', 'Frosthal'] },
  { id: 'ver',  name: 'Verdani', people: 'Forest hunters',     tech: 'hunting',  color: '#12784a', dark: '#074a2b', blurb: 'Start with Hunting. Close to archers and lumber.',
    cities: ['Fernhollow', 'Mosswick', 'Thornby', 'Elderglen', 'Bramble', 'Oakmere', 'Sylvane', 'Wren', 'Briar', 'Lindenfel'] },
  { id: 'kar',  name: 'Karsa',   people: 'Highland riders',    tech: 'riding',   color: '#d42a45', dark: '#8a1329', blurb: 'Start with Riding and a mounted scout that moves twice as far.',
    cities: ['Redcrag', 'Tarkhan', 'Basalt', 'Korrin', 'Emberol', 'Vashti', 'Garnet', 'Stonewake', 'Durn', 'Cinderpeak'] },
];

const TECH = {
  foraging:   { n: 'Foraging',    t: 1, d: 'Gather fruit from fields.' },
  farming:    { n: 'Farming',     t: 2, req: 'foraging', d: 'Build farms on crops.' },
  phalanx:    { n: 'Phalanx',     t: 2, req: 'foraging', d: 'Train defenders. Build the Grand Bastion.' },
  milling:    { n: 'Milling',     t: 3, req: 'farming',  d: 'Build windmills that grow with every farm beside them.' },
  hunting:    { n: 'Hunting',     t: 1, d: 'Hunt wild game in forests.' },
  archery:    { n: 'Archery',     t: 2, req: 'hunting',  d: 'Train archers. Your units defend better in forests.' },
  forestry:   { n: 'Forestry',    t: 2, req: 'hunting',  d: 'Build lumber huts, or clear forest for gold.' },
  engineering:{ n: 'Engineering', t: 3, req: 'forestry', d: 'Train catapults. Build sawmills beside lumber huts.' },
  climbing:   { n: 'Climbing',    t: 1, d: 'Cross mountains, defend better on them, and see ore.' },
  mining:     { n: 'Mining',      t: 2, req: 'climbing', d: 'Build mines on ore.' },
  philosophy: { n: 'Philosophy',  t: 2, req: 'climbing', d: 'All research costs a quarter less. Build the Great Library.' },
  smithing:   { n: 'Smithing',    t: 3, req: 'mining',   d: 'Train swordsmen. Build forges beside mines.' },
  riding:     { n: 'Riding',      t: 1, d: 'Train riders, who can strike and then retreat.' },
  roads:      { n: 'Roads',       t: 2, req: 'riding',   d: 'Lay roads. Moving is twice as fast and linked cities grow.' },
  medicine:   { n: 'Medicine',    t: 2, req: 'riding',   d: 'Resting units recover twice as much health.' },
  trade:      { n: 'Trade',       t: 3, req: 'roads',    d: 'Every city earns 1 more gold. Build the Sun Temple.' },
  chivalry:   { n: 'Chivalry',    t: 3, req: 'medicine', d: 'Train knights, who attack again after every kill.' },
  fishing:    { n: 'Fishing',     t: 1, d: 'Catch fish and build ports. Units board boats at ports.' },
  sailing:    { n: 'Sailing',     t: 2, req: 'fishing',  d: 'Boats become ships that cross deep ocean.' },
  pearling:   { n: 'Pearling',    t: 2, req: 'fishing',  d: 'Boats that reach pearls bring back 8 gold.' },
  navigation: { n: 'Navigation',  t: 3, req: 'sailing',  d: 'Ships become warships. Build the Lighthouse.' },
};
const BRANCHES = [
  ['Land', 'foraging', ['farming', 'phalanx'], ['milling']],
  ['Forest', 'hunting', ['forestry', 'archery'], ['engineering']],
  ['Mountain', 'climbing', ['mining', 'philosophy'], ['smithing']],
  ['Plains', 'riding', ['roads', 'medicine'], ['trade', 'chivalry']],
  ['Sea', 'fishing', ['sailing', 'pearling'], ['navigation']],
];

// dash: may attack after moving. escape: may move after attacking. persist: attacks again after a kill.
const UNITS = {
  warrior:  { n: 'Warrior',   hp: 10, atk: 2,   def: 2, mv: 1, rg: 1, cost: 2, dash: 1 },
  archer:   { n: 'Archer',    hp: 10, atk: 2,   def: 1, mv: 1, rg: 2, cost: 3, dash: 1, tech: 'archery' },
  defender: { n: 'Defender',  hp: 15, atk: 1,   def: 3, mv: 1, rg: 1, cost: 3, tech: 'phalanx' },
  rider:    { n: 'Rider',     hp: 10, atk: 2,   def: 1, mv: 2, rg: 1, cost: 3, dash: 1, escape: 1, tech: 'riding' },
  swordsman:{ n: 'Swordsman', hp: 15, atk: 3,   def: 3, mv: 1, rg: 1, cost: 5, dash: 1, tech: 'smithing' },
  catapult: { n: 'Catapult',  hp: 10, atk: 4,   def: 0, mv: 1, rg: 3, cost: 8, tech: 'engineering' },
  knight:   { n: 'Knight',    hp: 10, atk: 3.5, def: 1, mv: 3, rg: 1, cost: 8, dash: 1, persist: 1, tech: 'chivalry' },
  colossus: { n: 'Colossus',  hp: 40, atk: 5,   def: 4, mv: 1, rg: 1, cost: 20, special: 1 },
};
const BOATS = [
  { n: 'Raft',    atk: 1, def: 1, mv: 2, rg: 2, dash: 1 },
  { n: 'Ship',    atk: 2, def: 2, mv: 3, rg: 2, dash: 1 },
  { n: 'Warship', atk: 4, def: 3, mv: 3, rg: 2, dash: 1 },
];

// What a city can do on a tile in its territory.
const WORKS = {
  fruit:  { n: 'Gather fruit', tech: 'foraging', cost: 2, pop: 1, res: 'fruit' },
  game:   { n: 'Hunt game',    tech: 'hunting',  cost: 2, pop: 1, res: 'game' },
  fish:   { n: 'Catch fish',   tech: 'fishing',  cost: 2, pop: 1, res: 'fish' },
  farm:   { n: 'Farm',         tech: 'farming',  cost: 5, pop: 2, res: 'crop', b: 'farm' },
  mine:   { n: 'Mine',         tech: 'mining',   cost: 5, pop: 2, res: 'ore', b: 'mine' },
  hut:    { n: 'Lumber hut',   tech: 'forestry', cost: 3, pop: 1, ter: 'forest', b: 'hut' },
  port:   { n: 'Port',         tech: 'fishing',  cost: 7, pop: 2, ter: 'shore', b: 'port' },
  mill:   { n: 'Windmill',     tech: 'milling',  cost: 5, ter: 'field', b: 'mill',    near: 'farm', each: 1 },
  sawmill:{ n: 'Sawmill',      tech: 'engineering', cost: 5, ter: 'field', b: 'sawmill', near: 'hut', each: 1 },
  forge:  { n: 'Forge',        tech: 'smithing', cost: 5, ter: 'field', b: 'forge',   near: 'mine', each: 2 },
  clear:  { n: 'Clear forest', tech: 'forestry', cost: 0, ter: 'forest', gold: 1 },
  road:   { n: 'Road',         tech: 'roads',    cost: 2 },
};
const WONDERS = {
  library:    { n: 'Great Library', tech: 'philosophy', d: 'A free technology, at once.' },
  temple:     { n: 'Sun Temple',    tech: 'trade',      d: '4 more gold every turn.' },
  bastion:    { n: 'Grand Bastion', tech: 'phalanx',    d: 'Walls around every city you hold now.' },
  lighthouse: { n: 'Lighthouse',    tech: 'navigation', d: 'Reveals the whole map.' },
};
const WONDER_COST = 20, WONDER_POP = 3;
const REWARDS = {
  workshop: { n: 'Workshop', d: '1 more gold every turn' },
  explorer: { n: 'Explorer', d: 'Scouts the land around the city' },
  walls:    { n: 'City walls', d: 'Units inside defend far better' },
  gold:     { n: 'Treasury', d: '6 gold now' },
  growth:   { n: 'Festival', d: '3 population now' },
  borders:  { n: 'Expand borders', d: 'Territory grows by one ring' },
  garden:   { n: 'Gardens', d: '250 score' },
  colossus: { n: 'Colossus', d: 'A giant joins your army' },
};
const rewardChoices = l => l === 2 ? ['workshop', 'explorer'] : l === 3 ? ['walls', 'gold'] : l === 4 ? ['growth', 'borders'] : ['garden', 'colossus'];

/* ---------- helpers ---------- */
let events = [];
const emit = (k, o) => events.push(Object.assign({ k }, o));
const drain = () => { const e = events; events = []; return e; };

function rnd(s) { // mulberry32, seed kept in the state
  let t = s.seed = (s.seed + 0x6D2B79F5) | 0;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}
const pick = (s, a) => a[Math.floor(rnd(s) * a.length)];
const inb = (s, x, y) => x >= 0 && y >= 0 && x < s.n && y < s.n;
const ix = (s, x, y) => y * s.n + x;
const at = (s, x, y) => inb(s, x, y) ? s.map[y * s.n + x] : null;
const dist = (a, b) => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y));
function around(s, x, y, r) {
  const o = [];
  for (let j = y - r; j <= y + r; j++) for (let i = x - r; i <= x + r; i++)
    if ((i !== x || j !== y) && inb(s, i, j)) o.push(s.map[j * s.n + i]);
  return o;
}
const isWater = t => t.t === 'deep' || t.t === 'shore';
const has = (s, p, tech) => !tech || s.players[p].tech.includes(tech);
const unitAt = (s, x, y) => s.units.find(u => u.x === x && u.y === y);
const cityAt = (s, x, y) => s.cities.find(c => c.x === x && c.y === y);
const cityById = (s, id) => s.cities.find(c => c.id === id);
const citiesOf = (s, p) => s.cities.filter(c => c.o === p);
const unitsOf = (s, p) => s.units.filter(u => u.o === p);
const ownerOf = (s, t) => t.c == null ? -1 : cityById(s, t.c).o;
const pkey = (a, b) => a < b ? a + '-' + b : b + '-' + a;
const atPeace = (s, a, b) => a !== b && !!s.treaty[pkey(a, b)];
const hostile = (s, a, b) => a !== b && !s.treaty[pkey(a, b)];
const met = (s, a, b) => !!s.met[pkey(a, b)];
const knows = (s, p, x, y) => s.players[p].seen[ix(s, x, y)] === 1;

function stats(s, u) {
  const b = UNITS[u.k], t = at(s, u.x, u.y);
  if (!isWater(t)) return b;
  return BOATS[has(s, u.o, 'navigation') ? 2 : has(s, u.o, 'sailing') ? 1 : 0];
}

/* ---------- map ---------- */
function newGame(o) {
  const n = o.size || 14, np = (o.rivals || 2) + 1;
  const s = { v: 1, seed: (o.seed == null ? Math.random() * 2 ** 31 : o.seed) | 0, n, kind: o.kind || 'continent', mode: o.mode || 'score',
    limit: 30, diff: o.diff == null ? 1 : o.diff, turn: 1, cur: 0, nid: 1, map: [], cities: [], units: [], players: [], treaty: {}, met: {}, asked: {}, offers: [], wonders: {}, over: null };
  // tribes: human first, rivals shuffled from the rest
  const rest = [0, 1, 2, 3].filter(i => i !== (o.tribe || 0));
  for (let i = rest.length - 1; i > 0; i--) { const j = Math.floor(rnd(s) * (i + 1)); [rest[i], rest[j]] = [rest[j], rest[i]]; }
  const tribes = [o.tribe || 0, ...rest].slice(0, np);
  const q = [[.22, .22], [.78, .78], [.78, .22], [.22, .78]];
  const spin = Math.floor(rnd(s) * 4);
  const caps = tribes.map((_, i) => {
    let [a, b] = q[i];
    for (let k = 0; k < spin; k++) [a, b] = [1 - b, a];
    const j = () => Math.floor(rnd(s) * 3) - 1;
    const f = v => Math.min(n - 3, Math.max(2, Math.round(v * (n - 1)) + j()));
    return { x: f(a), y: f(b) };
  });
  // land and water by smoothing random noise
  const isles = s.kind === 'isles', pLand = isles ? .47 : .6;
  let g = Array.from({ length: n * n }, () => rnd(s) < pLand ? 1 : 0);
  for (let k = 0; k < 2; k++) g = g.map((v, i) => {
    const x = i % n, y = (i / n) | 0; let c = v * 1.5, m = 1.5;
    for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) if ((dx || dy) && inb(s, x + dx, y + dy)) { c += g[(y + dy) * n + x + dx]; m++; }
    return c / m > .5 ? 1 : 0;
  });
  for (const c of caps) for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) if (!dx || !dy || !isles) g[(c.y + dy) * n + c.x + dx] = 1;
  if (!isles) for (let i = 1; i < caps.length; i++) { // guarantee a land route between capitals
    let { x, y } = caps[0]; const e = caps[i];
    while (x !== e.x || y !== e.y) {
      if (x !== e.x && (y === e.y || rnd(s) < .5)) x += Math.sign(e.x - x); else y += Math.sign(e.y - y);
      g[y * n + x] = 1;
    }
  }
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let t;
    if (g[y * n + x]) { const r = rnd(s); t = r < .3 ? 'forest' : r < .44 ? 'mountain' : 'field'; }
    else { t = 'deep'; for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) if (inb(s, x + dx, y + dy) && g[(y + dy) * n + x + dx]) t = 'shore'; }
    let bio = 0, bd = 1e9;
    caps.forEach((c, i) => { const d = Math.hypot(c.x - x, c.y - y) + rnd(s) * 1.4; if (d < bd) { bd = d; bio = tribes[i]; } });
    s.map.push({ x, y, t, bio, r: null, b: null, road: 0, c: null, village: 0, ruin: 0 });
  }
  // a pass through the mountains, so nobody needs Climbing to leave home
  for (const c of caps) { at(s, c.x, c.y).t = 'field'; const l = around(s, c.x, c.y, 1).filter(t => t.t === 'mountain'); l.slice(2).forEach(t => t.t = 'field'); }
  // villages
  const spots = caps.map(c => ({ x: c.x, y: c.y }));
  const cand = s.map.filter(t => !isWater(t) && t.x > 0 && t.y > 0 && t.x < n - 1 && t.y < n - 1);
  for (let i = cand.length - 1; i > 0; i--) { const j = Math.floor(rnd(s) * (i + 1)); [cand[i], cand[j]] = [cand[j], cand[i]]; }
  for (const t of cand) if (spots.every(p => dist(p, t) >= 3)) { t.village = 1; t.t = 'field'; spots.push({ x: t.x, y: t.y }); }
  // resources near settlements
  for (const t of s.map) {
    if (spots.some(p => p.x === t.x && p.y === t.y)) continue;
    const d = Math.min(...spots.map(p => dist(p, t))), k = d === 1 ? 1 : d === 2 ? .4 : 0, r = rnd(s);
    if (t.t === 'field') t.r = r < .28 * k ? 'fruit' : r < .56 * k ? 'crop' : null;
    if (t.t === 'forest' && r < .5 * k) t.r = 'game';
    if (t.t === 'mountain' && r < .55 * k) t.r = 'ore';
    if (t.t === 'shore' && r < .5 * k) t.r = 'fish';
    if (isWater(t) && !t.r && rnd(s) < .05) t.r = 'pearl';
  }
  // ruins
  const far = s.map.filter(t => !isWater(t) && !t.village && !t.r && caps.every(c => dist(c, t) > 2));
  for (let i = 0; i < Math.round(n * n / 45) && far.length; i++) far.splice(Math.floor(rnd(s) * far.length), 1)[0].ruin = 1;
  // players
  tribes.forEach((tr, i) => {
    s.players.push({ tribe: tr, ai: i > 0 || !!o.allAI, gold: 6, tech: [TRIBES[tr].tech], seen: new Array(n * n).fill(0), dead: 0, garden: 0, kills: 0, names: 0, plan: null });
  });
  caps.forEach((c, i) => {
    // every capital can grow at once with its starting technology
    const want = { sol: ['field', 'fruit'], fjo: ['shore', 'fish'], ver: ['forest', 'game'], kar: ['field', 'crop'] }[TRIBES[tribes[i]].id];
    const ring = around(s, c.x, c.y, 1).filter(t => !t.ruin);
    let have = ring.filter(t => t.r === want[1]).length;
    for (const t of ring) if (have < 2 && t.r !== want[1]) { t.t = want[0]; t.r = want[1]; have++; }
    const city = found(s, i, c.x, c.y); city.cap = 1;
    s.units.push(mkUnit(s, TRIBES[tribes[i]].tech === 'riding' ? 'rider' : 'warrior', i, c.x, c.y, city.id));
  });
  for (const t of s.map) if (t.t === 'deep' || t.t === 'shore') t.t = around(s, t.x, t.y, 1).some(q => !isWater(q)) ? 'shore' : 'deep';
  for (const t of s.map) if (t.t === 'deep' && t.r === 'fish') t.r = null;
  meet(s); beginTurn(s, true); drain();
  return s;
}
function found(s, p, x, y) {
  const T = TRIBES[s.players[p].tribe], k = s.players[p].names++;
  const c = { id: s.nid++, x, y, o: p, name: T.cities[k % 10] + (k > 9 ? ' II' : ''), lvl: 1, pop: 0, walls: 0, shop: 0, cap: 0, rad: 1, conn: 0, up: [] };
  s.cities.push(c); const t = at(s, x, y); t.village = 0; t.r = null; t.c = c.id; claim(s, c); reveal(s, p, x, y, 2);
  return c;
}
function claim(s, c) { for (const t of around(s, c.x, c.y, c.rad)) if (t.c == null) t.c = c.id; }
function mkUnit(s, k, o, x, y, home) { return { id: s.nid++, k, o, x, y, hp: UNITS[k].hp, max: UNITS[k].hp, kills: 0, vet: 0, moved: 0, hit: 0, home }; }
function reveal(s, p, x, y, r) {
  const seen = s.players[p].seen; let c = 0;
  for (const t of [at(s, x, y), ...around(s, x, y, r)]) { const i = ix(s, t.x, t.y); if (!seen[i]) { seen[i] = 1; c++; } }
  return c;
}
function meet(s) {
  for (const o of [...s.units, ...s.cities]) for (let p = 0; p < s.players.length; p++)
    if (p !== o.o && knows(s, p, o.x, o.y) && !met(s, p, o.o)) { s.met[pkey(p, o.o)] = 1; emit('met', { a: p, b: o.o }); }
}

/* ---------- economy ---------- */
function cityIncome(s, c) {
  const u = unitAt(s, c.x, c.y);
  if (u && hostile(s, u.o, c.o)) return 0;
  return c.lvl + c.cap + c.shop + (has(s, c.o, 'trade') ? 1 : 0);
}
function income(s, p) {
  const P = s.players[p];
  let v = citiesOf(s, p).reduce((a, c) => a + cityIncome(s, c), 0) + (s.wonders.temple && s.wonders.temple.o === p ? 4 : 0);
  if (P.ai) v = s.diff === 0 ? Math.ceil(v * .7) : s.diff === 2 ? Math.ceil(v * 1.4) : v;
  return v;
}
function techCost(s, p, k) {
  const c = TECH[k].t * Math.max(1, citiesOf(s, p).length) + 4;
  return has(s, p, 'philosophy') ? Math.ceil(c * .75) : c;
}
const techOpen = (s, p, k) => !has(s, p, k) && (!TECH[k].req || has(s, p, TECH[k].req));
function research(s, p, k, free) {
  const c = free ? 0 : techCost(s, p, k);
  if (!techOpen(s, p, k) || s.players[p].gold < c) return false;
  s.players[p].gold -= c; s.players[p].tech.push(k); emit('tech', { p, tech: k }); return true;
}
function addPop(s, c, v) {
  c.pop += v;
  while (c.pop >= c.lvl + 1) { c.pop -= c.lvl + 1; c.lvl++; c.up.push(c.lvl); emit('level', { city: c.id, p: c.o, x: c.x, y: c.y, lvl: c.lvl }); }
}
function chooseReward(s, c, r) {
  if (!c.up.length || !rewardChoices(c.up[0]).includes(r)) return false;
  c.up.shift(); const P = s.players[c.o];
  if (r === 'workshop') c.shop++;
  if (r === 'walls') c.walls = 1;
  if (r === 'gold') P.gold += 6;
  if (r === 'growth') addPop(s, c, 3);
  if (r === 'borders') { c.rad++; claim(s, c); reveal(s, c.o, c.x, c.y, c.rad + 1); }
  if (r === 'garden') P.garden++;
  if (r === 'explorer') {
    let x = c.x, y = c.y;
    for (let i = 0; i < 14; i++) {
      const o = around(s, x, y, 1).filter(t => t.t !== 'deep' && t.t !== 'mountain');
      if (!o.length) break;
      const nw = t => around(s, t.x, t.y, 1).filter(q => !knows(s, c.o, q.x, q.y)).length;
      const best = Math.max(...o.map(nw)), t = pick(s, o.filter(t => nw(t) === best)); x = t.x; y = t.y; reveal(s, c.o, x, y, 1);
    }
  }
  if (r === 'colossus') {
    const free = [at(s, c.x, c.y), ...around(s, c.x, c.y, 1).filter(t => !isWater(t) && t.t !== 'mountain')].find(t => !unitAt(s, t.x, t.y));
    if (free) { const u = mkUnit(s, 'colossus', c.o, free.x, free.y, null); u.moved = u.hit = 1; s.units.push(u); } else P.gold += 10;
  }
  meet(s); return true;
}
function worksAt(s, p, x, y) { // everything a player could do on this tile, with why not
  const t = at(s, x, y), out = [];
  if (!t || !knows(s, p, x, y) || cityAt(s, x, y) || t.village) return out;
  const mine = ownerOf(s, t) === p, u = unitAt(s, x, y), siege = u && hostile(s, u.o, p);
  const add = (k, W, cost, pop) => out.push({ k, n: W.n, cost, pop, tech: W.tech, ok: !siege && has(s, p, W.tech) && s.players[p].gold >= cost, locked: !has(s, p, W.tech) });
  if (mine && !t.ruin) for (const k in WORKS) {
    const W = WORKS[k]; if (k === 'road') continue;
    if (W.res && (t.r !== W.res || t.b)) continue;
    if (W.res === 'ore' && !has(s, p, 'climbing')) continue;
    if (W.ter && (t.t !== W.ter || t.b || (t.r && k !== 'hut' && k !== 'clear'))) continue;
    if (W.near) {
      if (s.map.some(q => q.c === t.c && q.b === W.b)) continue;
      const near = around(s, x, y, 1).filter(q => q.b === W.near && ownerOf(s, q) === p).length;
      if (near) add(k, W, W.cost, near * W.each);
      continue;
    }
    add(k, W, W.cost, W.pop || 0);
  }
  if (!isWater(t) && !t.road && (mine || t.c == null) && (t.t !== 'mountain' || has(s, p, 'climbing')) && has(s, p, 'roads')) add('road', WORKS.road, 2, 0);
  if (mine && t.t === 'field' && !t.b && !t.r && !t.ruin) for (const k in WONDERS) if (!s.wonders[k] && has(s, p, WONDERS[k].tech)) add('w:' + k, WONDERS[k], WONDER_COST, WONDER_POP);
  return out;
}
function doWork(s, p, x, y, k) {
  const w = worksAt(s, p, x, y).find(w => w.k === k); if (!w || !w.ok) return false;
  const t = at(s, x, y), P = s.players[p], c = t.c == null ? null : cityById(s, t.c);
  P.gold -= w.cost;
  emit('work', { p, x, y, what: k });
  if (k === 'road') { t.road = 1; links(s, p); return true; }
  if (k.startsWith('w:')) {
    const id = k.slice(2); t.b = id; s.wonders[id] = { o: p, x, y };
    emit('wonder', { p, w: id });
    if (id === 'library') { const o = Object.keys(TECH).filter(q => techOpen(s, p, q)).sort((a, b) => TECH[b].t - TECH[a].t); if (o.length) research(s, p, o[0], true); }
    if (id === 'bastion') citiesOf(s, p).forEach(c => c.walls = 1);
    if (id === 'lighthouse') { P.seen.fill(1); meet(s); }
    addPop(s, c, WONDER_POP); return true;
  }
  const W = WORKS[k];
  if (W.res) t.r = null;
  if (W.b) { t.b = W.b; if (t.t === 'forest') t.r = null; }
  if (k === 'clear') { t.t = 'field'; t.r = null; P.gold += W.gold; }
  if (w.pop) addPop(s, c, w.pop);
  for (const q of around(s, x, y, 1)) for (const m of ['mill', 'sawmill', 'forge']) // boosters keep growing
    if (q.b === m && WORKS[m].near === W.b && ownerOf(s, q) === p) addPop(s, cityById(s, q.c), WORKS[m].each);
  return true;
}
function links(s, p) { // cities joined to the capital by road
  const cs = citiesOf(s, p), root = cs.find(c => c.cap) || cs[0]; if (!root) return;
  const seen = new Set([ix(s, root.x, root.y)]), q = [root];
  while (q.length) { const c = q.pop(); for (const t of around(s, c.x, c.y, 1)) { const i = ix(s, t.x, t.y), o = ownerOf(s, t); if (!seen.has(i) && (o === p || o === -1) && (t.road || cityAt(s, t.x, t.y))) { seen.add(i); q.push(t); } } }
  for (const c of cs) if (c !== root && !c.conn && seen.has(ix(s, c.x, c.y))) { c.conn = 1; addPop(s, c, 1); addPop(s, root, 1); emit('link', { p, city: c.id }); }
}
const slots = (s, c) => c.lvl + 1 - s.units.filter(u => u.home === c.id).length;
function trainable(s, c) {
  const P = s.players[c.o], busy = !!unitAt(s, c.x, c.y), full = slots(s, c) <= 0;
  return Object.keys(UNITS).filter(k => !UNITS[k].special).map(k => ({ k, n: UNITS[k].n, cost: UNITS[k].cost, locked: !has(s, c.o, UNITS[k].tech), tech: UNITS[k].tech, why: busy ? 'A unit is standing in the city' : full ? 'The city supports no more units' : '', ok: has(s, c.o, UNITS[k].tech) && !busy && !full && P.gold >= UNITS[k].cost }));
}
function train(s, c, k) {
  const o = trainable(s, c).find(t => t.k === k); if (!o || !o.ok) return false;
  s.players[c.o].gold -= o.cost; const u = mkUnit(s, k, c.o, c.x, c.y, c.id); u.moved = u.hit = 1; s.units.push(u);
  emit('train', { p: c.o, x: c.x, y: c.y, unit: k }); return true;
}

/* ---------- movement ---------- */
const canMove = (s, u) => !u.moved && (!u.hit || !!stats(s, u).escape);
const canHit = (s, u) => !u.hit && (!u.moved || !!stats(s, u).dash);
function enterable(s, u, from, to) {
  if (!knows(s, u.o, to.x, to.y)) return false;
  if (to.t === 'mountain' && !has(s, u.o, 'climbing')) return false;
  if (to.t === 'deep' && !has(s, u.o, 'sailing')) return false;
  if (isWater(to) && !isWater(from) && !(to.b === 'port' && ownerOf(s, to) === u.o)) return false;
  const c = cityAt(s, to.x, to.y);
  return !(c && atPeace(s, u.o, c.o));
}
function reach(s, u) { // Map index -> previous index, for tiles the unit can stop on this turn
  const out = new Map(); if (!canMove(s, u)) return out;
  const occ = new Map(s.units.map(v => [ix(s, v.x, v.y), v]));
  const zone = t => around(s, t.x, t.y, 1).some(q => { const v = occ.get(ix(s, q.x, q.y)); return v && hostile(s, v.o, u.o); });
  const start = ix(s, u.x, u.y), left = new Map([[start, stats(s, u).mv]]), prev = new Map(), q = [start];
  while (q.length) {
    q.sort((a, b) => left.get(a) - left.get(b)); const i = q.pop(), f = s.map[i], m = left.get(i); if (m <= 0) continue;
    for (const t of around(s, f.x, f.y, 1)) {
      const j = ix(s, t.x, t.y), v = occ.get(j);
      if (j === start || !enterable(s, u, f, t) || (v && v.o !== u.o)) continue;
      const road = (f.road || cityAt(s, f.x, f.y)) && (t.road || cityAt(s, t.x, t.y));
      let r = m - (road ? .5 : 1);
      if ((!road && (t.t === 'forest' || t.t === 'mountain')) || isWater(t) !== isWater(f) || zone(t)) r = 0;
      if (r < 0) r = 0;
      if (!left.has(j) || left.get(j) < r) { left.set(j, r); prev.set(j, i); q.push(j); }
    }
  }
  for (const [j, i] of prev) if (!occ.has(j)) out.set(j, i);
  out.prev = prev; return out;
}
function pathTo(s, u, r, j) { const p = [j], st = ix(s, u.x, u.y); while (p[0] !== st) { p.unshift(r.prev.get(p[0])); if (p.length > 99) break; } return p; }
function move(s, u, x, y) {
  const r = reach(s, u), j = ix(s, x, y); if (!r.has(j)) return false;
  const path = pathTo(s, u, r, j);
  emit('move', { id: u.id, o: u.o, path });
  u.x = x; u.y = y; u.moved = 1; arrive(s, u, path); return true;
}
function arrive(s, u, path) {
  for (const i of path || [ix(s, u.x, u.y)]) { const t = s.map[i]; reveal(s, u.o, t.x, t.y, t.t === 'mountain' ? 2 : 1); }
  const t = at(s, u.x, u.y), P = s.players[u.o];
  if (t.ruin) {
    t.ruin = 0; const o = Object.keys(TECH).filter(k => techOpen(s, u.o, k)), c = citiesOf(s, u.o)[0], r = Math.floor(rnd(s) * 4); let msg;
    if (r === 0 && o.length) { const k = pick(s, o); research(s, u.o, k, true); msg = 'Old tablets teach you ' + TECH[k].n; }
    else if (r === 1 && c) { addPop(s, c, 2); msg = 'Survivors settle in ' + c.name + ', adding 2 population'; }
    else if (r === 2) { reveal(s, u.o, u.x, u.y, 4); msg = 'A forgotten map reveals the land around'; }
    else { P.gold += 8; msg = 'A buried hoard holds 8 gold'; }
    emit('ruin', { p: u.o, x: u.x, y: u.y, msg });
  }
  if (t.r === 'pearl' && has(s, u.o, 'pearling')) { t.r = null; P.gold += 8; emit('ruin', { p: u.o, x: u.x, y: u.y, msg: 'Pearls worth 8 gold' }); }
  meet(s);
}
function canCapture(s, u) {
  if (u.moved || u.hit) return false;
  const t = at(s, u.x, u.y), c = cityAt(s, u.x, u.y);
  return !!t.village || !!(c && hostile(s, c.o, u.o));
}
function capture(s, u) {
  if (!canCapture(s, u)) return false;
  const c0 = cityAt(s, u.x, u.y); let c = c0, old = -1;
  if (!c) c = found(s, u.o, u.x, u.y);
  else { old = c.o; c.o = u.o; c.up = []; c.conn = 0; for (const v of s.units) if (v.home === c.id) v.home = null; reveal(s, u.o, c.x, c.y, 2); }
  u.home = c.id; u.moved = u.hit = 1; links(s, u.o);
  emit('capture', { p: u.o, from: old, city: c.id, name: c.name, x: c.x, y: c.y });
  if (old >= 0 && !citiesOf(s, old).length) fall(s, old, u.o);
  meet(s); return true;
}
function fall(s, p, by) {
  s.players[p].dead = 1; s.units = s.units.filter(u => u.o !== p);
  for (const k in s.treaty) if (k.split('-').includes(String(p))) delete s.treaty[k];
  s.offers = s.offers.filter(o => o !== p);
  emit('fall', { p, by });
  const alive = s.players.map((q, i) => i).filter(i => !s.players[i].dead);
  if (alive.length === 1) finish(s, alive[0], 'conquest');
  else if (!s.players[p].ai) finish(s, by, 'defeat');
}
function finish(s, win, why) { if (!s.over) { s.over = { win, why }; emit('over', {}); } }

/* ---------- combat ---------- */
function defBonus(s, u) {
  const t = at(s, u.x, u.y), c = cityAt(s, u.x, u.y);
  if (c && c.o === u.o) return c.walls ? 3 : 1.5;
  if (t.t === 'forest' && has(s, u.o, 'archery')) return 1.5;
  if (t.t === 'mountain' && has(s, u.o, 'climbing')) return 1.5;
  return 1;
}
function predict(s, u, v, fx, fy) {
  const p = fx == null ? u : { x: fx, y: fy };
  const a = fx == null ? stats(s, u) : stats(s, Object.assign({}, u, p)), d = stats(s, v);
  const af = a.atk * u.hp / u.max, df = d.def * v.hp / v.max * defBonus(s, v), tot = af + df || 1;
  const dmg = Math.max(1, Math.min(v.hp, Math.round(af / tot * a.atk * 4.5))), kill = dmg >= v.hp;
  const ret = !kill && dist(p, v) <= d.rg ? Math.min(u.hp, Math.round(df / tot * d.def * 4.5)) : 0;
  return { dmg, kill, ret, dies: ret >= u.hp };
}
function targets(s, u) {
  if (!canHit(s, u)) return [];
  const r = stats(s, u).rg;
  return s.units.filter(v => hostile(s, v.o, u.o) && dist(u, v) <= r && knows(s, u.o, v.x, v.y));
}
function attack(s, u, v) {
  if (!targets(s, u).includes(v)) return false;
  const a = stats(s, u), r = predict(s, u, v);
  v.hp -= r.dmg; u.hp -= r.ret; u.hit = 1; u.moved = a.escape ? 0 : 1;
  emit('hit', { id: u.id, o: u.o, vo: v.o, fx: u.x, fy: u.y, x: v.x, y: v.y, dmg: r.dmg, ret: r.ret, kill: r.kill, dies: r.dies, rg: a.rg, uk: v.k });
  const die = w => { s.units = s.units.filter(q => q !== w); };
  if (r.kill) {
    die(v); u.kills++; s.players[u.o].kills++;
    if (u.kills >= 3 && !u.vet) { u.vet = 1; u.max += 5; u.hp = u.max; emit('vet', { p: u.o, x: u.x, y: u.y, unit: u.k }); }
    const from = at(s, u.x, u.y), to = at(s, v.x, v.y);
    if (a.rg === 1 && isWater(from) === isWater(to) && enterable(s, u, from, to)) {
      emit('move', { id: u.id, o: u.o, path: [ix(s, u.x, u.y), ix(s, to.x, to.y)] }); u.x = to.x; u.y = to.y; arrive(s, u);
    }
    if (a.persist) u.hit = 0;
  } else if (r.dies) { die(u); v.kills++; s.players[v.o].kills++; }
  return true;
}

/* ---------- diplomacy ---------- */
const power = (s, p) => unitsOf(s, p).reduce((a, u) => a + UNITS[u.k].cost * (.4 + .6 * u.hp / u.max), 0) + citiesOf(s, p).length * 2;
const living = s => s.players.filter(p => !p.dead).length;
function wantsPeace(s, a, b) {
  if (living(s) <= 2 && s.mode === 'conquest') return false;
  const rivals = s.players.filter((q, i) => i !== a && i !== b && !q.dead && met(s, a, i) && hostile(s, a, i)).length;
  return power(s, b) * (1 + .35 * rivals) >= power(s, a) * .95;
}
function propose(s, a, b) { // returns 'yes' | 'no' | 'wait'
  const k = pkey(a, b);
  if (!met(s, a, b) || s.players[b].dead || s.treaty[k]) return 'no';
  if (s.asked[k] && s.turn - s.asked[k] < 3) return 'wait';
  s.asked[k] = s.turn;
  if (!wantsPeace(s, b, a)) return 'no';
  sign(s, a, b); return 'yes';
}
function sign(s, a, b) { s.treaty[pkey(a, b)] = { since: s.turn, end: null }; s.offers = s.offers.filter(o => o !== a && o !== b); emit('peace', { a, b }); }
function denounce(s, a, b) { const t = s.treaty[pkey(a, b)]; if (t && t.end == null) { t.end = a; s.asked[pkey(a, b)] = s.turn; emit('denounce', { a, b }); return true; } return false; }

/* ---------- turns and score ---------- */
function score(s, p) {
  const P = s.players[p]; if (P.dead) return 0;
  const own = s.map.filter(t => ownerOf(s, t) === p).length;
  return P.seen.reduce((a, b) => a + b, 0) * 5 + own * 20 + citiesOf(s, p).reduce((a, c) => a + 100 + 50 * (c.lvl - 1), 0)
    + unitsOf(s, p).reduce((a, u) => a + UNITS[u.k].cost * 5, 0) + P.tech.reduce((a, k) => a + 100 * TECH[k].t, 0)
    + Object.values(s.wonders).filter(w => w.o === p).length * 400 + P.garden * 250;
}
function beginTurn(s, first) {
  const p = s.cur, P = s.players[p];
  for (const k in s.treaty) if (s.treaty[k].end === p) { delete s.treaty[k]; const [a, b] = k.split('-').map(Number); emit('war', { a: p, b: a === p ? b : a }); }
  if (!first) P.gold += income(s, p);
  for (const u of unitsOf(s, p)) u.moved = u.hit = 0;
  P.plan = { done: [], claim: {}, skip: P.ai && s.diff === 0 && rnd(s) < .3 };
}
function endTurn(s) {
  if (s.over) return;
  const p = s.cur;
  for (const u of unitsOf(s, p)) if (!u.moved && !u.hit && u.hp < u.max) { // idle units rest
    const h = (ownerOf(s, at(s, u.x, u.y)) === p ? 4 : 2) * (has(s, p, 'medicine') ? 2 : 1);
    u.hp = Math.min(u.max, u.hp + h);
  }
  for (const c of citiesOf(s, p)) while (c.up.length) chooseReward(s, c, rewardChoices(c.up[0])[0]);
  do {
    s.cur++;
    if (s.cur >= s.players.length) {
      s.cur = 0; s.turn++;
      if (s.mode === 'score' && s.turn > s.limit) {
        s.turn = s.limit; const r = s.players.map((_, i) => i).sort((a, b) => score(s, b) - score(s, a)); finish(s, r[0], 'score'); return;
      }
    }
  } while (s.players[s.cur].dead);
  beginTurn(s);
}

/* ---------- AI: aiStep performs one action and returns true, or false when the turn is finished ---------- */
function aiStep(s) {
  const p = s.cur, P = s.players[p], plan = P.plan; if (s.over || P.dead) return false;
  const cs = citiesOf(s, p);
  for (const c of cs) if (c.up.length) {
    const near = s.units.some(u => hostile(s, u.o, p) && dist(u, c) <= 3), l = c.up[0];
    chooseReward(s, c, l === 2 ? 'workshop' : l === 3 ? (near || rnd(s) < .4 ? 'walls' : 'gold') : l === 4 ? (rnd(s) < .5 ? 'growth' : 'borders') : (rnd(s) < .65 || s.mode === 'conquest' ? 'colossus' : 'garden'));
    return true;
  }
  for (const u of unitsOf(s, p)) if (canCapture(s, u)) { capture(s, u); plan.done.push(u.id); return true; }
  const order = unitsOf(s, p).filter(u => !plan.done.includes(u.id)).sort((a, b) => UNITS[b.k].rg - UNITS[a.k].rg);
  for (const u of order) { if (aiUnit(s, u, plan)) return true; plan.done.push(u.id); }
  if (!plan.skip && aiSpend(s, p, plan)) return true;
  if (!plan.dip) {
    plan.dip = 1;
    for (let q = 0; q < s.players.length; q++) if (q !== p && !s.players[q].dead && met(s, p, q)) {
      const t = s.treaty[pkey(p, q)], hum = !s.players[q].ai;
      if (t) { if (t.end == null && s.turn - t.since > 9 && power(s, p) > 1.5 * power(s, q) && rnd(s) < .15) denounce(s, p, q); }
      else if (wantsPeace(s, p, q) && s.turn > 4 && rnd(s) < .14 && !(s.asked[pkey(p, q)] && s.turn - s.asked[pkey(p, q)] < 5)) {
        if (hum) { if (!s.offers.includes(p)) s.offers.push(p); s.asked[pkey(p, q)] = s.turn; } else propose(s, p, q);
      }
    }
  }
  return false;
}
function aiUnit(s, u, plan) {
  const p = u.o, B = UNITS[u.k], here = cityAt(s, u.x, u.y), tile = at(s, u.x, u.y);
  const foes = s.units.filter(v => hostile(s, v.o, p) && knows(s, p, v.x, v.y));
  const holds = (tile.village || (here && hostile(s, here.o, p))) && !u.hit; // about to capture
  const guard = here && here.o === p && foes.some(v => dist(v, u) <= 3);
  const r = canMove(s, u) && !holds && !guard ? reach(s, u) : new Map();
  let best = null;
  const value = (v, f, x, y) => {
    const vc = UNITS[v.k].cost, c = cityAt(s, v.x, v.y);
    return f.dmg * vc / v.max + (f.kill ? vc + 2 : 0) - f.ret * B.cost / u.max - (f.dies ? B.cost + 2 : 0) + (c && f.kill ? 5 : 0) + (ownerOf(s, at(s, v.x, v.y)) === p ? 1.5 : 0)
      - (B.rg > 1 ? foes.filter(w => dist(w, { x, y }) <= 1).length * .5 : 0);
  };
  if (canHit(s, u)) for (const v of foes) {
    if (dist(u, v) <= stats(s, u).rg) { const w = value(v, predict(s, u, v), u.x, u.y) + .2; if (!best || w > best.w) best = { w, v }; }
    if (B.dash) for (const j of r.keys()) {
      const t = s.map[j], g = stats(s, { k: u.k, o: p, x: t.x, y: t.y }).rg;
      if (dist(t, v) <= g) { const w = value(v, predict(s, u, v, t.x, t.y), t.x, t.y); if (!best || w > best.w) best = { w, v, to: t }; }
    }
  }
  if (best && best.w > .2) { if (best.to) move(s, u, best.to.x, best.to.y); return attack(s, u, best.v) || !!best.to; }
  if (!r.size) return false;
  if (u.hp < u.max * .45 && ownerOf(s, tile) === p) return false; // rest at home
  // long-range plan: walk towards the most valuable place we can reach over several turns
  const st = ix(s, u.x, u.y), D = new Map([[st, 0]]), prev = new Map(), q = [st], mv = stats(s, u).mv;
  const occ = new Map(s.units.map(v => [ix(s, v.x, v.y), v]));
  while (q.length) {
    let k = 0; for (let i = 1; i < q.length; i++) if (D.get(q[i]) < D.get(q[k])) k = i;
    const i = q.splice(k, 1)[0], f = s.map[i];
    for (const t of around(s, f.x, f.y, 1)) {
      const j = ix(s, t.x, t.y); if (!enterable(s, u, f, t)) continue;
      const v = occ.get(j), c = D.get(i) + (t.t === 'forest' || t.t === 'mountain' || isWater(t) !== isWater(f) ? 1 : 1 / mv) + (v ? (v.o === p ? .6 : 1.5) : 0);
      if (!D.has(j) || c < D.get(j) - 1e-9) { if (!D.has(j)) q.push(j); D.set(j, c); prev.set(j, i); }
    }
  }
  let goal = null; const hurt = u.hp < u.max * .45;
  for (const [j, d] of D) {
    if (j === st) continue;
    const t = s.map[j], c = cityAt(s, t.x, t.y), v = occ.get(j); let w = 0;
    if (hurt) { if (c && c.o === p && !v) w = 10; }
    else {
      if (t.village) w = v && v.o === p ? 0 : 14;
      else if (c && hostile(s, c.o, p)) w = v && v.o === p ? 0 : 12 + (c.cap ? 2 : 0) + Math.min(5, unitsOf(s, p).length * .4);
      else if (c && c.o === p && !v && foes.some(e => dist(e, c) <= 3)) w = 13;
      else if (t.ruin) w = 10;
      else if (v && hostile(s, v.o, p) && ownerOf(s, t) === p) w = 11;
      else if (t.r === 'pearl' && has(s, p, 'pearling')) w = 6;
      else if (around(s, t.x, t.y, 1).some(e => !knows(s, p, e.x, e.y))) w = 5;
    }
    if (!w) continue;
    w -= d * 1.5 + (plan.claim[j] || 0) * 5;
    if (!goal || w > goal.w) goal = { w, j };
  }
  if (!goal) return false;
  plan.claim[goal.j] = (plan.claim[goal.j] || 0) + 1;
  let j = goal.j; while (j != null && !r.has(j)) j = prev.get(j);
  if (j == null || j === st) return false;
  return move(s, u, s.map[j].x, s.map[j].y);
}
function aiSpend(s, p, plan) {
  const P = s.players[p], cs = citiesOf(s, p), foes = s.units.filter(v => hostile(s, v.o, p) && knows(s, p, v.x, v.y));
  const best = (c, def) => trainable(s, c).filter(t => t.ok).map(t => { const U = UNITS[t.k]; return { k: t.k, w: (def ? U.def * 2 + U.hp / 5 + U.atk : U.atk * 2 + U.mv * 1.2 + U.def + U.rg) * (.8 + rnd(s) * .5) - U.cost * .25 }; }).sort((a, b) => b.w - a.w)[0];
  for (const c of cs) if (foes.some(v => dist(v, c) <= 2)) { const b = best(c, true); if (b) return train(s, c, b.k); }
  const isles = s.kind === 'isles', ports = s.map.filter(t => t.b === 'port' && ownerOf(s, t) === p).length;
  let g = null;
  for (const t of s.map) if (ownerOf(s, t) === p) for (const w of worksAt(s, p, t.x, t.y)) {
    if (!w.ok || w.k === 'clear' || w.k === 'road') continue;
    let v = w.pop / w.cost; const c = cityById(s, t.c);
    if (w.k.startsWith('w:')) v = .6;
    if (w.k === 'port') v = ports < (isles ? 3 : 1) ? (isles ? .9 : .4) : .25;
    if (c.pop + w.pop >= c.lvl + 1) v += .25;
    if (!g || v > g.v) g = { v, t, k: w.k };
  }
  const n = unitsOf(s, p).length, want = Math.ceil(cs.length * 1.4 + s.turn / 9 + (foes.length ? 1 : 0));
  if (n < cs.length && n < 4) for (const c of cs) { const b = best(c); if (b) return train(s, c, b.k); }
  if (g && g.v >= .25) return doWork(s, p, g.t.x, g.t.y, g.k);
  if (n < want) for (const c of cs) { const b = best(c); if (b) return train(s, c, b.k); }
  // research what our own land can use
  const own = s.map.filter(t => ownerOf(s, t) === p), cnt = f => own.filter(f).length;
  const V = { foraging: cnt(t => t.r === 'fruit') * 2, hunting: 1 + cnt(t => t.r === 'game') * 2, farming: cnt(t => t.r === 'crop') * 3, climbing: 1.5 + cnt(t => t.r === 'ore') * 1.6 + cnt(t => t.t === 'mountain') * .4,
    mining: cnt(t => t.r === 'ore') * 3, fishing: cnt(t => t.r === 'fish') * 1.6 + (isles ? 7 : 0), forestry: cnt(t => t.t === 'forest' && !t.b), phalanx: 2, archery: 3, smithing: 6 + cnt(t => t.b === 'mine') * 2, engineering: 4 + cnt(t => t.b === 'hut'),
    riding: 4, roads: 2 + cs.length * .5, trade: 2 + cs.length * 2, chivalry: 5, medicine: 2.5, philosophy: 3, milling: cnt(t => t.b === 'farm') * 2, sailing: isles ? 7 : 1, navigation: isles ? 5 : 1, pearling: isles ? 2 : .5 };
  if (!plan.want) {
    const o = Object.keys(TECH).filter(k => techOpen(s, p, k)).map(k => ({ k, w: (V[k] + .5) * (.7 + rnd(s) * .6) / Math.sqrt(TECH[k].t) })).sort((a, b) => b.w - a.w)[0];
    plan.want = o ? o.k : '-';
  }
  if (plan.want !== '-' && P.gold >= techCost(s, p, plan.want)) { const k = plan.want; plan.want = null; return research(s, p, k); }
  if (P.gold > 14 || plan.want === '-') for (const c of cs) { const b = best(c); if (b) return train(s, c, b.k); }
  return false;
}

const api = { TRIBES, TECH, BRANCHES, UNITS, BOATS, WORKS, WONDERS, WONDER_COST, REWARDS, rewardChoices, newGame, drain, at, ix, around, dist, isWater, has, knows, unitAt, cityAt, cityById, citiesOf, unitsOf, ownerOf, stats, atPeace, hostile, met, income, cityIncome,
  techCost, techOpen, research, chooseReward, worksAt, doWork, slots, trainable, train, canMove, canHit, reach, move, canCapture, capture, targets, predict, attack, defBonus, power, propose, sign, denounce, score, endTurn, aiStep, mkUnit, addPop, reveal };
if (typeof module !== 'undefined' && module.exports) module.exports = api; else root.Tessera = api;
})(typeof self !== 'undefined' ? self : this);
