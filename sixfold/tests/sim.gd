extends SceneTree
## Rivals play whole games. Usage: godot --headless -s tests/sim.gd -- first count [size] [length] [skills like 0,2]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0]) if a.size() > 0 else 1
	var count := int(a[1]) if a.size() > 1 else 3
	var size := a[2] if a.size() > 2 else "small"
	var length := a[3] if a.size() > 3 else "standard"
	var skills := (a[4] if a.size() > 4 else "").split(",", false)
	var kinds := WorldGen.KINDS
	var bad := 0
	for n in count:
		var sd := first + n
		var t0 := Time.get_ticks_msec()
		var all := ["ashari", "drask", "veyra", "korrum", "illun"]
		var civs := all.slice(0, 4)
		if not skills.is_empty(): civs = [all[sd % 5], all[sd % 5], all[(sd + 2) % 5], all[(sd + 2) % 5]]
		var sk := {}
		for i in civs.size():
			if not skills.is_empty(): sk[i] = int(skills[(i + sd / 5) % skills.size()])
		var g := Game.create({"seed": sd, "kind": kinds[sd % 4], "size": size, "length": length, "human": -1, "civs": civs, "skills": sk})
		if g == null:
			print("FAIL seed %d: no world" % sd)
			bad += 1
			continue
		var worst := 0
		var tally := {"war": 0, "captured": 0, "founded": 0, "fallen": 0, "tech": 0, "died": 0}
		while not g.s.over and g.s.turn <= g.s.last + 1:
			var t := Time.get_ticks_msec()
			for e in AI.take_turn(g):
				if tally.has(e.e): tally[e.e] += 1
				if e.e == "tech" and g.s.players[e.p].known.size() == 14 and not tally.has("alltech"): tally.alltech = g.s.turn
			worst = maxi(worst, Time.get_ticks_msec() - t)
			var l := g.legal()
			if l != "":
				print("FAIL seed %d turn %d: %s" % [sd, g.s.turn, l])
				bad += 1
				break
		if not g.s.over:
			print("FAIL seed %d never ended" % sd)
			bad += 1
		var sc := []
		for q in g.s.players: sc.append("%s%s:%d/%dc/%dt" % [q.civ, ("*%d" % q.skill) if not skills.is_empty() else "", Victory.score(g, q.id), g.cities_of(q.id).size(), q.known.size()])
		print("GAME seed=%d kind=%s turn=%d how=%s win=%s skill=%d worst=%dms total=%dms %s %s" % [sd, g.s.kind, g.s.turn, g.s.how, g.s.players[g.s.winner].civ if g.s.winner >= 0 else "-", g.s.players[g.s.winner].skill if g.s.winner >= 0 else -1, worst, Time.get_ticks_msec() - t0, JSON.stringify(tally), " ".join(sc)])
	quit(1 if bad > 0 else 0)
