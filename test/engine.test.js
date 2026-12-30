const test = require('node:test'), assert = require('node:assert');
const E = require('../engine.js');

const flat = () => { // an empty field with two capitals, for exact rule checks
  const s = E.newGame({ seed: 5, rivals: 1, size: 11, tribe: 0 });
  for (const t of s.map) Object.assign(t, { t: 'field', r: null, village: 0, ruin: 0, b: null, road: 0 });
  s.players.forEach(p => { p.seen.fill(1); p.gold = 100; }); s.units = []; E.drain(); return s;
};
const put = (s, k, o, x, y) => { const u = E.mkUnit(s, k, o, x, y, null); s.units.push(u); return u; };
const free = s => s.map.find(t => t.x > 0 && t.x < 7 && t.y > 0 && t.y < 9 && [0, 1, 2, 3].every(i => [0, 1].every(j => !E.cityAt(s, t.x + i, t.y + j))));

test('equal warriors: attacker deals 5, takes 5', () => {
  const s = flat(), f = free(s), a = put(s, 'warrior', 0, f.x, f.y), b = put(s, 'warrior', 1, f.x + 1, f.y);
  assert.ok(E.attack(s, a, b)); assert.equal(b.hp, 5); assert.equal(a.hp, 5); assert.ok(!E.attack(s, a, b), 'one attack per turn');
});
test('ranged attackers take no reply from out of reach; melee kills advance', () => {
  const s = flat(), f = free(s), a = put(s, 'archer', 0, f.x, f.y), b = put(s, 'warrior', 1, f.x + 2, f.y);
  E.attack(s, a, b); assert.equal(a.hp, 10); assert.ok(b.hp < 10);
  const c = put(s, 'warrior', 0, f.x + 1, f.y); b.hp = 1; E.attack(s, c, b); assert.equal(c.x, f.x + 2);
});
test('riders retreat after attacking, warriors do not, knights chain kills', () => {
  const s = flat(), f = free(s), r = put(s, 'rider', 0, f.x, f.y), b = put(s, 'defender', 1, f.x + 1, f.y);
  E.attack(s, r, b); assert.ok(E.canMove(s, r));
  s.units = []; const w = put(s, 'warrior', 0, f.x, f.y); s.units.push(b); E.attack(s, w, b); assert.ok(!E.canMove(s, w));
  s.units = []; const k = put(s, 'knight', 0, f.x, f.y), v = put(s, 'warrior', 1, f.x + 1, f.y); v.hp = 1; E.attack(s, k, v); assert.ok(E.canHit(s, k));
});
test('zone of control stops movement beside an enemy', () => {
  const s = flat(), f = free(s), r = put(s, 'knight', 0, f.x, f.y);
  const wide = E.reach(s, r).size; put(s, 'warrior', 1, f.x + 2, f.y); assert.ok(E.reach(s, r).size < wide);
});
test('water needs a port, deep ocean needs Sailing, mountains need Climbing', () => {
  const s = flat(), f = free(s), u = put(s, 'warrior', 0, f.x, f.y), t = E.at(s, f.x + 1, f.y), j = E.ix(s, t.x, t.y);
  t.t = 'mountain'; assert.ok(!E.reach(s, u).has(j)); s.players[0].tech.push('climbing'); assert.ok(E.reach(s, u).has(j));
  t.t = 'shore'; assert.ok(!E.reach(s, u).has(j)); t.b = 'port'; t.c = E.citiesOf(s, 0)[0].id; assert.ok(E.reach(s, u).has(j));
  E.move(s, u, t.x, t.y); assert.equal(E.stats(s, u).n, 'Raft');
});
test('capturing takes a full turn on the tile, and taking the last city ends the game', () => {
  const s = flat(), c = E.citiesOf(s, 1)[0], n = E.around(s, c.x, c.y, 1)[0], u = put(s, 'warrior', 0, n.x, n.y);
  E.move(s, u, c.x, c.y); assert.ok(!E.capture(s, u)); u.moved = 0; assert.equal(E.cityIncome(s, c), 0);
  assert.ok(E.capture(s, u)); assert.equal(c.o, 0); assert.deepEqual(s.over, { win: 0, why: 'conquest' });
});
test('population raises level, then offers a reward', () => {
  const s = flat(), c = E.citiesOf(s, 0)[0]; E.addPop(s, c, 2); assert.equal(c.lvl, 2);
  const i = E.income(s, 0); E.chooseReward(s, c, 'workshop'); assert.equal(E.income(s, 0), i + 1); assert.ok(!E.chooseReward(s, c, 'workshop'));
});
test('works charge gold, need tech, and boosters count neighbours', () => {
  const s = flat(), c = E.citiesOf(s, 0)[0], [a, b] = E.around(s, c.x, c.y, 1);
  a.r = 'crop'; assert.ok(!E.doWork(s, 0, a.x, a.y, 'farm')); s.players[0].tech.push('farming', 'milling');
  assert.ok(E.doWork(s, 0, a.x, a.y, 'farm')); assert.equal(s.players[0].gold, 95);
  assert.equal(E.worksAt(s, 0, b.x, b.y).find(w => w.k === 'mill').pop, 1);
});
test('peace blocks attacks; breaking it takes until your next turn', () => {
  const s = flat(), f = free(s), a = put(s, 'warrior', 0, f.x, f.y), b = put(s, 'warrior', 1, f.x + 1, f.y);
  E.sign(s, 0, 1); assert.equal(E.targets(s, a).length, 0); E.denounce(s, 0, 1); assert.equal(E.targets(s, a).length, 0);
  E.endTurn(s); E.endTurn(s); assert.equal(E.targets(s, a).length, 1); void b;
});

test('whole AI games stay legal and finish', () => {
  const tally = { conquest: 0, score: 0, open: 0 }; let cities = 0, boats = 0, falls = 0, cnt = 0;
  for (const kind of ['continent', 'isles']) for (const mode of ['score', 'conquest']) for (const size of [11, 14, 18]) for (let seed = 1; seed <= 4; seed++) {
    const s = E.newGame({ seed: seed * 97, kind, mode, size, rivals: 1 + seed % 3, tribe: seed % 4, allAI: true, diff: seed % 3 }); let steps = 0;
    while (!s.over && s.turn <= 80) {
      let k = 0; while (E.aiStep(s)) { if (++k > 600) throw new Error('AI loops'); }
      steps += k; E.drain();
      const seen = new Set();
      for (const u of s.units) {
        const i = E.ix(s, u.x, u.y), t = s.map[i]; assert.ok(!seen.has(i), 'two units on a tile'); seen.add(i);
        assert.ok(u.hp > 0 && u.hp <= u.max); if (E.isWater(t)) boats++;
        assert.ok(!s.players[u.o].dead);
      }
      for (const p of s.players) assert.ok(p.gold >= 0 && Number.isInteger(p.gold), 'gold ' + p.gold);
      E.endTurn(s);
    }
    tally[s.over ? s.over.why : 'open']++; cities += s.cities.length; falls += s.players.filter(p => p.dead).length; cnt++;
    assert.deepEqual(JSON.parse(JSON.stringify(s)), s, 'state survives saving');
  }
  console.log(tally, 'cities/game', (cities / cnt).toFixed(1), 'boat-turns', boats, 'tribes eliminated', falls);
  assert.ok(boats > 0); assert.ok(falls > 0);
});
