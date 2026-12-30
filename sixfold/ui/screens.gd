class_name Screens
## Full screens. Each function reads the game and sends commands back through main.
static var _city_scroll := 0

static func build(m: Control, page: String, arg: Variant) -> Control:
	var root := ColorRect.new()
	root.color = Kit.INK if page != "over" else Color(0.063, 0.157, 0.361, 0.82)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var s: Vector4 = m.safe()
	var box := MarginContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in [["left", 16 + s.x], ["top", 6 + s.y], ["right", 16 + s.z], ["bottom", 14 + s.w]]: box.add_theme_constant_override("margin_" + k[0], int(k[1]))
	root.add_child(box)
	var body: Control
	match page:
		"menu": body = menu(m)
		"civs": body = civs(m)
		"world": body = world(m)
		"city": body = city(m, arg)
		"research": body = research(m, arg)
		"army": body = army(m)
		"diplomacy": body = diplomacy(m)
		"resources": body = resources(m)
		"victory": body = victory(m)
		"settings": body = settings(m)
		"saves": body = saves(m, arg)
		"help": body = help(m, arg == true)
		"over": body = over(m)
	if page == "menu":
		var pic := MenuArt.new()
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(pic)
		root.move_child(pic, 0)
	box.add_child(body)
	return root

static func frame(m: Control, title: String, body: Control, note := "", extra: Control = null) -> Control:
	var head := Kit.row(4, [Kit.icon_button("back", "Back", m.back, "line")])
	for st in ["normal", "hover", "pressed"]: head.get_child(0).add_theme_stylebox_override(st, Kit.box(Color(0, 0, 0, 0), 8, 10, 8))
	head.add_child(Kit.label(title, 26, Kit.WHITE, Kit.disp))
	var gap := Control.new()
	head.add_child(Kit.grow(gap))
	if note != "" and m._wide: head.add_child(Kit.label(note, 15, Kit.SOFT))
	if extra != null: head.add_child(extra)
	var v := Kit.col(6, [head])
	if note != "" and not m._wide: v.add_child(Kit.label(note, 15, Kit.SOFT, null, true))
	v.add_child(Kit.scroll(body))
	return v

static func grid(cols: int, kids: Array, gap := 12) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	for k in kids: g.add_child(Kit.grow(k))
	return g

static func menu(m: Control) -> Control:
	var v := Kit.col(8, [Kit.label("Sixfold", 56, Kit.WHITE, Kit.disp), Kit.label("Raise a civilization, one tile at a time.", 15, Kit.SOFT)])
	if m.game != null and not m.game.s.over:
		v.add_child(Kit.button("Back to turn %d" % m.game.s.turn, "red", m.close))
	else:
		var a := SaveStore.list().filter(func(x): return x.slot == "autosave" and not x.bad)
		if not a.is_empty(): v.add_child(Kit.button("Continue: %s turn %d" % [(a[0].city + ",") if a[0].city != "" else "", a[0].turn], "red", m.load_slot.bind("autosave")))
	v.add_child(Kit.button("New game", "white", m.open.bind("civs")))
	v.add_child(Kit.row(8, [Kit.grow(Kit.button("Saved games", "line", m.open.bind("saves"))), Kit.grow(Kit.button("Settings", "line", m.open.bind("settings")))]))
	v.add_child(Kit.button("How to play", "line", m.open.bind("help")))
	var wrap := MarginContainer.new()
	v.custom_minimum_size.x = 300
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if m._wide else Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER if m._wide else BoxContainer.ALIGNMENT_END
	wrap.add_child(v)
	return wrap

const MINDS := {"expansionist": "Aggressive. Attacks weak borders first.", "trader": "Rich and patient. Prefers coins to wars.", "innovator": "Studies hard and fights late.", "opportunist": "Waits, then joins against whoever is losing.", "defender": "Holds what it has."}

