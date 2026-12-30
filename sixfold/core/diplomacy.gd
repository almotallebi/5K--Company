class_name Diplomacy
## War and peace. Trade, alliances and trust are not built yet.
const CALM := 10   # no wars before this turn
const TRUCE := 12  # turns after a peace

static func power(g: Game, pid: int) -> int:
	var v := 0
	for u in g.units_of(pid):
		var ud := Rules.unit(u.k)
		v += (ud.atk + ud.def) * (100 + u.hp) / 200
	return v + g.cities_of(pid).size() * 8

static func can_war(g: Game, a: int, b: int) -> String:
	if a == b or not g.s.players[b].alive: return "They are gone"
	if g.s.players[a].met[b] == 0: return "You haven't met"
	if g.at_war(a, b): return "Already at war"
	if g.s.turn < CALM: return "No wars before turn %d" % CALM
	if g.s.turn < g.s.players[a].truce[b]: return "Truce until turn %d" % g.s.players[a].truce[b]
	return ""

static func declare(g: Game, a: int, b: int, ev: Array) -> void:
	_status(g, a, b, 1)
	g.s.players[a].since[b] = g.s.turn
	g.s.players[b].since[a] = g.s.turn
	ev.append({"e": "war", "p": a, "q": b})

static func _status(g: Game, a: int, b: int, v: int) -> void:
	g.s.players[a].war[b] = v
	g.s.players[b].war[a] = v

static func make_peace(g: Game, a: int, b: int, ev: Array) -> void:
	_status(g, a, b, 0)
	for x in [[a, b], [b, a]]: g.s.players[x[0]].truce[x[1]] = g.s.turn + TRUCE
	g.s.offers = g.s.offers.filter(func(o): return not (a in o and b in o))
	ev.append({"e": "peace", "p": a, "q": b})
	## Armies left inside the other's land go home.
	for pr in [[a, b], [b, a]]:
		for u in g.units_of(pr[0]):
			if g.owner_of(u.at) == pr[1] and u.k != "scout": g.send_home(u)

static func answer(g: Game, me: int, from: int) -> Dictionary:
	## Would `me` accept peace from `from`? Says why.
	var p: Dictionary = g.s.players[me]
	var mind: Dictionary = Rules.d().minds[Rules.civ(p.civ).mind]
	var mine := power(g, me)
	var theirs := power(g, from)
	var turns: int = g.s.turn - p.since[from]
	var v := (theirs - mine) * 100 / maxi(1, mine) + turns * 4 - int(mind.war * 45)
	if turns < 4: return {"yes": false, "why": "The war has only begun."}
	if v > 0:
		return {"yes": true, "why": "They are losing ground." if theirs > mine else "They are tired of this war."}
	return {"yes": false, "why": "They think they are winning." if mine > theirs else "They still want your land."}
