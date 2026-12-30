class_name AI
## Computer players. They plan only from what they have seen and act only through Game.apply.
## Skill 0 Settler: acts on what is in front of it. 1 Governor: weighs losses, focuses attacks,
## guards and retreats. 2 Strategist: also weighs the reply, gathers before a siege, counters leaders.
var g: Game
var me: int
var p: Dictionary
var mind: Dictionary
var skill: int
var ev := []
var foes := []        # visible enemy soldiers
var threat := {}      # city id -> strength nearby
var sites := []       # [score, tile]
var target := {}      # city being attacked

static func take_turn(game: Game) -> Array:
	var a := AI.new()
	a.g = game
	a.me = game.s.cur
	a.p = game.s.players[a.me]
	a.mind = Rules.d().minds[Rules.civ(a.p.civ).mind]
	a.skill = a.p.skill
	a._run()
	return a.ev

func _do(c: Dictionary) -> bool:
	var r := g.apply(c)
	ev.append_array(r.events)
	return r.ok

func _run() -> void:
	_scan()
	_talk()
	_learn()
	_sites()
	for u in g.units_of(me).duplicate():
		if u.k == "settler" and g.U.has(u.id): _settle(u)
	_pick_target()
	var army := g.units_of(me).filter(func(u): return not Rules.unit(u.k).has("civil") and u.k != "scout")
	if skill > 0:
		## Shoot first, then charge what is left.
		army.sort_custom(func(a, b): return _order(a) < _order(b) if _order(a) != _order(b) else a.id < b.id)
	for u in army:
		if g.s.over: return
		if g.U.has(u.id): _fight(u)
	_station(army)
	for u in g.units_of(me).duplicate():
		if g.s.over: return
		if g.U.has(u.id) and u.k == "scout": _explore(u)
	_upgrade()
	_cities()
	_spend()
	if not g.s.over: _do({"do": "end"})

func _order(u: Dictionary) -> int:
	return 0 if Rules.unit(u.k).rg > 1 else (1 if Rules.unit(u.k).get("type", "") == "mounted" else 2)

func _str(u: Dictionary) -> int:
	var d := Rules.unit(u.k)
	return (d.atk + d.def) * (100 + u.hp) / 200

func _scan() -> void:
	foes = []
	threat = {}
	for q in g.s.players:
		if not g.at_war(me, q.id): continue
		for u in g.units_of(q.id):
			if g.vis[me][u.at] == 1 and Rules.unit(u.k).atk > 0: foes.append(u)
	for c in g.cities_of(me):
		var v := 0
		for f in foes:
			if Hex.dist(f.at, c.at, g.w) <= (1 if skill == 0 else 4): v += _str(f)
		threat[c.id] = v

# --- Diplomacy -------------------------------------------------------------

func _chance(q: int, n: int) -> int:
	return (g.s.turn * 7919 + me * 104729 + q * 1299709 + g.s.seed * 31) % n

func war_wish(q: int) -> int:
	## Positive means it wants a war with q now.
	var mine := maxi(1, Diplomacy.power(g, me))
	var ratio: int = mine * 100 / maxi(1, Diplomacy.power(g, q))
	var near := 99
	for a in g.cities_of(me):
		for b in g.cities_of(q):
			if p.seen[b.at] == 1: near = mini(near, Hex.dist(a.at, b.at, g.w))
	if near > 14: return -99
	var wars := 0
	var theirs := 0
	for x in g.s.players:
		if g.at_war(me, x.id): wars += 1
		if g.at_war(q, x.id): theirs += 1
	var v := int((ratio - 105) * 0.6 * mind.war) - near * 3 - wars * 45
	v += 14 if sites.is_empty() else 0
	v += int(mind.war * 14) - 12
	if Rules.civ(p.civ).mind == "opportunist": v += theirs * 30
	if skill == 2:
		if ratio >= 140 and near <= 9: v += 18
		var pr := Victory.progress(g, q)
		if maxi(pr.conquest, pr.territory) >= 75: v += 60
	if skill == 0: v += _chance(q, 40) - 20
	return v

