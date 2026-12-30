class_name Economy
## City yields, growth, borders, buildings, upkeep. Whole numbers only.
const Y := ["food", "prod", "gold", "sci", "cul"]

static func zero() -> Dictionary: return {"food": 0, "prod": 0, "gold": 0, "sci": 0, "cul": 0}

static func raw_yield(t: Dictionary) -> Dictionary:
	var y := zero()
	var tr := Rules.terrain(t.t)
	for k in Y: y[k] += tr.get(k, 0)
	if t.v == 1: y.food += 1
	if t.r != "":
		var r: Dictionary = Rules.d().resources[t.r]
		for k in Y: y[k] += r.get(k, 0)
	return y

static func res_visible(g: Game, pid: int, r: String) -> bool:
	if r == "": return false
	var q: String = Rules.d().resources[r].get("tech", "")
	return q == "" or q in g.s.players[pid].known

static func tile_yield(g: Game, i: int, pid: int) -> Dictionary:
	var t: Dictionary = g.s.tiles[i]
	var y := zero()
	var tr := Rules.terrain(t.t)
	for k in Y: y[k] += tr.get(k, 0)
	if t.v == 1: y.food += 1
	var extra: Dictionary = Rules.civ(g.s.players[pid].civ).get("land", {}).get(t.t, {})
	for k in extra: y[k] += extra[k]
	if res_visible(g, pid, t.r):
		var r: Dictionary = Rules.d().resources[t.r]
		for k in Y: y[k] += r.get(k, 0)
	if t.k != "":
		var wk: Dictionary = Rules.d().works[t.k]
		for k in Y: y[k] += wk.get(k, 0)
		if t.k == "farm":
			if t.t == "fertile": y.food += 1
			if t.v == 1 and Rules.civ(g.s.players[pid].civ).has("terraces"):
				y.food += 1
				y.prod += 1
	return y

static func box(pop: int) -> int: return 10 + 5 * pop

const FOCUS := {
	"food": [5, 2, 1, 2, 1], "prod": [3, 5, 1, 1, 1], "gold": [3, 1, 5, 1, 1],
	"sci": [3, 1, 1, 6, 1], "cul": [3, 2, 1, 2, 5], "even": [3, 3, 2, 2, 1]}

static func worked(g: Game, c: Dictionary) -> Array:
	## Citizens fill the best tiles for the city's focus. Tiles under an enemy can't be worked.
	var wt: Array = FOCUS[c.focus]
	var opts := []
	for i in g.tiles_of(c.id):
		if i == c.at: continue
		var m: int = g.mil_at[i]
		if m >= 0 and g.at_war(g.U[m].p, c.p): continue
		var y := tile_yield(g, i, c.p)
		opts.append([y.food * wt[0] + y.prod * wt[1] + y.gold * wt[2] + y.sci * wt[3] + y.cul * wt[4], i])
	opts.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var out := []
	for k in mini(c.pop, opts.size()): out.append(opts[k][1])
	return out

static func city_yield(g: Game, c: Dictionary) -> Dictionary:
	## "food" here is before citizens eat. "net" is what is left for growth.
	var y := tile_yield(g, c.at, c.p)
	y.food = maxi(y.food, 2)
	y.prod = maxi(y.prod, 1) + 1
	y.gold = maxi(y.gold, 1)
	for i in worked(g, c):
		var ty := tile_yield(g, i, c.p)
		for k in Y: y[k] += ty[k]
	y.sci += c.pop
	y.cul += 1
	if c.cap == c.p:
		y.sci += 2
		y.gold += 2
		y.cul += 1
	for b in c.b:
		var bd := Rules.building(b)
		for k in Y: y[k] += bd.get(k, 0)
	if "philosophy" in g.s.players[c.p].known: y.sci = y.sci * 6 / 5
	y.net = y.food - c.pop * 2
	return y

static func free_units(g: Game, pid: int) -> int: return 1 + 2 * maxi(1, g.cities_of(pid).size())

static func budget(g: Game, pid: int) -> Dictionary:
	var b := {"food": 0, "eaten": 0, "prod": 0, "gold": 0, "sci": 0, "cul": 0, "buildings": 0, "units": 0}
	for c in g.cities_of(pid):
		var y := city_yield(g, c)
		for k in Y: b[k] += y[k]
		b.eaten += c.pop * 2
		b.buildings += c.b.size()
		if c.build == "": b.gold += y.prod / 2
	var n := 0
	for u in g.units_of(pid):
		if not Rules.unit(u.k).has("civil"): n += 1
	b.units = maxi(0, n - free_units(g, pid))
	b.net_gold = b.gold - b.buildings - b.units
	return b

static func sources(g: Game, pid: int, r: String) -> int:
	if not res_visible(g, pid, r): return 0
	var n := 0
	for c in g.cities_of(pid):
		for i in g.tiles_of(c.id):
			if g.s.tiles[i].r == r: n += 1
	return n

static func cost(g: Game, c: Dictionary, k: String) -> int:
	if Rules.d().units.has(k):
		var base: int = Rules.unit(k).cost
		if Rules.civ(g.s.players[c.p].civ).get("cheap", "-") == Rules.unit(k).get("type", ""): base = base * 3 / 4
		return base + (12 * (g.cities_of(c.p).size() - 1) if k == "settler" else 0)
	var v: int = Rules.building(k).cost
	if k == "walls" and sources(g, c.p, "stone") > 0: v = v * 2 / 3
	return v