static func civs(m: Control) -> Control:
	var hero := Kit.panel(Kit.WHITE, Kit.col(7, [
		Kit.row(12, [Kit.pic("city_0", Vector2(92, 70), Kit.RED), Kit.col(0, [Kit.label("Ashari", 26, Kit.RED, Kit.disp), Kit.label("River terrace builders", 15, Kit.MUTE)])]),
		Kit.label("Begin with Agriculture. Farms on rivers give 1 more food and 1 production.", 15, Kit.INK, null, true),
		Kit.label("Good for growth, wide borders or a slow siege.", 15, Kit.MUTE, null, true),
		Kit.button("Play as Ashari", "red", m.open.bind("world"))]))
	var list := Kit.col(6, [Kit.label("You may meet", 15, Kit.SOFT, Kit.bold)])
	for c in ["drask", "veyra", "korrum", "illun"]:
		var cv := Rules.civ(c)
		list.add_child(Kit.panel(Kit.PANEL, Kit.row(10, [Kit.pic("city_%d" % MapView.STYLE[c], Vector2(56, 44), Color(cv.color).lightened(0.15)), Kit.col(0, [Kit.label(cv.n, 17, Kit.WHITE, Kit.bold), Kit.label(MINDS[cv.mind], 14, Kit.SOFT, null, true)])])))
	hero.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return frame(m, "Your people", grid(2 if m._wide else 1, [hero, list]))

static func world(m: Control) -> Control:
	var st: Dictionary = m.setup
	var rows := Kit.col(6)
	for a in [["Land", "kind", ["Continents", "Islands", "Great river", "Highlands"]], ["Size", "size", ["Small", "Medium", "Large"]], ["Rivals", "rivals", ["2", "3", "4"]], ["Skill", "skill", ["Settler", "Governor", "Strategist"]], ["Length", "length", ["Quick, 60", "Standard, 120"]]]:
		var seg := Kit.segments(a[2], st[a[1]], func(i): st[a[1]] = i)
		var l := Kit.label(a[0], 15, Kit.WHITE, Kit.bold)
		if m._wide:
			l.custom_minimum_size.x = 64
			rows.add_child(Kit.row(8, [l, Kit.grow(seg)]))
		else: rows.add_child(Kit.col(3, [l, seg]))
	rows.add_child(Kit.label("Higher skill makes rivals plan better. They never get extra resources.", 14, Kit.SOFT, null, true))
	var e := LineEdit.new()
	e.text = str(st.seed)
	e.max_length = 9
	e.custom_minimum_size.y = 44
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.text_changed.connect(func(t): st.seed = absi(int(t)))
	var side := Kit.col(8, [Kit.label("Seed", 15, Kit.WHITE, Kit.bold), Kit.row(8, [Kit.grow(e), Kit.button("New seed", "panel", func():
		st.seed = m._new_seed()
		e.text = str(st.seed))]), Kit.label("The same seed and settings always make the same world.", 14, Kit.SOFT, null, true), Kit.button("Create world", "red", m.start)])
	var g := grid(2 if m._wide else 1, [rows, side], 18)
	rows.size_flags_stretch_ratio = 2.1
	return frame(m, "New world", g)

static func yield_row(k: String, nm: String, v: String, pct: float, c: Color) -> Control:
	var l := Kit.label(nm, 15)
	l.custom_minimum_size.x = 82
	var n := Kit.label(v, 15, Kit.INK, Kit.bold)
	n.custom_minimum_size.x = 30
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Kit.row(8, [Kit.pic("icon_" + k, Vector2(19, 19), Kit.INK), l, Kit.bar(pct, c), n])

