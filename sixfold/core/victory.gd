class_name Victory
## Who is winning and when it is over. Science, culture and economic victories are not built yet.
const LAND_WIN := 45
const HOLD := 8
const LAND_CONQUEST := 33

static func land_share(g: Game, pid: int) -> int:
	return g.land_of(pid) * 100 / maxi(1, g.land_total)

static func score(g: Game, pid: int) -> int:
	var p: Dictionary = g.s.players[pid]
	if not p.alive: return 0
	var v: int = g.land_of(pid) + p.known.size() * 6 + p.cul / 25
	for c in g.cities_of(pid): v += 8 + c.pop * 3
	return v

static func capitals(g: Game, pid: int) -> Array:
	## [held, needed] for conquest: capitals of rivals still alive.
	var held := 0
	var need := 0
	for q in g.s.players:
		if q.id == pid or not q.alive or q.cap < 0: continue
		need += 1
		if g.C[q.cap].p == pid: held += 1
	return [held, need]

static func progress(g: Game, pid: int) -> Dictionary:
	var c := capitals(g, pid)
	var sh := land_share(g, pid)
	var caps: int = 100 if c[1] == 0 else c[0] * 100 / c[1]
	return {"conquest": (caps * 2 + mini(100, sh * 100 / LAND_CONQUEST)) / 3 if c[0] > 0 or c[1] == 0 else 0,
		"territory": mini(100, sh * 100 / LAND_WIN), "hold": g.s.players[pid].hold, "share": sh, "caps": c}

static func fallen(g: Game, pid: int, ev: Array) -> void:
	var p: Dictionary = g.s.players[pid]
	if not p.alive or not g.cities_of(pid).is_empty(): return
	if p.cap < 0: return
	p.alive = false
	for u in g.units_of(pid).duplicate(): g.remove_unit(u)
	g.s.offers = g.s.offers.filter(func(o): return not pid in o)
	ev.append({"e": "fallen", "p": pid})
	check(g, ev)

static func _win(g: Game, pid: int, how: String, ev: Array) -> void:
	g.s.over = true
	g.s.winner = pid
	g.s.how = how
	ev.append({"e": "over", "p": pid, "how": how})

static func check(g: Game, ev: Array) -> void:
	if g.s.over: return
	var alive := []
	for p in g.s.players:
		if p.alive: alive.append(p.id)
	if alive.size() == 1: return _win(g, alive[0], "conquest", ev)
	for pid in alive:
		var c := capitals(g, pid)
		if c[1] > 0 and c[0] == c[1] and land_share(g, pid) >= LAND_CONQUEST: return _win(g, pid, "conquest", ev)
		if g.s.players[pid].hold >= HOLD: return _win(g, pid, "territory", ev)
	var human: Array = g.s.players.filter(func(p): return p.human)
	if not human.is_empty() and not human[0].alive:
		return _win(g, leader(g), "defeat", ev)

static func leader(g: Game) -> int:
	var best := -1
	var bv := -1
	for p in g.s.players:
		if p.alive and score(g, p.id) > bv:
			bv = score(g, p.id)
			best = p.id
	return best

static func round_end(g: Game, ev: Array) -> void:
	for p in g.s.players:
		var on: bool = p.alive and land_share(g, p.id) >= LAND_WIN
		p.hold = p.hold + 1 if on else 0
		if on and p.hold == 1: ev.append({"e": "holding", "p": p.id})
	check(g, ev)
	if not g.s.over and g.s.turn >= g.s.last: _win(g, leader(g), "score", ev)