static func can_build(g: Game, c: Dictionary, k: String) -> String:
	## Empty text means yes. Otherwise it says what is missing.
	var p: Dictionary = g.s.players[c.p]
	if Rules.d().units.has(k):
		var u := Rules.unit(k)
		if u.tech != "" and not u.tech in p.known: return "Needs " + Rules.tech(u.tech).n
		if u.has("pop") and c.pop < 2: return "Needs 2 citizens"
		if u.has("boat") and not is_coastal(g, c.at): return "Needs a coast"
		if u.has("res"):
			var used := 0
			for x in g.units_of(c.p):
				if Rules.unit(x.k).get("res", "") == u.res: used += 1
			for x in g.cities_of(c.p):
				if x.id != c.id and x.build != "" and Rules.d().units.has(x.build) and Rules.unit(x.build).get("res", "") == u.res: used += 1
			var n := sources(g, c.p, u.res)
			if n == 0: return "Needs " + String(Rules.d().resources[u.res].n).to_lower()
			if used >= n * 2: return "Every source of %s is in use" % String(Rules.d().resources[u.res].n).to_lower()
		return ""
	var b := Rules.building(k)
	if k in c.b: return "Already built"
	if b.tech != "" and not b.tech in p.known: return "Needs " + Rules.tech(b.tech).n
	if b.has("coast") and not is_coastal(g, c.at): return "Needs a coast"
	if b.has("need") and not b.need in c.b: return "Needs a " + String(Rules.building(b.need).n).to_lower()
	return ""

static func is_coastal(g: Game, i: int) -> bool:
	for j in g.nb(i):
		if g.s.tiles[j].t in ["coast", "ocean"]: return true
	return false

static func work_for(g: Game, i: int, pid: int) -> String:
	## The improvement this tile can take now, or "".
	var t: Dictionary = g.s.tiles[i]
	if t.k != "" or t.o < 0 or g.C[t.o].p != pid or g.city_at[i] >= 0: return ""
	var known: Array = g.s.players[pid].known
	var best := ""
	for k in Rules.d().works:
		var wk: Dictionary = Rules.d().works[k]
		if not t.t in wk.on or not wk.tech in known: continue
		if wk.has("res"):
			if t.r == wk.res: return k
		elif best == "": best = k
	return best

static func buy_cost(g: Game, c: Dictionary) -> int:
	return maxi(0, cost(g, c, c.build) - c.prod) * 2 if c.build != "" else 0

static func border_level(c: Dictionary) -> int: return 3 if c.cul >= 90 else (2 if c.cul >= 20 else 1)

static func claim(g: Game, c: Dictionary) -> void:
	for i in Hex.within(c.at, border_level(c), g.w, g.h):
		if g.s.tiles[i].o < 0: g.set_owner(i, c.id)

static func finish(g: Game, c: Dictionary, ev: Array) -> void:
	var k: String = c.build
	c.prod -= cost(g, c, k)
	c.build = ""
	if Rules.d().units.has(k):
		if k == "settler": c.pop -= 1
		var at := g.spawn_tile(c, k)
		if at < 0:
			c.prod += cost(g, c, k)
			c.build = k
			if k == "settler": c.pop += 1
			return
		var u := g.add_unit(k, c.p, at)
		if "barracks" in c.b and not Rules.unit(k).has("civil"):
			u.vet = 1
			u.fort = 1
	else:
		c.b.append(k)
	c.prod = maxi(0, mini(c.prod, 15))
	ev.append({"e": "built", "c": c.id, "k": k, "p": c.p})

static func tick(g: Game, pid: int, ev: Array) -> void:
	## Everything a player's cities make at the end of their turn.
	var p: Dictionary = g.s.players[pid]
	var b := budget(g, pid)
	p.gold += b.net_gold
	p.cul += b.cul
	Technology.add(g, pid, b.sci, ev)
	for c in g.cities_of(pid):
		var y := city_yield(g, c)
		c.food += y.net
		if c.food >= box(c.pop):
			c.food -= box(c.pop)
			c.pop += 1
			ev.append({"e": "grew", "c": c.id, "p": pid})
		elif c.food < 0:
			c.food = 0
			if c.pop > 1:
				c.pop -= 1
				ev.append({"e": "starved", "c": c.id, "p": pid})
		var lv := border_level(c)
		c.cul += y.cul
		if border_level(c) > lv: ev.append({"e": "border", "c": c.id, "p": pid})
		claim(g, c)
		if c.build != "":
			c.prod += y.prod
			if can_build(g, c, c.build) != "":
				ev.append({"e": "stuck", "c": c.id, "p": pid})
				c.build = ""
			elif c.prod >= cost(g, c, c.build): finish(g, c, ev)
		c.hp = mini(100, c.hp + 12)
	if p.gold < 0:
		p.gold = 0
		ev.append({"e": "broke", "p": pid})
		for u in g.units_of(pid).duplicate():
			if Rules.unit(u.k).has("civil"): continue
			u.hp -= 10
			if u.hp <= 0: g.remove_unit(u)
