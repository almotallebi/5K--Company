class_name Movement
## Where units may stand, what a step costs, and routes over known ground.

static func can_stand(g: Game, u: Dictionary, i: int) -> bool:
	var t: String = g.s.tiles[i].t
	var ud := Rules.unit(u.k)
	var known: Array = g.s.players[u.p].known
	if ud.has("boat"):
		if t == "ocean": return "navigation" in known
		return t == "coast" or (g.city_at[i] >= 0 and g.C[g.city_at[i]].p == u.p)
	if t == "ocean": return "navigation" in known
	if t == "coast" or t == "lake": return "sailing" in known
	return true

static func allowed(g: Game, u: Dictionary, i: int) -> bool:
	## Terrain plus borders: at peace, armies stay out of other people's land.
	if not can_stand(g, u, i): return false
	var c: int = g.city_at[i]
	if c >= 0 and g.C[c].p != u.p: return false
	var o: int = g.owner_of(i)
	if o >= 0 and o != u.p and u.k != "scout" and not g.at_war(o, u.p):
		return g.owner_of(u.at) == o
	return true

static func vacant(g: Game, u: Dictionary, i: int) -> bool:
	if Rules.unit(u.k).has("civil"):
		return g.civ_at[i] < 0 and (g.mil_at[i] < 0 or g.U[g.mil_at[i]].p == u.p)
	return g.mil_at[i] < 0 and (g.civ_at[i] < 0 or g.U[g.civ_at[i]].p == u.p)

static func passable(g: Game, u: Dictionary, i: int) -> bool:
	var m: int = g.mil_at[i]
	if m >= 0 and g.U[m].p != u.p: return false
	var c: int = g.civ_at[i]
	return c < 0 or g.U[c].p == u.p

static func step_cost(g: Game, u: Dictionary, i: int) -> int:
	return Rules.terrain(g.s.tiles[i].t).cost

static func stops(g: Game, u: Dictionary, i: int) -> bool:
	## Rivers and enemy soldiers both end a move.
	var t: Dictionary = g.s.tiles[i]
	if t.v == 1 and g.s.tiles[u.at].v == 0 and not Rules.unit(u.k).has("boat") and not "engineering" in g.s.players[u.p].known: return true
	if Rules.terrain(t.t).has("water") != Rules.terrain(g.s.tiles[u.at].t).has("water") and not Rules.unit(u.k).has("boat"): return true
	if u.k == "scout": return false
	for j in g.nb(i):
		var m: int = g.mil_at[j]
		if m >= 0 and g.U[m].p != u.p and g.vis[u.p][j] == 1 and g.at_war(g.U[m].p, u.p) and Rules.unit(g.U[m].k).atk > 0: return true
	return false

static func reach(g: Game, u: Dictionary) -> Dictionary:
	## tile -> movement left after arriving. Only tiles the unit can stop on.
	var out := {}
	if u.mp <= 0: return out
	var best := {u.at: u.mp}
	var open := [u.at]
	var full: int = Rules.unit(u.k).mv
	while not open.is_empty():
		var bi := 0
		for q in open.size():
			if best[open[q]] > best[open[bi]]: bi = q
		var i: int = open.pop_at(bi)
		var mp: int = best[i]
		if mp <= 0: continue
		for j in g.nb(i):
			if g.s.players[u.p].seen[j] == 0 or not allowed(g, u, j) or not passable(g, u, j): continue
			var c := step_cost(g, u, j)
			if c > mp and not (i == u.at and u.mp == full): continue
			var left := maxi(0, mp - c)
			if left > 0 and stops(g, u, j): left = 0
			if best.has(j) and best[j] >= left: continue
			best[j] = left
			if not open.has(j): open.append(j)
	for i in best:
		if i != u.at and vacant(g, u, i): out[i] = best[i]
	return out

static func route(g: Game, u: Dictionary, goals: Dictionary, limit := 400) -> Array:
	## Cheapest known way to any goal tile. Goals themselves may be occupied.
	var cost := {u.at: 0}
	var prev := {}
	var buckets := [[u.at]]
	var b := 0
	while b < buckets.size() and b < limit:
		var q := 0
		while q < buckets[b].size():
			var i: int = buckets[b][q]
			q += 1
			if cost[i] != b: continue
			if goals.has(i) and i != u.at:
				var path := [i]
				while prev[path[-1]] != u.at: path.append(prev[path[-1]])
				path.reverse()
				return path
			for j in g.nb(i):
				if g.s.players[u.p].seen[j] == 0: continue
				if not goals.has(j):
					if not allowed(g, u, j): continue
					var m: int = g.mil_at[j]
					if m >= 0 and g.vis[u.p][j] == 1 and g.U[m].p != u.p: continue
				var nc: int = b + step_cost(g, u, j)
				if cost.has(j) and cost[j] <= nc: continue
				cost[j] = nc
				prev[j] = i
				while buckets.size() <= nc: buckets.append([])
				buckets[nc].append(j)
		b += 1
	return []