static func city(m: Control, cid: int) -> Control:
	var g: Game = m.game
	var c: Dictionary = g.C[cid]
	var y := Economy.city_yield(g, c)
	var left := Kit.col(8, [Kit.label("Each turn", 17, Kit.INK, Kit.bold)])
	for a in [["food", "Food", "%+d" % y.net, y.net * 12, "a9cf62"], ["prod", "Production", str(y.prod), y.prod * 6, "8fa6cc"], ["gold", "Gold", str(y.gold), y.gold * 7, "e0b23c"], ["sci", "Science", str(y.sci), y.sci * 6, "5cc4d6"], ["cul", "Culture", str(y.cul), y.cul * 8, "c93426"]]:
		left.add_child(yield_row(a[0], a[1], a[2], a[3], Color(a[4])))
	var foc := Kit.row(4)
	for k in ["even", "food", "prod", "gold", "sci", "cul"]:
		var on: bool = c.focus == k
		var b := Kit.button("Even", "pale" if not on else "panel") if k == "even" else Kit.icon_button(k, k, Callable(), "pale" if not on else "panel")
		for st in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(st).content_margin_left = 6
			b.get_theme_stylebox(st).content_margin_right = 6
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(func():
			m.act({"do": "focus", "c": cid, "k": k})
			m.open("city", cid))
		foc.add_child(Kit.grow(b))
	left.add_child(Kit.label("Citizens favour", 17, Kit.INK, Kit.bold))
	left.add_child(foc)
	if not c.b.is_empty(): left.add_child(Kit.label("Built: " + ", ".join(c.b.map(func(k): return Rules.building(k).n)) + ".", 14, Kit.MUTE, null, true))
	var right := Kit.col(7)
	if c.build != "":
		var cost := Economy.cost(g, c, c.build)
		var turns := maxi(1, ceili(float(cost - c.prod) / y.prod))
		var price := Economy.buy_cost(g, c)
		var bb := Kit.button("Finish now, %d gold" % price, "pale", func():
			if m.act({"do": "buy", "c": cid}): m.open("city", cid))
		bb.disabled = price > g.s.players[m.me].gold or c.bought == g.s.turn
		right.add_child(Kit.label("Building %s" % m.name_of(c.build), 17, Kit.INK, Kit.bold))
		right.add_child(Kit.bar(c.prod * 100.0 / cost, Kit.RED))
		right.add_child(Kit.label("%d of %d production, %s left" % [mini(c.prod, cost), cost, "1 turn" if turns == 1 else "%d turns" % turns], 14, Kit.MUTE))
		right.add_child(bb)
		right.add_child(Kit.label("Or switch to", 15, Kit.INK, Kit.bold))
	else: right.add_child(Kit.label("What should %s build?" % c.n, 17, Kit.INK, Kit.bold))
	var soon := []
	for k in Rules.d().units.keys() + Rules.d().buildings.keys():
		if k == c.build or k in c.b: continue
		var why := Economy.can_build(g, c, k)
		if why.begins_with("Needs ") and not why in ["Needs 2 citizens", "Needs horses", "Needs iron", "Needs a library"]: continue
		var is_u: bool = Rules.d().units.has(k)
		var d: String = Rules.unit(k).d if is_u else Rules.building(k).d
		var t := maxi(1, ceili(float(Economy.cost(g, c, k) - c.prod) / y.prod))
		var b := Kit.button("", "pale", func():
			if m.act({"do": "build", "c": cid, "k": k}):
				m.close())
		b.disabled = why != ""
		var ic := Kit.pic("unit_" + MapView.GLYPH[k], Vector2(34, 36), Kit.RED) if is_u else Kit.pic("icon_" + {"granary": "food", "monument": "cul", "workshop": "prod", "library": "sci", "barracks": "people", "harbour": "gold", "market": "gold", "walls": "flag", "theatre": "cul", "academy": "sci"}[k], Vector2(26, 26), Kit.RED)
		var line := Kit.row(8, [ic, Kit.col(0, [Kit.label(m.name_of(k), 15, Kit.INK, Kit.bold), Kit.label(why if why != "" else d, 14, Kit.MUTE, null, true)]), Kit.label("1 turn" if t == 1 else "%d turns" % t, 14, Kit.INK, Kit.bold)])
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.get_child(1).alignment = BoxContainer.ALIGNMENT_CENTER
		line.set_anchors_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 8
		line.offset_right = -10
		line.offset_top = 4
		line.offset_bottom = -4
		b.add_child(line)
		b.custom_minimum_size.y = 62
		if why == "": right.add_child(b)
		else: soon.append(b)
	for b in soon: right.add_child(b)
	var kids := [Kit.panel(Kit.WHITE, left), Kit.panel(Kit.WHITE, right)] if m._wide else [Kit.panel(Kit.WHITE, right), Kit.panel(Kit.WHITE, left)]
	for k in kids: k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var grow_in := "not growing" if y.net <= 0 else "next in %d turns" % maxi(1, ceili(float(Economy.box(c.pop) - c.food) / y.net))
	return frame(m, c.n, grid(2 if m._wide else 1, kids), "%d citizens, %s" % [c.pop, grow_in] if c.pop > 1 else "1 citizen, %s" % grow_in)

