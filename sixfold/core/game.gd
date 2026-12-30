class_name Game
## The one way in: apply(command) checks a command, changes the state, returns events.
## `s` is plain data and is exactly what a save holds. Everything else here is a cache.
const VERSION := 1
var s: Dictionary
var w: int
var h: int
var U := {}
var C := {}
var mil_at: PackedInt32Array
var civ_at: PackedInt32Array
var city_at: PackedInt32Array
var vis: Array = []
var land_total := 0
var record := false   # when true, `journal` keeps every accepted command
var journal := []
var _nb: Array = []
var _tiles := {}
var _by_city := {}
var _by_unit := {}
var _land := {}

static func create(o: Dictionary) -> Game:
	var sz: Array = Rules.d().sizes[o.get("size", "small")]
	var civs: Array = o.get("civs", ["ashari", "drask", "veyra", "korrum"])
	var kind: String = o.get("kind", "continents")
	var m := WorldGen.generate(o.seed, kind, sz[0], sz[1], civs.size())
	if m.is_empty(): return null
	var rng := Rng.new(o.seed + 77)
	var st := {"v": VERSION, "seed": o.seed, "kind": kind, "size": o.get("size", "small"), "skill": o.get("skill", 1),
		"w": m.w, "h": m.h, "turn": 1, "last": Rules.d().lengths[o.get("length", "standard")], "cur": 0, "next": 1,
		"rng": 0, "tiles": m.tiles, "players": [], "cities": [], "units": [], "offers": [], "over": false, "winner": -1, "how": ""}
	var g := Game.new()
	g.s = st
	var spots: Array = m.starts.duplicate()
	rng.shuffle(spots)
	var n := civs.size()
	var zero := []
	zero.resize(n)
	zero.fill(0)
	for i in n:
		var cv := Rules.civ(civs[i])
		var seen := []
		seen.resize(m.tiles.size())
		seen.fill(0)
		st.players.append({"id": i, "civ": civs[i], "human": i == o.get("human", 0), "skill": o.get("skills", {}).get(i, st.skill), "alive": true, "gold": 20, "cul": 0, "sci": 0, "topic": "",
			"known": cv.start.duplicate(), "seen": seen, "war": zero.duplicate(), "met": zero.duplicate(), "truce": zero.duplicate(), "since": zero.duplicate(), "hold": 0, "cap": -1, "founded": 0, "grudge": -1})
	st.rng = rng.x
	g.reindex()
	for i in n:
		g.add_unit("settler", i, spots[i])
		g.add_unit("warrior", i, spots[i])
		var at := -1
		for j in g.nb(spots[i]):
			if not Rules.terrain(st.tiles[j].t).has("water"):
				at = j
				break
		if at >= 0: g.add_unit("scout", i, at)
	g.reindex()
	g._begin(0, [])
	return g

static func load_state(st: Dictionary) -> Game:
	var g := Game.new()
	g.s = st
	g.reindex()
	return g

func reindex() -> void:
	w = s.w
	h = s.h
	var n := w * h
	_nb = []
	land_total = 0
	for i in n:
		_nb.append(Hex.neighbors(i, w, h))
		if not Rules.terrain(s.tiles[i].t).has("water"): land_total += 1
	for a in [mil_at, civ_at, city_at]: pass
	mil_at = PackedInt32Array()
	mil_at.resize(n)
	mil_at.fill(-1)
	civ_at = mil_at.duplicate()
	city_at = mil_at.duplicate()
	U = {}
	C = {}
	for c in s.cities:
		C[c.id] = c
		city_at[c.at] = c.id
	for u in s.units:
		U[u.id] = u
		if Rules.unit(u.k).has("civil"): civ_at[u.at] = u.id
		else: mil_at[u.at] = u.id
	recount()
	vis = []
	for p in s.players:
		var v := PackedByteArray()
		v.resize(n)
		vis.append(v)
	for p in s.players: look(p.id)