func _talk() -> void:
	for q in g.s.players:
		if q.id == me or not q.alive: continue
		if g.at_war(me, q.id):
			if [q.id, me] in g.s.offers or not q.human or _chance(q.id, 3) == 0:
				if Diplomacy.answer(g, me, q.id).yes: _do({"do": "peace", "p": q.id})
	var best := -1
	var bv := 0
	for q in g.s.players:
		if q.id == me or Diplomacy.can_war(g, me, q.id) != "": continue
		var v := war_wish(q.id)
		if v > bv:
			bv = v
			best = q.id
	if best >= 0:
		_do({"do": "war", "p": best})
		_scan()

# --- Research --------------------------------------------------------------

func _learn() -> void:
	if p.topic != "": return
	var best := ""
	var bv := -1.0
	for k in Technology.open(g, me):
		var v: float = tech_value(k) / Rules.tech(k).cost
		if v > bv:
			bv = v
			best = k
	if best != "": _do({"do": "research", "k": best})

func tech_value(k: String, depth := 0) -> float:
	var v := 10.0
	var d := Rules.d()
	for b in d.buildings:
		var bd: Dictionary = d.buildings[b]
		if bd.tech != k: continue
		v += 6.0 * (bd.get("sci", 0) * mind.sci + bd.get("gold", 0) * 0.7 * mind.gold + bd.get("cul", 0) * 0.7 * mind.cul + bd.get("food", 0) + bd.get("prod", 0) * 1.2)
		if b == "walls": v += 14.0 * mind.guard
	for u in d.units:
		var ud: Dictionary = d.units[u]
		if ud.tech != k or ud.has("boat"): continue
		var w: float = (ud.atk + ud.def) * 0.9 * mind.army
		if ud.has("res"):
			var have := false
			if skill > 0:
				for c in g.cities_of(me):
					for i in g.tiles_of(c.id):
						if g.s.tiles[i].r == ud.res and Economy.res_visible(g, me, ud.res): have = true
			w *= 1.2 if have else 0.35
		v += w
	for wk in d.works:
		if d.works[wk].tech != k: continue
		for c in g.cities_of(me):
			for i in g.tiles_of(c.id):
				if g.s.tiles[i].t in d.works[wk].on and g.s.tiles[i].k == "" and not d.works[wk].has("res"): v += 2.0
	if k == "sailing" and sites.is_empty(): v += 40.0
	if k == "philosophy": v += 25.0 * mind.sci
	if depth < 2 and skill == 2:
		## Look past this topic to what it opens.
		var nxt := 0.0
		for t in d.techs:
			if k in d.techs[t].req: nxt = maxf(nxt, tech_value(t, depth + 1) * 0.35)
		v += nxt
	return v

# --- Settling and exploring ------------------------------------------------

func site_value(i: int) -> int:
	var v := 0
	for j in Hex.within(i, 2, g.w, g.h):
		if p.seen[j] == 0 or (g.owner_of(j) >= 0): continue
		var y := Economy.tile_yield(g, j, me)
		v += (y.food * 3 + y.prod * 3 + y.gold * 2 + y.sci * 3) * (2 if Hex.dist(i, j, g.w) <= 1 else 1)
	return v

func _sites() -> void:
	sites = []
	if g.cities_of(me).size() >= 9: return
	var cs := g.cities_of(me)
	for i in g.s.tiles.size():
		if p.seen[i] == 0: continue
		var t: Dictionary = g.s.tiles[i]
		if t.t == "mountain" or Rules.terrain(t.t).has("water"): continue
		if g.can_settle(me, i) != "": continue
		var near := 99
		for c in cs: near = mini(near, Hex.dist(c.at, i, g.w))
		if not cs.is_empty() and near > (8 if skill > 0 else 5): continue
		var v := site_value(i) - (near * 5 if near < 99 else 0)
		## A Settler takes the nearest passable spot; better players compare them all.
		if v >= 45: sites.append([v if skill > 0 else 60 - near, i])
	sites.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])