static func research(m: Control, look: Variant) -> Control:
	var g: Game = m.game
	var p: Dictionary = g.s.players[m.me]
	var sci: int = Economy.budget(g, m.me).sci
	var tree := TechTree.new()
	tree.m = m
	tree.look = look if look is String else p.topic
	tree.custom_minimum_size = Vector2(maxf(m.size.x - 40, 700), 250)
	tree.fill()
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(tree)
	var k: String = tree.look
	var bar := Kit.row(12)
	if k == "": bar.add_child(Kit.grow(Kit.label("Choose what to learn. White topics are ready.", 15, Kit.INK, Kit.bold, true)))
	else:
		var cost := Technology.cost(g, m.me, k)
		var turns := maxi(1, ceili(float(cost - p.sci) / maxi(1, sci)))
		var tl: String = Rules.tech(k).n
		var known: bool = k in p.known
		if known: tl += ", known"
		elif p.topic == k: tl = "Learning %s, %s left" % [tl, "1 turn" if turns == 1 else "%d turns" % turns]
		else: tl += ", %d science" % cost + (", about %d turns" % turns if sci > 0 else "")
		var info := Kit.col(2, [Kit.label(tl, 15, Kit.INK, Kit.bold, true), Kit.label(Rules.tech(k).d, 14, Kit.MUTE, null, true)])
		if p.topic == k: info.add_child(Kit.bar(p.sci * 100.0 / cost, Kit.RED, 7))
		bar.add_child(info)
		if not known and p.topic != k:
			if Technology.can(g, m.me, k):
				bar.add_child(Kit.button("Learn", "red", func():
					m.act({"do": "research", "k": k})
					m.close()))
			else:
				var need: Array = Rules.tech(k).req.filter(func(r): return not r in p.known).map(func(r): return Rules.tech(r).n)
				info.add_child(Kit.label("First: %s" % ", ".join(need) if not need.is_empty() else "First: two Ancient topics", 14, Kit.RED, Kit.bold))
	var v := frame(m, "Research", sc, "%d science a turn" % sci)
	## The tree scrolls by itself, so replace the frame's own scroller with it.
	var holder := v.get_child(v.get_child_count() - 1)
	holder.remove_child(sc)
	v.remove_child(holder)
	holder.queue_free()
	v.add_child(sc)
	v.add_child(Kit.panel(Kit.WHITE, bar))
	return v

static func army(m: Control) -> Control:
	var g: Game = m.game
	var list := Kit.col(6)
	var n := 0
	for u in g.units_of(m.me):
		if not Rules.unit(u.k).has("civil"): n += 1
		var ud := Rules.unit(u.k)
		var nm := Kit.label(ud.n, 16, Kit.INK, Kit.bold)
		var near := ""
		var bd := 99
		for c in g.cities_of(m.me):
			if Hex.dist(c.at, u.at, g.w) < bd:
				bd = Hex.dist(c.at, u.at, g.w)
				near = ("In " if bd == 0 else "Near ") + c.n
		var r := Kit.row(8, [Kit.pic("unit_" + MapView.GLYPH[u.k], Vector2(30, 32), Kit.RED), Kit.col(0, [nm, Kit.label(near, 14, Kit.MUTE)]), Kit.label("%d health" % u.hp, 14, Kit.INK if u.hp > 50 else Kit.RED, Kit.bold)])
		if g.can_upgrade(u) == "" and m._wide: r.add_child(Kit.button("To %s, %d gold" % [Rules.unit(ud.up).n, g.upgrade_cost(u)], "pale", func():
			m.act({"do": "upgrade", "u": u.id})
			m.open("army")))
		r.add_child(Kit.button("Show", "pale", func():
			m.close()
			m.pick_unit(u)))
		var pn := Kit.panel(Kit.WHITE, r)
		pn.add_theme_stylebox_override("panel", Kit.box(Kit.WHITE, 12, 10, 5))
		list.add_child(pn)
	if n == 0: list.add_child(Kit.label("No soldiers yet. Cities can train Warriors from the start.", 15, Kit.WHITE, null, true))
	var free := Economy.free_units(g, m.me)
	return frame(m, "Army", list, "%d fighting units, %d supported free" % [n, free])