func recount() -> void:
	_tiles = {}
	_by_city = {}
	_by_unit = {}
	_land = {}
	for p in s.players:
		_by_city[p.id] = []
		_by_unit[p.id] = []
		_land[p.id] = 0
	for c in s.cities:
		_by_city[c.p].append(c)
		_tiles[c.id] = []
	for u in s.units: _by_unit[u.p].append(u)
	for i in s.tiles.size():
		var o: int = s.tiles[i].o
		if o >= 0:
			_tiles[o].append(i)
			if not Rules.terrain(s.tiles[i].t).has("water"): _land[C[o].p] += 1

func nb(i: int) -> PackedInt32Array: return _nb[i]
func tiles_of(cid: int) -> Array: return _tiles.get(cid, [])
func cities_of(pid: int) -> Array: return _by_city.get(pid, [])
func units_of(pid: int) -> Array: return _by_unit.get(pid, [])
func land_of(pid: int) -> int: return _land.get(pid, 0)
func at_war(a: int, b: int) -> bool: return a != b and s.players[a].war[b] == 1
func owner_of(i: int) -> int: return C[s.tiles[i].o].p if s.tiles[i].o >= 0 else -1
func afloat(u: Dictionary) -> bool: return Rules.terrain(s.tiles[u.at].t).has("water") and not Rules.unit(u.k).has("boat")

func foe_at(i: int, pid: int) -> int:
	if city_at[i] >= 0: return C[city_at[i]].p if C[city_at[i]].p != pid else -1
	if mil_at[i] >= 0: return U[mil_at[i]].p if U[mil_at[i]].p != pid else -1
	if civ_at[i] >= 0: return U[civ_at[i]].p if U[civ_at[i]].p != pid else -1
	return -1

func set_owner(i: int, cid: int) -> void:
	s.tiles[i].o = cid
	_tiles[cid].append(i)
	if not Rules.terrain(s.tiles[i].t).has("water"): _land[C[cid].p] += 1

func add_unit(k: String, pid: int, at: int) -> Dictionary:
	var u := {"id": s.next, "k": k, "p": pid, "at": at, "hp": 100, "mp": 0, "hit": 0, "fort": 0, "still": 0, "vet": 0, "rest": 0}
	s.next += 1
	s.units.append(u)
	U[u.id] = u
	_by_unit[pid].append(u)
	if Rules.unit(k).has("civil"): civ_at[at] = u.id
	else: mil_at[at] = u.id
	return u

func remove_unit(u: Dictionary) -> void:
	if not U.has(u.id): return
	if mil_at[u.at] == u.id: mil_at[u.at] = -1
	if civ_at[u.at] == u.id: civ_at[u.at] = -1
	U.erase(u.id)
	s.units.erase(u)
	_by_unit[u.p].erase(u)

func place(u: Dictionary, to: int) -> void:
	var a := civ_at if Rules.unit(u.k).has("civil") else mil_at
	if a[u.at] == u.id: a[u.at] = -1
	u.at = to
	a[to] = u.id
	if Rules.unit(u.k).has("civil"): civ_at = a
	else: mil_at = a

func spawn_tile(c: Dictionary, k: String) -> int:
	var probe := {"id": -1, "k": k, "p": c.p, "at": c.at}
	for i in Hex.within(c.at, 0, w, h) + Hex.within(c.at, 2, w, h):
		if Movement.allowed(self, probe, i) and Movement.vacant(self, probe, i) and Hex.dist(i, c.at, w) <= 2: 
			if Rules.unit(k).has("boat") or not Rules.terrain(s.tiles[i].t).has("water"): return i
	return -1

func send_home(u: Dictionary) -> void:
	var home := cities_of(u.p)
	if home.is_empty(): return
	var best := -1
	for c in home:
		for i in Hex.within(c.at, 3, w, h):
			if owner_of(i) in [-1, u.p] and Movement.can_stand(self, u, i) and Movement.vacant(self, u, i) and Rules.terrain(s.tiles[i].t).has("water") == Rules.unit(u.k).has("boat"):
				if best < 0 or Hex.dist(i, u.at, w) < Hex.dist(best, u.at, w): best = i
	if best >= 0: place(u, best)