func _danger_at(i: int) -> int:
	var v := 0
	for f in foes:
		var ud := Rules.unit(f.k)
		if Hex.dist(f.at, i, g.w) <= ud.mv + ud.rg - 1: v += _str(f)
	return v

func _settle(u: Dictionary) -> void:
	if p.cap < 0:
		if g.can_found(u) == "":
			_do({"do": "found", "u": u.id})
			return
	var best := -1
	var bv := -999
	for x in sites:
		var v: int = x[0] - Hex.dist(u.at, x[1], g.w) * 7
		if skill > 0 and _danger_at(x[1]) > 0: v -= 60
		if v > bv:
			bv = v
			best = x[1]
	if best == u.at:
		if _do({"do": "found", "u": u.id}): _sites()
		return
	if best < 0:
		if g.can_found(u) == "" and site_value(u.at) > 25: _do({"do": "found", "u": u.id})
		return
	_go(u, {best: 1})
	if g.U.has(u.id) and u.at == best and u.mp > 0: _do({"do": "found", "u": u.id})
	elif g.U.has(u.id) and u.at != best and Movement.route(g, u, {best: 1}).is_empty():
		sites = sites.filter(func(x): return x[1] != best)
		if g.can_found(u) == "" and site_value(u.at) > 30: _do({"do": "found", "u": u.id})

func _go(u: Dictionary, goals: Dictionary) -> bool:
	## One turn's travel toward the nearest goal.
	var path := Movement.route(g, u, goals)
	if path.is_empty(): return false
	var r := Movement.reach(g, u)
	for k in range(path.size() - 1, -1, -1):
		if r.has(path[k]):
			if Rules.unit(u.k).has("civil") and skill > 0 and _danger_at(path[k]) > 0: continue
			return _do({"do": "move", "u": u.id, "to": path[k]})
	return false

func _explore(u: Dictionary) -> void:
	for n in 3:
		if not g.U.has(u.id) or u.mp <= 0: return
		if skill > 0 and u.hp < 50:
			_rest_or_flee(u)
			return
		var goals := {}
		for i in g.s.tiles.size():
			if p.seen[i] == 0 or not Movement.allowed(g, u, i): continue
			if g.s.tiles[i].x > 0: goals[i] = 1
			else:
				for j in g.nb(i):
					if p.seen[j] == 0:
						goals[i] = 1
						break
		goals.erase(u.at)
		if goals.is_empty() or not _go(u, goals): return

# --- Fighting --------------------------------------------------------------

func _value(k: String) -> int: return Rules.unit(k).cost

func exposure(u: Dictionary, at: int) -> int:
	## Damage the visible enemy could do to u on this tile next turn.
	var old: int = u.at
	u.at = at
	var d := Combat.defence(g, u, "warrior", [])
	u.at = old
	var v := 0
	for f in foes:
		if not g.U.has(f.id): continue
		var ud := Rules.unit(f.k)
		if Hex.dist(f.at, at, g.w) <= ud.mv + ud.rg - 1: v += Combat.dmg(ud.atk * (100 + f.hp) / 2, d)
	return v

