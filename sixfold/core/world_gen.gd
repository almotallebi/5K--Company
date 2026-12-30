class_name WorldGen
## Turns a seed and settings into a map. The same input always gives the same map.
const KINDS := ["continents", "islands", "river", "highlands"]
const LAND := {"continents": 50, "islands": 38, "river": 62, "highlands": 58}

static func _hash(x: int, y: int, k: int) -> float:
	var n := (x * 374761393 + y * 668265263 + k * 1274126177) & 0xffffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

static func _noise(x: float, y: float, k: int) -> float:
	var xi := int(floorf(x))
	var yi := int(floorf(y))
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_hash(xi, yi, k), _hash(xi + 1, yi, k), fx)
	var b := lerpf(_hash(xi, yi + 1, k), _hash(xi + 1, yi + 1, k), fx)
	return lerpf(a, b, fy)

static func _rank(vals: Array, pct: int) -> float:
	var s := vals.duplicate()
	s.sort()
	return s[clampi(s.size() * pct / 100, 0, s.size() - 1)]

static func generate(seed_value: int, kind: String, w: int, h: int, players: int) -> Dictionary:
	var best := {}
	for attempt in 14:
		var m := _build(seed_value * 31 + attempt * 7919, kind, w, h)
		m.starts = _starts(m, players)
		if m.starts.size() < players: continue
		_balance(m)
		m.spread = spread(m)
		if best.is_empty() or m.spread < best.spread: best = m
		if best.spread <= 15: break
	return best

static func _build(sd: int, kind: String, w: int, h: int) -> Dictionary:
	var rng := Rng.new(sd)
	var k := rng.below(100000)
	var n := w * h
	var freq := 0.34 if kind == "islands" else 0.17
	var elev := []
	for i in n:
		var c := i % w
		var r := i / w
		var x := c + (r & 1) * 0.5
		var e := _noise(x * freq, r * freq, k) * 0.7 + _noise(x * freq * 2.3, r * freq * 2.3, k + 1) * 0.3
		var edge := minf(minf(c, w - 1 - c) / (w * 0.16), minf(r, h - 1 - r) / (h * 0.16))
		e -= maxf(0.0, 1.0 - edge) * (0.34 if kind != "river" else 0.22)
		if kind == "continents": e -= maxf(0.0, 0.16 - absf(float(c) / w - 0.5)) * 1.1
		if c == 0 or r == 0 or c == w - 1 or r == h - 1: e -= 1.0
		elev.append(e)
	var sea := _rank(elev, 100 - LAND[kind])
	var tiles := []
	var ridge := []
	var wet := []
	for i in n:
		var c := i % w
		var r := i / w
		ridge.append(1.0 - absf(_noise(c * 0.28, r * 0.28, k + 5) * 2.0 - 1.0) + _noise(c * 0.9, r * 0.9, k + 6) * 0.25)
		wet.append(_noise(c * 0.2, r * 0.2, k + 9) * 0.75 + _noise(c * 0.7, r * 0.7, k + 10) * 0.25)
	var land := []
	for i in n:
		if elev[i] > sea: land.append(i)
	var ridges := []
	var wets := []
	for i in land:
		ridges.append(ridge[i])
		wets.append(wet[i])
	var mt := _rank(ridges, 78 if kind == "highlands" else 90)
	var dry := _rank(wets, 20)
	var fst := _rank(wets, 60)
	for i in n:
		var t := "ocean"
		if elev[i] > sea:
			if ridge[i] > mt: t = "mountain"
			elif wet[i] < dry: t = "desert"
			elif wet[i] > fst and rng.below(100) < 72: t = "forest"
			else: t = "grass"
		tiles.append({"t": t, "r": "", "v": 0, "k": "", "o": -1, "x": 0})
	var m := {"w": w, "h": h, "tiles": tiles}
	_water(m)
	_rivers(m, elev, rng, kind)
	for i in n:
		var t: Dictionary = tiles[i]
		if t.t == "grass":
			var near_river: bool = t.v == 1
			for j in Hex.neighbors(i, w, h):
				if tiles[j].v == 1: near_river = true
			if (near_river and rng.below(100) < 45) or rng.below(100) < 14: t.t = "fertile"
	var rs: Dictionary = Rules.d().resources
	for i in n:
		var t: Dictionary = tiles[i]
		if rng.below(100) < (26 if not Rules.terrain(t.t).has("water") else 14):
			var fit := []
			for key in rs:
				if t.t in rs[key].on: fit.append(key)
			if not fit.is_empty(): t.r = rng.pick(fit)
	land.sort()
	var spots := land.duplicate()
	rng.shuffle(spots)
	var ruins := maxi(4, n / 55)
	var marks := maxi(2, n / 150)
	for i in spots:
		if ruins + marks <= 0: break
		if tiles[i].r != "" or tiles[i].v == 1: continue
		if marks > 0:
			tiles[i].x = 2
			marks -= 1
		else:
			tiles[i].x = 1
			ruins -= 1
	return m

static func _water(m: Dictionary) -> void:
	var seen := {}
	for i in m.tiles.size():
		if m.tiles[i].t != "ocean" or seen.has(i): continue
		var comp := [i]
		seen[i] = 1
		var q := 0
		while q < comp.size():
			for j in Hex.neighbors(comp[q], m.w, m.h):
				if m.tiles[j].t == "ocean" and not seen.has(j):
					seen[j] = 1
					comp.append(j)
			q += 1
		if comp.size() <= 5:
			for j in comp: m.tiles[j].t = "lake"
	for i in m.tiles.size():
		if m.tiles[i].t != "ocean": continue
		for j in Hex.neighbors(i, m.w, m.h):
			if not Rules.terrain(m.tiles[j].t).has("water"):
				m.tiles[i].t = "coast"
				break