func look(pid: int) -> Array:
	## Recomputes what a player sees now, and adds it to what they have explored.
	var p: Dictionary = s.players[pid]
	var v: PackedByteArray = PackedByteArray()
	v.resize(w * h)
	var fresh := []
	for u in units_of(pid):
		for i in Hex.within(u.at, Rules.unit(u.k).sight + (1 if s.tiles[u.at].t == "mountain" else 0), w, h): v[i] = 1
	for c in cities_of(pid):
		for i in tiles_of(c.id):
			v[i] = 1
			for j in nb(i): v[j] = 1
	for i in v.size():
		if v[i] == 1:
			if p.seen[i] == 0:
				p.seen[i] = 1
				fresh.append(i)
			var o := -1
			if s.tiles[i].o >= 0: o = C[s.tiles[i].o].p
			elif mil_at[i] >= 0: o = U[mil_at[i]].p
			if o >= 0 and o != pid and p.met[o] == 0:
				p.met[o] = 1
				s.players[o].met[pid] = 1
	vis[pid] = v
	return fresh

func roll(n: int) -> int:
	var r := Rng.new(1)
	r.x = s.rng
	var v := r.below(n)
	s.rng = r.x
	return v

func can_found(u: Dictionary) -> String:
	if u.k != "settler": return "Only settlers found cities"
	var t: String = s.tiles[u.at].t
	if t == "mountain": return "Too steep for a city"
	if Rules.terrain(t).has("water"): return "Land first"
	if u.mp <= 0: return "Next turn"
	return can_settle(u.p, u.at)

func can_settle(pid: int, i: int) -> String:
	if owner_of(i) >= 0 and owner_of(i) != pid: return "This land is taken"
	for c in s.cities:
		if Hex.dist(c.at, i, w) < 4: return "Too close to %s" % c.n
	return ""

func _err(t: String) -> Dictionary: return {"ok": false, "err": t, "events": []}

func apply(c: Dictionary) -> Dictionary:
	if s.over: return _err("The game is over")
	var pid: int = s.cur
	var p: Dictionary = s.players[pid]
	var ev := []
	var u: Dictionary = {}
	if c.has("u"):
		if not U.has(c.u) or U[c.u].p != pid: return _err("Not your unit")
		u = U[c.u]
	var ct: Dictionary = {}
	if c.has("c"):
		if not C.has(c.c) or C[c.c].p != pid: return _err("Not your city")
		ct = C[c.c]
	match c.do:
		"move":
			if not Movement.reach(self, u).has(c.to): return _err("Out of reach")
			var left: int = Movement.reach(self, u)[c.to]
			var from: int = u.at
			place(u, c.to)
			u.mp = left
			u.fort = 0
			u.still = 0
			u.rest = 0
			ev.append({"e": "move", "u": u.id, "k": u.k, "from": from, "to": c.to, "p": pid})
			_discover(u, ev)
			var fresh := look(pid)
			if not fresh.is_empty(): ev.append({"e": "seen", "tiles": fresh, "p": pid})
		"attack":
			var why := Combat.can(self, u, c.to)
			if why != "": return _err(why)
			Combat.strike(self, u, c.to, ev)
			look(pid)
		"found":
			var why := can_found(u)
			if why != "": return _err(why)
			_found(u, ev)
		"build":
			if c.k != "":
				var why := Economy.can_build(self, ct, c.k)
				if why != "": return _err(why)
			ct.build = c.k
		"buy":
			if ct.build == "": return _err("Nothing is being built")
			var why := Economy.can_build(self, ct, ct.build)
			if why != "": return _err(why)
			var g := Economy.buy_cost(self, ct)
			if p.gold < g: return _err("Needs %d gold" % g)
			if ct.get("bought", 0) == s.turn: return _err("One purchase a turn in each city")
			p.gold -= g
			ct.bought = s.turn
			ct.prod = maxi(ct.prod, Economy.cost(self, ct, ct.build))
			Economy.finish(self, ct, ev)
			look(pid)
		"focus":
			if not Economy.FOCUS.has(c.k): return _err("Unknown focus")
			ct.focus = c.k
		"improve":
			var k := Economy.work_for(self, c.t, pid) if c.t >= 0 and c.t < s.tiles.size() else ""
			if k == "": return _err("Nothing to build here")
			var cost: int = Rules.d().works[k].cost
			if p.gold < cost: return _err("Needs %d gold" % cost)
			p.gold -= cost
			s.tiles[c.t].k = k
			ev.append({"e": "worked", "t": c.t, "k": k, "p": pid})
		"research":
			if not Rules.d().techs.has(c.k) or not Technology.can(self, pid, c.k): return _err("Learn what comes before it first")
			p.topic = c.k
		"upgrade":
			var why := can_upgrade(u)
			if why != "": return _err(why)
			p.gold -= upgrade_cost(u)
			u.k = Rules.unit(u.k).up
			u.mp = 0
			ev.append({"e": "upgraded", "u": u.id, "k": u.k, "p": pid})
		"rest": u.rest = 1
		"disband": remove_unit(u)
		"war":
			if c.p < 0 or c.p >= s.players.size(): return _err("Nobody there")
			var why := Diplomacy.can_war(self, pid, c.p)
			if why != "": return _err(why)
			Diplomacy.declare(self, pid, c.p, ev)
		"peace":
			if c.p < 0 or c.p >= s.players.size() or not at_war(pid, c.p): return _err("You are not at war")
			if [c.p, pid] in s.offers: Diplomacy.make_peace(self, pid, c.p, ev)
			elif s.players[c.p].human:
				if not [pid, c.p] in s.offers: s.offers.append([pid, c.p])
				ev.append({"e": "offer", "p": pid, "q": c.p})
			else:
				var a := Diplomacy.answer(self, c.p, pid)
				if a.yes: Diplomacy.make_peace(self, pid, c.p, ev)
				else: return _err(a.why)
		"end": _end(ev)
		_: return _err("Unknown command")
	if record: journal.append(c.duplicate())
	return {"ok": true, "err": "", "events": ev}