static func diplomacy(m: Control) -> Control:
	var g: Game = m.game
	var kids := []
	for q in g.s.players:
		if q.id == m.me or g.s.players[m.me].met[q.id] == 0: continue
		var cv := Rules.civ(q.civ)
		var war := g.at_war(m.me, q.id)
		var v := Kit.col(7, [Kit.row(8, [Kit.pic("city_%d" % MapView.STYLE[q.civ], Vector2(58, 46), Color(cv.color)), Kit.col(0, [Kit.label(cv.n, 22, Kit.INK, Kit.disp), Kit.label("Fallen" if not q.alive else ("At war" if war else "At peace"), 14, Kit.RED if war else Kit.MUTE, Kit.bold)])])])
		if q.alive:
			v.add_child(Kit.label(MINDS[cv.mind], 14, Kit.MUTE, null, true))
			var mine := Diplomacy.power(g, m.me)
			var theirs := Diplomacy.power(g, q.id)
			v.add_child(Kit.label("Their army looks %s yours." % ("stronger than" if theirs * 10 > mine * 13 else ("weaker than" if theirs * 13 < mine * 10 else "about equal to")), 14, Kit.INK, null, true))
			if war:
				var offered: bool = [q.id, m.me] in g.s.offers
				v.add_child(Kit.button("Accept peace" if offered else "Offer peace", "red", func():
					m.act({"do": "peace", "p": q.id})
					m.open("diplomacy")))
				if not offered: v.add_child(Kit.label(Diplomacy.answer(g, q.id, m.me).why, 14, Kit.MUTE, null, true))
			else:
				var why := Diplomacy.can_war(g, m.me, q.id)
				var b := Kit.button("Declare war" if why == "" else why, "pale", func():
					m.act({"do": "war", "p": q.id})
					m.open("diplomacy"))
				b.disabled = why != ""
				v.add_child(b)
		kids.append(Kit.panel(Kit.WHITE, v))
	if kids.is_empty(): return frame(m, "Diplomacy", Kit.label("You haven't met anyone yet. Send your scout further out.", 16, Kit.WHITE, null, true))
	return frame(m, "Diplomacy", grid(mini(kids.size(), 3) if m._wide else 1, kids))

static func resources(m: Control) -> Control:
	var g: Game = m.game
	var p: Dictionary = g.s.players[m.me]
	var b := Economy.budget(g, m.me)
	var t := GridContainer.new()
	t.columns = 5
	t.add_theme_constant_override("h_separation", 14)
	t.add_theme_constant_override("v_separation", 9)
	for h in ["Resource", "Made", "Spent", "Net", "Where it goes"]: t.add_child(Kit.label(h, 14, Kit.MUTE, Kit.bold))
	var topic: String = Rules.tech(p.topic).n if p.topic != "" else "nothing chosen"
	for a in [["Food", b.food, b.eaten, "Citizens eat 2 each. The rest grows cities."], ["Production", b.prod, b.prod, "City projects. Idle cities turn half into gold."],
		["Gold", b.gold, b.buildings + b.units, "%d for buildings, %d for units. You hold %d." % [b.buildings, b.units, p.gold]], ["Science", b.sci, b.sci, "All into %s." % topic], ["Culture", b.cul, 0, "Widens each city's borders and adds to your score."]]:
		t.add_child(Kit.label(a[0], 15, Kit.INK, Kit.bold))
		t.add_child(Kit.label(str(a[1]), 15))
		t.add_child(Kit.label(str(a[2]), 15))
		t.add_child(Kit.label(("%+d" % (a[1] - a[2])) if a[1] != a[2] else "0", 15, Kit.RED if a[1] < a[2] else Kit.INK, Kit.bold))
		var l := Kit.label(a[3], 14, Kit.MUTE, null, true)
		l.custom_minimum_size.x = 90
		t.add_child(l)
	var chips := []
	for r in ["horses", "iron", "stone", "gems"]:
		var q: String = Rules.d().resources[r].get("tech", "")
		var n := Economy.sources(g, m.me, r)
		var d := "%d in your land" % n
		if q != "" and not q in p.known: d = "Unseen until %s" % Rules.tech(q).n
		var use: String = {"horses": "Each supports 2 Riders", "iron": "Each supports 2 Swordsmen", "stone": "Walls cost a third less", "gems": "3 gold when worked"}[r]
		chips.append(Kit.panel(Kit.PANEL, Kit.row(8, [Kit.pic("res_" + r, Vector2(30, 30)), Kit.col(0, [Kit.label(Rules.d().resources[r].n, 15, Kit.WHITE, Kit.bold), Kit.label(d, 14, Kit.SOFT, null, true), Kit.label(use, 14, Kit.SOFT, null, true)])])))
	return frame(m, "Resources", Kit.col(12, [Kit.panel(Kit.WHITE, t), grid(4 if m._wide else 2, chips, 8)]), "%d cities, turn %d of %d" % [g.cities_of(m.me).size(), g.s.turn, g.s.last])