func best_attack(u: Dictionary) -> Dictionary:
	var ud := Rules.unit(u.k)
	if u.hit == 1 or u.mp <= 0 or ud.atk == 0: return {}
	var spots := Movement.reach(g, u)
	spots[u.at] = u.mp
	var best := {}
	var bv := 0.0 if skill == 0 else 2.0
	var home: int = u.at
	var guard: bool = skill > 0 and g.city_at[home] >= 0 and threat.get(g.city_at[home], 0) > 0
	for at in spots:
		if at != home and spots[at] <= 0: continue
		if guard and at != home: continue
		for to in Hex.within(at, ud.rg, g.w, g.h):
			if g.vis[me][to] == 0 or g.foe_at(to, me) < 0: continue
			u.at = at
			if Combat.can(g, u, to) != "":
				u.at = home
				continue
			var pv := Combat.preview(g, u, to)
			u.at = home
			var v := 0.0
			if skill == 0:
				v = pv.deal - pv.take * 0.4 + 5
			else:
				var worth: float = 90.0 if pv.city else float(_value(g.U[pv.target].k))
				v = pv.deal * worth / 100.0 - pv.take * _value(u.k) / 100.0
				if pv.kills: v += worth * 0.6 if not pv.city else 200.0
				if pv.has("capture"): v += 25.0
				if pv.take >= u.hp: v -= _value(u.k) * 0.8
				if pv.city and not pv.kills:
					var help := _near_power(to, 3)
					if help < Combat.city_strength(g, g.C[pv.target]) / 100 * 2 and g.C[pv.target].hp > 45: v -= 25.0
				v += Rules.terrain(g.s.tiles[at].t).def * 0.05 - (3.0 if g.s.tiles[at].v == 1 else 0.0)
				if skill == 2:
					var risk := exposure(u, at)
					var left: int = u.hp - pv.take
					if pv.kills and not pv.city: risk = risk * 2 / 3
					v -= mini(risk, left) * _value(u.k) / 100.0 * 0.12
					if risk >= left and left > 0: v -= _value(u.k) * 0.1
			if v > bv or (v == bv and not best.is_empty() and to < best.to):
				bv = v
				best = {"at": at, "to": to, "v": v}
	return best

func _near_power(i: int, r: int) -> int:
	var v := 0
	for u in g.units_of(me):
		if Hex.dist(u.at, i, g.w) <= r and Rules.unit(u.k).atk > 0: v += Rules.unit(u.k).atk * (100 + u.hp) / 200
	return v

func _fight(u: Dictionary) -> void:
	if skill > 0 and u.hp < 35 and _danger_at(u.at) > 0:
		var pick := best_attack(u)
		if pick.is_empty() or pick.v < 25:
			_rest_or_flee(u)
			return
	var a := best_attack(u)
	if a.is_empty(): return
	if a.at != u.at:
		if not _do({"do": "move", "u": u.id, "to": a.at}): return
	if g.U.has(u.id) and u.at == a.at: _do({"do": "attack", "u": u.id, "to": a.to})

func _rest_or_flee(u: Dictionary) -> void:
	var r := Movement.reach(g, u)
	var best: int = u.at
	var bv: float = -_danger_at(u.at) + (20 if g.owner_of(u.at) == me else 0)
	for i in r:
		var v: float = -_danger_at(i) + (20 if g.owner_of(i) == me else 0) + (15 if g.city_at[i] >= 0 else 0) + Rules.terrain(g.s.tiles[i].t).def * 0.2
		if v > bv + 1:
			bv = v
			best = i
	if best != u.at: _do({"do": "move", "u": u.id, "to": best})

func _pick_target() -> void:
	target = {}
	var bv := -9999
	for c in g.s.cities:
		if not g.at_war(me, c.p) or p.seen[c.at] == 0: continue
		var near := 99
		for m in g.cities_of(me): near = mini(near, Hex.dist(m.at, c.at, g.w))
		var v: int = 60 - near * 6 + (100 - c.hp) / 2 + (18 if c.cap == c.p else 0)
		if skill > 0: v -= Combat.city_strength(g, c) / 100
		if v > bv:
			bv = v
			target = c