func upgrade_cost(u: Dictionary) -> int:
	var up: String = Rules.unit(u.k).get("up", "")
	return 0 if up == "" else maxi(10, (Rules.unit(up).cost - Rules.unit(u.k).cost) + 5)

func can_upgrade(u: Dictionary) -> String:
	var up: String = Rules.unit(u.k).get("up", "")
	if up == "": return "Nothing better yet"
	if not Rules.unit(up).tech in s.players[u.p].known: return "Needs " + Rules.tech(Rules.unit(up).tech).n
	if owner_of(u.at) != u.p: return "Return to your land"
	if u.mp <= 0: return "Next turn"
	if Rules.unit(up).has("res"):
		var used := 0
		for x in units_of(u.p):
			if Rules.unit(x.k).get("res", "") == Rules.unit(up).res: used += 1
		if used >= Economy.sources(self, u.p, Rules.unit(up).res) * 2: return "Needs " + String(Rules.unit(up).res)
	if s.players[u.p].gold < upgrade_cost(u): return "Needs %d gold" % upgrade_cost(u)
	return ""

func _found(u: Dictionary, ev: Array) -> void:
	var p: Dictionary = s.players[u.p]
	var cv := Rules.civ(p.civ)
	var first: bool = p.cap < 0
	var names: Array = cv.cities
	var nm: String = names[p.founded % names.size()]
	if p.founded >= names.size(): nm = "New " + nm
	var c := {"id": s.next, "p": u.p, "n": nm, "at": u.at, "pop": cv.pop if first else 1, "food": 0, "prod": 0, "build": "", "b": [], "cul": 0, "hp": 100, "focus": "even", "cap": u.p if first else -1, "bought": 0}
	s.next += 1
	p.founded += 1
	s.cities.append(c)
	C[c.id] = c
	_by_city[u.p].append(c)
	_tiles[c.id] = []
	city_at[u.at] = c.id
	if first: p.cap = c.id
	if s.tiles[u.at].o < 0: set_owner(u.at, c.id)
	else:
		_tiles[s.tiles[u.at].o].erase(u.at)
		s.tiles[u.at].o = c.id
		_tiles[c.id].append(u.at)
	s.tiles[u.at].k = ""
	Economy.claim(self, c)
	remove_unit(u)
	ev.append({"e": "founded", "c": c.id, "at": c.at, "p": u.p})
	look(u.p)