static func victory(m: Control) -> Control:
	var g: Game = m.game
	var v := Kit.col(10)
	var alive: Array = g.s.players.filter(func(p): return p.alive)
	for a in [["Conquest", "Hold every living rival's capital and a third of the land.", "conquest"], ["Territory", "Hold %d%% of the land for %d turns running." % [Victory.LAND_WIN, Victory.HOLD], "territory"]]:
		var bars := Kit.col(3)
		for p in alive:
			var pr := Victory.progress(g, p.id)
			var known: bool = p.id == m.me or g.s.players[m.me].met[p.id] == 1
			var nm := Kit.label("You" if p.id == m.me else (Rules.civ(p.civ).n if known else "Unmet"), 14, Kit.INK, Kit.bold if p.id == m.me else Kit.body)
			nm.custom_minimum_size.x = 62
			var val: String = ("%d%% of the land" % pr.share + (", %d turns held" % pr.hold if pr.hold > 0 else "")) if a[2] == "territory" else "%d of %d capitals" % pr.caps
			bars.add_child(Kit.row(8, [nm, Kit.bar(pr[a[2]], Color(Rules.civ(p.civ).color) if known else Kit.MUTE), Kit.label(val, 14)]))
		v.add_child(Kit.panel(Kit.WHITE, Kit.col(5, [Kit.label(a[0], 20, Kit.INK, Kit.disp), Kit.label(a[1], 14, Kit.MUTE, null, true), bars])))
	v.add_child(Kit.panel(Kit.PANEL, Kit.col(4, [Kit.label("If nobody has won by turn %d, the highest score does" % g.s.last, 16, Kit.WHITE, Kit.bold, true), scores(m)])))
	return frame(m, "Ways to win", v, "Turn %d of %d" % [g.s.turn, g.s.last])

static func scores(m: Control) -> Control:
	var g: Game = m.game
	var ps: Array = g.s.players.duplicate()
	ps.sort_custom(func(a, b): return Victory.score(g, a.id) > Victory.score(g, b.id))
	var v := Kit.col(2)
	for p in ps:
		var known: bool = p.id == m.me or g.s.players[m.me].met[p.id] == 1 or g.s.over
		v.add_child(Kit.row(8, [Kit.grow(Kit.label(("You" if p.id == m.me else (Rules.civ(p.civ).n if known else "Someone you haven't met")) + ("" if p.alive else ", fallen"), 15, Kit.WHITE, Kit.bold if p.id == m.me else Kit.body)), Kit.label(str(Victory.score(g, p.id)), 15, Kit.WHITE, Kit.bold)]))
	return v

static func settings(m: Control) -> Control:
	var p: Dictionary = m.prefs
	var a := Kit.panel(Kit.WHITE, Kit.col(2, [
		Kit.check("Confirm attacks", "Show the result, then ask", p.confirm, func(v): m.set_pref("confirm", v)),
		Kit.check("Movement effects", "Units slide and new tiles glaze over", p.motion, func(v): m.set_pref("motion", v)),
		Kit.check("Large text", "Makes everything on screen bigger", p.large, func(v): m.set_pref("large", v))]))
	var b := Kit.col(8, [Kit.label("Screen turns", 15, Kit.WHITE, Kit.bold), Kit.segments(["Automatic", "Landscape", "Portrait"], p.turn, func(i): m.set_pref("turn", i)), Kit.button("How to play", "line", m.open.bind("help"))])
	return frame(m, "Settings", grid(2 if m._wide else 1, [a, b]))

static func ago(t: float) -> String:
	var d := int(Time.get_unix_time_from_system() - t)
	if d < 90: return "a moment ago"
	if d < 5400: return "%d minutes ago" % (d / 60)
	if d < 129600: return "%d hours ago" % (d / 3600)
	return "%d days ago" % (d / 86400)