static func _rivers(m: Dictionary, elev: Array, rng: Rng, kind: String) -> void:
	var src := []
	for i in m.tiles.size():
		if not Rules.terrain(m.tiles[i].t).has("water"): src.append(i)
	src.sort_custom(func(a, b): return elev[a] > elev[b] if elev[a] != elev[b] else a < b)
	src = src.slice(0, maxi(6, src.size() / 4))
	rng.shuffle(src)
	var want: int = m.tiles.size() / 130 + 1
	for start in src:
		if want <= 0: break
		if m.tiles[start].v == 1: continue
		## Shortest way to the sea that prefers falling ground.
		var cost := {start: 0.0}
		var prev := {}
		var open := [start]
		var goal := -1
		while not open.is_empty():
			var bi := 0
			for q in open.size():
				if cost[open[q]] < cost[open[bi]]: bi = q
			var i: int = open.pop_at(bi)
			if Rules.terrain(m.tiles[i].t).has("water") or m.tiles[i].v == 1:
				goal = i
				break
			for j in Hex.neighbors(i, m.w, m.h):
				var nc: float = cost[i] + 1.0 + maxf(0.0, elev[j] - elev[i]) * 14.0 + _hash(i, j, 3) * 1.6
				if not cost.has(j) or nc < cost[j] - 0.0001:
					cost[j] = nc
					prev[j] = i
					if not open.has(j): open.append(j)
		if goal < 0: continue
		var path := []
		var i: int = goal
		while prev.has(i):
			i = prev[i]
			path.append(i)
		if path.size() < 3: continue
		for j in path:
			m.tiles[j].v = 1
			if m.tiles[j].t == "mountain" and j != start: m.tiles[j].t = "grass"
			elif m.tiles[j].t == "desert" and kind == "river": m.tiles[j].t = "grass"
		want -= 1

static func start_score(m: Dictionary, i: int) -> int:
	var s := 0
	for j in Hex.within(i, 2, m.w, m.h):
		var t: Dictionary = m.tiles[j]
		var y := Economy.raw_yield(t)
		var near := 2 if Hex.dist(i, j, m.w) <= 1 else 1
		s += (y.food * 3 + y.prod * 3 + y.gold * 2) * near + (3 if t.v == 1 else 0)
	return s

static func _starts(m: Dictionary, players: int) -> Array:
	## Connected land first, so nobody begins alone on a rock.
	var comp := {}
	var sizes := []
	for i in m.tiles.size():
		if comp.has(i) or Rules.terrain(m.tiles[i].t).has("water"): continue
		var q := [i]
		comp[i] = sizes.size()
		var p := 0
		while p < q.size():
			for j in Hex.neighbors(q[p], m.w, m.h):
				if not comp.has(j) and not Rules.terrain(m.tiles[j].t).has("water"):
					comp[j] = sizes.size()
					q.append(j)
			p += 1
		sizes.append(q.size())
	var cand := []
	for i in m.tiles.size():
		var t: String = m.tiles[i].t
		if t == "mountain" or t == "desert" or Rules.terrain(t).has("water"): continue
		if sizes[comp[i]] < 16: continue
		var land := 0
		for j in Hex.within(i, 2, m.w, m.h):
			if not Rules.terrain(m.tiles[j].t).has("water"): land += 1
		if land < 9: continue
		cand.append([start_score(m, i), i])
	cand.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	cand = cand.slice(0, maxi(players * 8, cand.size() * 3 / 5))
	if cand.is_empty(): return []
	var best := []
	var best_gap := -1
	for f in mini(10, cand.size()):
		var got := [cand[f][1]]
		var gap := 999
		while got.size() < players:
			var pick := -1
			var pv := -1
			for c in cand:
				var dmin := 999
				for g in got: dmin = mini(dmin, Hex.dist(c[1], g, m.w))
				if dmin > pv:
					pv = dmin
					pick = c[1]
			if pv < 5: break
			gap = mini(gap, pv)
			got.append(pick)
		if got.size() == players and gap > best_gap:
			best_gap = gap
			best = got
	return best

static func _balance(m: Dictionary) -> void:
	for i in m.starts:
		m.tiles[i].x = 0
		m.tiles[i].r = ""
		if m.tiles[i].t == "forest": m.tiles[i].t = "grass"
	for pass_no in 12:
		var lo := -1
		var hi := 0
		for i in m.starts:
			hi = maxi(hi, start_score(m, i))
			if lo < 0 or start_score(m, i) < start_score(m, lo): lo = i
		if start_score(m, lo) * 100 >= hi * 88: return
		var done := false
		for j in Hex.within(lo, 2, m.w, m.h):
			var t: Dictionary = m.tiles[j]
			if j == lo or t.r != "" or t.x != 0: continue
			if t.t == "desert": t.t = "grass"
			elif t.t in ["grass", "fertile"]: t.r = "grain"
			elif t.t == "forest": t.r = "game"
			elif t.t in ["coast", "lake"]: t.r = "fish"
			elif t.t == "mountain": t.r = "stone"
			else: continue
			done = true
			break
		if not done: return

static func spread(m: Dictionary) -> int:
	## Gap between the richest and poorest start, in percent.
	var lo := 1 << 30
	var hi := 1
	for i in m.starts:
		var s := start_score(m, i)
		lo = mini(lo, s)
		hi = maxi(hi, s)
	return (hi - lo) * 100 / hi