func _discover(u: Dictionary, ev: Array) -> void:
	var t: Dictionary = s.tiles[u.at]
	if t.x == 0: return
	var p: Dictionary = s.players[u.p]
	if t.x == 2:
		t.x = 0
		p.cul += 20
		if p.cap >= 0 and C[p.cap].p == u.p: C[p.cap].cul += 20
		ev.append({"e": "ruin", "kind": "landmark", "at": u.at, "p": u.p})
		return
	t.x = 0
	var kind: String = ["gold", "map", "lore", "gold", "allies"][roll(5)]
	if kind == "allies" and (mil_at[u.at] >= 0 and mil_at[u.at] != u.id): kind = "gold"
	match kind:
		"gold": p.gold += 30
		"lore": Technology.add(self, u.p, 15, ev)
		"map":
			for i in Hex.within(u.at, 5, w, h): p.seen[i] = 1
		"allies":
			var spot := -1
			for j in nb(u.at):
				if mil_at[j] < 0 and foe_at(j, u.p) < 0 and not Rules.terrain(s.tiles[j].t).has("water"):
					spot = j
					break
			if spot >= 0: add_unit("warrior", u.p, spot)
			else:
				kind = "gold"
				p.gold += 30
	ev.append({"e": "ruin", "kind": kind, "at": u.at, "p": u.p})

func _begin(pid: int, ev: Array) -> void:
	for u in units_of(pid):
		var ud := Rules.unit(u.k)
		if u.still == 1:
			u.fort = 1
			if u.hp < 100:
				var o := owner_of(u.at)
				var heal := 20 if o == pid else (10 if o < 0 or not at_war(o, pid) else 0)
				if s.tiles[u.at].t == "desert" and city_at[u.at] < 0: heal /= 2
				u.hp = mini(100, u.hp + heal)
		u.mp = ud.mv
		u.hit = 0
		u.still = 1
		if u.hp >= 100 and u.rest == 1 and _danger(u): u.rest = 0
	look(pid)
	if s.players[pid].human: ev.append({"e": "turn", "turn": s.turn, "p": pid})

func _danger(u: Dictionary) -> bool:
	for i in Hex.within(u.at, 2, w, h):
		if mil_at[i] >= 0 and at_war(U[mil_at[i]].p, u.p): return true
	return false

func _end(ev: Array) -> void:
	var pid: int = s.cur
	Economy.tick(self, pid, ev)
	look(pid)
	s.offers = s.offers.filter(func(o): return o[1] != pid)
	var n: int = s.players.size()
	for k in n:
		s.cur = (s.cur + 1) % n
		if s.cur == 0:
			Victory.round_end(self, ev)
			if s.over: return
			s.turn += 1
		if s.players[s.cur].alive: break
	_begin(s.cur, ev)
	if s.players[pid].alive and cities_of(pid).is_empty() and s.turn > 12 and units_of(pid).filter(func(x): return x.k == "settler").is_empty():
		## Never founded a city and can't any more.
		s.players[pid].alive = false
		for u in units_of(pid).duplicate(): remove_unit(u)
		Victory.check(self, ev)

func legal() -> String:
	## Used by tests and by save validation.
	var mil := {}
	var civ := {}
	for u in s.units:
		var d: Dictionary = civ if Rules.unit(u.k).has("civil") else mil
		if d.has(u.at): return "two units on tile %d" % u.at
		d[u.at] = 1
		if u.hp <= 0 or u.hp > 100: return "unit health %d" % u.hp
		if not s.players[u.p].alive: return "unit of a fallen player"
	for c in s.cities:
		if c.pop < 1 or c.hp < 1 or c.hp > 100: return "city %s is broken" % c.n
		if s.tiles[c.at].o != c.id: return "city %s lost its own tile" % c.n
	for p in s.players:
		if p.gold < 0: return "negative gold"
	for i in s.tiles.size():
		if s.tiles[i].o >= 0 and not C.has(s.tiles[i].o): return "tile of a missing city"
		if mil_at[i] >= 0 and (not U.has(mil_at[i]) or U[mil_at[i]].at != i): return "stale unit index"
	return ""