static func saves(m: Control, doomed: Variant) -> Control:
	var v := Kit.col(8)
	for x in SaveStore.list():
		var r := Kit.row(8)
		if x.bad: r.add_child(Kit.grow(Kit.label("%s is damaged and can't be opened" % x.title, 15, Kit.RED, Kit.bold, true)))
		else:
			r.add_child(Kit.pic("city_0", Vector2(56, 44), Kit.RED))
			r.add_child(Kit.col(0, [Kit.label(x.title, 16, Kit.INK, Kit.bold, true), Kit.label("Turn %d%s, saved %s" % [x.turn, " in " + x.city if x.city != "" else "", ago(x.at)], 14, Kit.MUTE, null, true)]))
			if doomed != x.slot: r.add_child(Kit.button("Resume" if x.slot == "autosave" else "Load", "red" if x.slot == "autosave" else "pale", m.load_slot.bind(x.slot)))
		if doomed == x.slot:
			r.add_child(Kit.button("Delete", "red", func():
				SaveStore.remove(x.slot)
				m.open("saves")))
			r.add_child(Kit.button("Keep", "pale", m.open.bind("saves")))
		else: r.add_child(Kit.icon_button("x", "Delete this save", m.open.bind("saves", x.slot), "pale"))
		var pn := Kit.panel(Kit.WHITE, r)
		pn.add_theme_stylebox_override("panel", Kit.box(Kit.WHITE, 12, 10, 6))
		v.add_child(pn)
	if v.get_child_count() == 0: v.add_child(Kit.label("No saved games yet. The game saves itself at the start of every turn.", 16, Kit.WHITE, null, true))
	v.add_child(Kit.label("Every save is checked when it opens. If one is damaged, the one before it is used.", 14, Kit.SOFT, null, true))
	var add: Button = null
	if m.game != null and not m.game.s.over:
		add = Kit.button("Save this game", "white", func():
			var id := int(Time.get_unix_time_from_system() * 10)
			var cap: int = m.game.s.players[m.me].cap
			var ok := SaveStore.write("save_%d" % id, m.game, "%s, turn %d" % [m.game.C[cap].n if cap >= 0 else "Before the first city", m.game.s.turn])
			m.open("saves")
			m.toast("Saved." if ok else "Saving failed. Check free space on this device."))
	return frame(m, "Saved games", v, "", add)

static func help(m: Control, first: bool) -> Control:
	var kids := []
	for a in [["settler", "Found a city", "Tap your settlers, then Found city. Then tap tiles inside your borders to build farms, camps and mines with gold."], ["scout", "Look around", "Tap a unit, then a white dot to move there. Ruins hold gifts. Rivers stop an army for the turn."], ["bow", "Fight from good ground", "Tap a red ring to see the exact result before you attack. Forest, mountains and friends beside the target decide fights."], ["club", "Win", "Take every rival capital, hold 45% of the land for 8 turns, or lead on the last turn."]]:
		var tx := Kit.col(2, [Kit.label(a[1], 18, Kit.INK, Kit.disp), Kit.label(a[2], 15, Kit.MUTE, null, true)])
		kids.append(Kit.panel(Kit.WHITE, Kit.row(10, [Kit.pic("unit_" + a[0], Vector2(46, 48), Kit.RED), tx])))
	var g := grid(2 if m._wide else 1, kids, 10)
	var b := Kit.button("Begin" if first else "Done", "red", m.close if m.game != null else m.open.bind("menu"))
	return frame(m, "How to play", Kit.col(12, [g, b]))

static func over(m: Control) -> Control:
	var g: Game = m.game
	var won: bool = g.s.winner == m.me
	var who: String = Rules.civ(g.s.players[g.s.winner].civ).n if g.s.winner >= 0 else ""
	var how: String = {"conquest": "by conquest", "territory": "by holding the land", "score": "with the highest score", "defeat": ""}[g.s.how]
	var line := "You won on turn %d, %s." % [g.s.turn, how] if won else ("Your last city fell on turn %d." % g.s.turn if g.s.how == "defeat" else "%s won on turn %d, %s." % [who, g.s.turn, how])
	var v := Kit.col(10, [Kit.label("Your people endure" if won else "Your story ends here", 32, Kit.WHITE, Kit.disp, true), Kit.label(line, 17, Kit.WHITE, null, true), Kit.panel(Kit.PANEL, scores(m)),
		Kit.row(8, [Kit.grow(Kit.button("New world", "red", m.open.bind("world"))), Kit.grow(Kit.button("Main menu", "white", m.open.bind("menu")))])])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var c := CenterContainer.new()
	v.custom_minimum_size.x = minf(440, m.size.x - 40)
	c.add_child(v)
	return c
