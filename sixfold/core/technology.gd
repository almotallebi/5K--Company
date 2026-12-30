class_name Technology
## Research: what can be learned, what it costs, and adding science to it.

static func can(g: Game, pid: int, k: String) -> bool:
	var known: Array = g.s.players[pid].known
	if k in known: return false
	for r in Rules.tech(k).req:
		if not r in known: return false
	if Rules.tech(k).era > 0:
		var n := 0
		for t in known:
			if Rules.tech(t).era == Rules.tech(k).era - 1: n += 1
		if n < 2: return false
	return true

static func cost(g: Game, _pid: int, k: String) -> int:
	return Rules.tech(k).cost

static func open(g: Game, pid: int) -> Array:
	return Rules.d().techs.keys().filter(func(k): return can(g, pid, k))

static func add(g: Game, pid: int, sci: int, ev: Array) -> void:
	var p: Dictionary = g.s.players[pid]
	p.sci += sci
	if p.topic != "" and p.sci >= cost(g, pid, p.topic):
		p.sci -= cost(g, pid, p.topic)
		p.known.append(p.topic)
		ev.append({"e": "tech", "k": p.topic, "p": pid})
		p.topic = ""
	if p.topic == "": p.sci = mini(p.sci, 40)