func _station(army: Array) -> void:
	## Units that haven't acted: guard threatened cities, join the attack, or hold.
	var free := []
	for u in army:
		if g.U.has(u.id) and u.mp > 0 and u.hit == 0: free.append(u)
	var cs := g.cities_of(me).duplicate()
	cs.sort_custom(func(a, b): return threat.get(a.id, 0) > threat.get(b.id, 0) if threat.get(a.id, 0) != threat.get(b.id, 0) else a.id < b.id)
	for c in cs:
		var need: int = 1
		if skill > 0 and threat.get(c.id, 0) > 0: need = 1 + mini(3, threat[c.id] / 22)
		var has: int = 1 if g.mil_at[c.at] >= 0 else 0
		if has == 1: free = free.filter(func(u): return u.at != c.at)
		for k in need - has:
			if free.is_empty(): break
			var bi := 0
			for q in free.size():
				if Hex.dist(free[q].at, c.at, g.w) < Hex.dist(free[bi].at, c.at, g.w): bi = q
			if Hex.dist(free[bi].at, c.at, g.w) > 7: break
			var u: Dictionary = free.pop_at(bi)
			if has == 0 and k == 0: _go(u, {c.at: 1})
			else:
				var ring := {}
				for j in g.nb(c.at): ring[j] = 1
				if not ring.has(u.at): _go(u, ring)
	if target.is_empty():
		## Peace: pick up ruins, and see a little more of the world.
		for u in free:
			var goals := {}
			for i in Hex.within(u.at, 6, g.w, g.h):
				if p.seen[i] == 1 and g.s.tiles[i].x > 0: goals[i] = 1
			if not goals.is_empty(): _go(u, goals)
		return
	var rally: Dictionary = {}
	for c in cs:
		if rally.is_empty() or Hex.dist(c.at, target.at, g.w) < Hex.dist(rally.at, target.at, g.w): rally = c
	var need := Combat.city_strength(g, target) / 100
	for f in foes:
		if Hex.dist(f.at, target.at, g.w) <= 3: need += Rules.unit(f.k).def / 2
	var host := 0
	for u in free: host += Rules.unit(u.k).atk
	var close := _near_power(target.at, 4)
	var push: bool = skill == 0 or close * 10 >= need * 14 or (host * 10 >= need * 15)
	for u in free:
		if skill > 0 and u.hp < 45:
			_rest_or_flee(u)
			continue
		var goals := {}
		if push or rally.is_empty(): goals[target.at] = 1
		else:
			for j in Hex.within(rally.at, 2, g.w, g.h): goals[j] = 1
			if goals.has(u.at): continue
		_go(u, goals)

# --- Cities ----------------------------------------------------------------

func _upgrade() -> void:
	if skill == 0: return
	for u in g.units_of(me):
		if g.can_upgrade(u) == "" and p.gold > g.upgrade_cost(u) + 10: _do({"do": "upgrade", "u": u.id})

func build_value(c: Dictionary, k: String) -> float:
	var y := Economy.city_yield(g, c)
	var danger: int = threat.get(c.id, 0)
	var at_war := false
	for q in g.s.players: at_war = at_war or g.at_war(me, q.id)
	var ncity := g.cities_of(me).size()
	var left := maxf(0.15, float(g.s.last - g.s.turn) / g.s.last)
	if k == "settler":
		var out := 0
		for u in g.units_of(me):
			if u.k == "settler": out += 1
		for o in g.cities_of(me):
			if o.build == "settler" and o.id != c.id: out += 1
		if sites.size() <= out or out >= 2 or danger > 0 or left < 0.25: return 0.0
		return (70.0 + mini(40, sites[out][0]) - ncity * 7) * mind.settle * (1.0 if skill > 0 else 0.8)
	if Rules.d().units.has(k):
		var ud := Rules.unit(k)
		var n := 0
		var kinds := {}
		for u in g.units_of(me):
			if Rules.unit(u.k).atk > 0 and u.k != "scout":
				n += 1
				kinds[u.k] = kinds.get(u.k, 0) + 1
		if k == "scout":
			var has := 0
			for u in g.units_of(me):
				if u.k == "scout": has += 1
			return 18.0 if has == 0 and g.s.turn < 40 else 0.0
		if ud.has("boat"): return 0.0
		var want: float = ncity * (1.0 + mind.guard * 0.4) + (3.5 * mind.army if at_war else 1.0 * mind.army)
		var v: float = 26.0 * mind.army * clampf((want - n) / maxf(1.0, want) + 0.15, 0.0, 1.2)
		if danger > 0: v += 40.0
		var q: float = (ud.atk * 1.1 + ud.def) / 20.0
		if skill > 0:
			if ud.rg > 1 and k != "catapult": q *= 1.15
			if k == "catapult": q *= 1.5 if not target.is_empty() and kinds.get(k, 0) < 3 else 0.3
			if k == "spearman":
				for f in foes:
					if Rules.unit(f.k).get("type", "") == "mounted": q *= 1.4
			q *= 1.0 / (1.0 + kinds.get(k, 0) * 0.12)
		return v * q
	var b := Rules.building(k)
	var v: float = b.get("food", 0) * 7.0 + b.get("prod", 0) * 9.0 + b.get("gold", 0) * 6.0 * mind.gold + b.get("sci", 0) * 8.0 * mind.sci + b.get("cul", 0) * 6.0 * mind.cul
	v *= 0.5 + left
	if skill == 2:
		## Knows that borders win games and that early growth compounds.
		if k == "monument" and Economy.border_level(c) < 3: v += 14.0
		if left > 0.6 and (b.has("food") or b.has("prod")): v *= 1.3
	if y.net <= 1 and b.has("food"): v *= 1.8
	if skill == 1 and (b.has("sci") or b.has("cul")): v *= 0.8
	if k == "walls": v = 14.0 * mind.guard + (35.0 if danger > 0 else 0.0)
	if k == "barracks": v = 12.0 * mind.army + (10.0 if at_war else 0.0)
	if Economy.budget(g, me).net_gold <= 0 and not b.has("gold"): v *= 0.4
	return v

func _cities() -> void:
	for c in g.cities_of(me).duplicate():
		if skill > 0:
			var y := Economy.city_yield(g, c)
			var f := "even"
			if y.net <= 0: f = "food"
			elif Economy.budget(g, me).net_gold < 0: f = "gold"
			elif skill < 2: pass
			elif threat.get(c.id, 0) > 0: f = "prod"
			elif mind.sci > 1.5 and c.pop >= 4: f = "sci"
			elif c.pop < 4: f = "food"
			if skill == 2 and f == "food" and y.net >= 3 and c.build == "settler" and c.pop >= 2: f = "prod"
			if f != c.focus: _do({"do": "focus", "c": c.id, "k": f})
		if c.build != "" and not (threat.get(c.id, 0) > 0 and g.mil_at[c.at] < 0 and Rules.d().buildings.has(c.build)): continue
		var best := ""
		var bv := 0.5
		for k in Rules.d().units.keys() + Rules.d().buildings.keys():
			if Economy.can_build(g, c, k) != "": continue
			var turns := maxf(2.0, float(Economy.cost(g, c, k) - c.prod) / Economy.city_yield(g, c).prod)
			var v := build_value(c, k) / pow(turns, 0.6)
			if v > bv:
				bv = v
				best = k
		if best != "" and best != c.build: _do({"do": "build", "c": c.id, "k": best})

func _spend() -> void:
	## Threatened cities buy defenders. Then land is improved, best tile first.
	for c in g.cities_of(me):
		if threat.get(c.id, 0) > 0 and g.mil_at[c.at] < 0 and c.build != "" and Rules.d().units.has(c.build): _do({"do": "buy", "c": c.id})
	var reserve := 15 if skill > 0 else 0
	for n in 4:
		if p.gold < 20 + reserve: return
		var best := -1
		var bv := 0
		for c in g.cities_of(me):
			for i in Economy.worked(g, c) if skill > 0 else g.tiles_of(c.id):
				var k := Economy.work_for(g, i, me)
				if k == "": continue
				var wk: Dictionary = Rules.d().works[k]
				var v: int = wk.get("food", 0) * 3 + wk.get("prod", 0) * 3 + wk.get("gold", 0) * 2 + (4 if g.s.tiles[i].v == 1 and k == "farm" else 0) + (3 if g.s.tiles[i].t == "fertile" else 0)
				if v > bv:
					bv = v
					best = i
		if best < 0 or not _do({"do": "improve", "t": best}): break
	if p.gold > 90 and skill > 0:
		for c in g.cities_of(me):
			if c.build != "" and Economy.buy_cost(g, c) + 40 < p.gold: _do({"do": "buy", "c": c.id})
