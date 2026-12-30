extends Control
## Joins the map, the heads-up display and the full screens to the rules.
var game: Game
var me := 0
var map: MapView
var hud: Control
var screen: Control
var toasts: VBoxContainer
var sel := -1            # selected unit
var tile := -1           # selected tile
var aiming := -1
var busy := false
var page := ""
var page_arg: Variant = null
var setup := {"kind": 0, "size": 0, "rivals": 1, "skill": 1, "length": 1, "seed": 0}
var prefs := {"confirm": true, "motion": true, "large": false, "turn": 0, "helped": false}
var _wide := true

func _ready() -> void:
	theme = Kit.setup()
	_load_prefs()
	map = MapView.new()
	map.set_anchors_preset(PRESET_FULL_RECT)
	map.tapped.connect(_tap)
	add_child(map)
	hud = Control.new()
	hud.set_anchors_preset(PRESET_FULL_RECT)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hud)
	screen = Control.new()
	screen.set_anchors_preset(PRESET_FULL_RECT)
	add_child(screen)
	toasts = Kit.col(6)
	toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(toasts)
	setup.seed = _new_seed()
	_apply_prefs()
	resized.connect(_relayout)
	open("menu")

func _new_seed() -> int: return int(Time.get_unix_time_from_system() * 1000) % 900000 + 100000

func _relayout() -> void:
	_wide = size.x >= size.y
	if page != "": open(page, page_arg)
	if game != null: draw_hud()

func safe() -> Vector4:
	## Notches and rounded corners, in our units: left, top, right, bottom.
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var s := Vector2(DisplayServer.window_get_size())
	var r := DisplayServer.get_display_safe_area()
	var k := size.x / s.x
	return Vector4(r.position.x, r.position.y, s.x - r.end.x, s.y - r.end.y).max(Vector4.ZERO) * k

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST: autosave()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if page in ["menu"]: get_tree().quit()
			else: back()

func autosave() -> void:
	if game != null and not busy and not game.s.over and not SaveStore.write("autosave", game, "Autosave"): toast("Autosave failed. Check free space on this device.")

# --- Preferences
func _load_prefs() -> void:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") == OK:
		for k in prefs: prefs[k] = c.get_value("prefs", k, prefs[k])

func set_pref(k: String, v: Variant) -> void:
	prefs[k] = v
	var c := ConfigFile.new()
	for x in prefs: c.set_value("prefs", x, prefs[x])
	c.save("user://settings.cfg")
	_apply_prefs()

func _apply_prefs() -> void:
	map.motion = prefs.motion
	get_window().content_scale_factor = 1.15 if prefs.large else 1.0
	DisplayServer.screen_set_orientation([DisplayServer.SCREEN_SENSOR, DisplayServer.SCREEN_SENSOR_LANDSCAPE, DisplayServer.SCREEN_SENSOR_PORTRAIT][prefs.turn])

# --- Screens
func open(name_: String, arg: Variant = null) -> void:
	_wide = size.x >= size.y
	if name_ != "": Kit.clear(toasts)
	page = name_
	page_arg = arg
	Kit.clear(screen)
	screen.visible = page != ""
	hud.visible = page == "" and game != null
	map.visible = game != null and page in ["", "over"]
	if page != "": screen.add_child(Screens.build(self, page, arg))

func back() -> void:
	match page:
		"": open("menu")
		"civs", "saves", "settings", "help", "world": open("civs" if page == "world" else "menu")
		"over": open("menu")
		_: close()

func close() -> void:
	open("")
	draw_hud()
	map.refresh()

func toast(t: String, col := Kit.INK) -> void:
	while toasts.get_child_count() > 2:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var l := Kit.label(t, 15, Kit.WHITE, Kit.bold)
	l.add_theme_stylebox_override("normal", Kit.box(col, 10, 14, 7))
	l.size_flags_horizontal = SIZE_SHRINK_CENTER
	if l.get_theme_font("font").get_string_size(t, 0, -1, 15).x > size.x - 80:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = size.x - 60
	toasts.add_child(l)
	_place_toasts()
	var tw := l.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

func _place_toasts() -> void:
	var s := safe()
	toasts.size = Vector2(size.x, 0)
	## Over the map they sit under the top bar. Over a full screen they sit at the bottom.
	toasts.position = Vector2(0, s.y + 60) if page == "" else Vector2(0, size.y - s.w - 14 - toasts.get_combined_minimum_size().y)

# --- Starting and loading
func start() -> void:
	var sizes := ["small", "medium", "large"]
	var g := Game.create({"seed": setup.seed, "kind": WorldGen.KINDS[setup.kind], "size": sizes[setup.size], "skill": setup.skill,
		"length": ["quick", "standard"][setup.length], "civs": ["ashari", "drask", "veyra", "korrum", "illun"].slice(0, setup.rivals + 3)})
	if g == null:
		toast("This seed can't fit that many peoples. Try another.")
		return
	enter(g)
	if not prefs.helped:
		set_pref("helped", true)
		open("help", true)

func enter(g: Game) -> void:
	game = g
	me = 0
	for p in g.s.players:
		if p.human: me = p.id
	sel = -1
	tile = -1
	aiming = -1
	busy = false
	map.world.scale = Vector2.ONE * (1.15 if _wide else 1.0)
	map.show_game(g, me)
	close()
	var us := game.units_of(me)
	var cs := game.cities_of(me)
	if not cs.is_empty(): map.center(cs[0].at, false, Vector2(60, -20) if _wide else Vector2(0, -110))
	elif not us.is_empty(): map.center(us[0].at, false, Vector2(60, -20) if _wide else Vector2(0, -110))
	if game.s.over: open("over")
	elif not next_unit(): draw_hud()

func load_slot(slot: String) -> void:
	var r := SaveStore.read(slot)
	if r.err != "":
		toast(r.err, Kit.RED)
		return
	enter(r.game)
	if r.recovered: toast("That save was damaged, so the one before it was opened.")

# --- Acting
func act(c: Dictionary) -> bool:
	if busy or game == null: return false
	var r := game.apply(c)
	if not r.ok:
		toast(r.err)
		return false
	_show(r.events, true)
	if game.s.over: open("over")
	return true

func civ_name(p: int) -> String: return Rules.civ(game.s.players[p].civ).n

func _show(ev: Array, mine: bool) -> void:
	for e in ev:
		var p: int = e.get("p", -1)
		match e.e:
			"move":
				if p == me or game.vis[me][e.to] == 1: map.slide_unit(e.u, e.from)
			"seen":
				if p == me: map.reveal(e.tiles)
			"hit":
				if p == me or e.foe == me or game.vis[me][e.to] == 1:
					map.pop(e.to, "−%d" % e.deal, Kit.RED)
					if e.take > 0: map.pop(e.from, "−%d" % e.take, Kit.MUTE)
			"died":
				if p == me: toast("You lost %s." % String(Rules.unit(e.k).n), Kit.RED)
			"scattered":
				if p == me: toast("%s drove off your settlers." % civ_name(e.by), Kit.RED)
			"captured":
				if p == me: toast("You took %s." % game.C[e.c].n, Kit.GREEN)
				elif e.from == me: toast("%s took %s." % [civ_name(p), game.C[e.c].n], Kit.RED)
			"founded":
				if p == me: toast("%s is founded." % game.C[e.c].n, Kit.GREEN)
			"ruin":
				if p == me: toast({"gold": "The ruins held 30 gold.", "lore": "The ruins held old knowledge: 15 science.", "map": "The ruins held a map of the land nearby.", "allies": "People of the ruins join you as Warriors.", "landmark": "A landmark! Your first sight of it brings 20 culture."}[e.kind], Kit.GREEN)
			"tech":
				if p == me: toast("You learned %s. Choose what's next." % Rules.tech(e.k).n, Kit.GREEN)
			"built":
				if p == me: toast("%s built %s." % [game.C[e.c].n, String((Rules.d().units.get(e.k, Rules.d().buildings.get(e.k))).n)])
			"starved":
				if p == me: toast("%s is short of food and lost a citizen." % game.C[e.c].n, Kit.RED)
			"stuck":
				if p == me: toast("%s can't finish its project any more." % game.C[e.c].n, Kit.RED)
			"broke":
				if p == me: toast("The treasury is empty. Your units are losing health.", Kit.RED)
			"war":
				if e.q == me: toast("%s declared war on you." % civ_name(p), Kit.RED)
				elif p != me and game.s.players[me].met[p] == 1 and game.s.players[me].met[e.q] == 1: toast("%s and %s are at war." % [civ_name(p), civ_name(e.q)])
			"peace":
				if e.q == me or p == me: toast("Peace with %s." % civ_name(p if e.q == me else e.q), Kit.GREEN)
			"offer":
				if e.q == me: toast("%s offers peace. See Diplomacy." % civ_name(p), Kit.GREEN)
			"fallen":
				if p != me: toast("%s has fallen." % civ_name(p))
			"holding":
				toast("%s 45%% of the land. Eight turns of that wins." % ("You hold" if p == me else civ_name(p) + " holds"), Kit.GREEN if p == me else Kit.RED)
	map.refresh()

func idle() -> Array:
	var a := game.units_of(me).filter(func(u): return u.mp > 0 and u.hit == 0 and u.rest == 0)
	a.sort_custom(func(x, y): return x.id < y.id if (x.k == "settler") == (y.k == "settler") else x.k == "settler")
	return a

func next_unit() -> bool:
	var a := idle()
	if a.is_empty(): return false
	var k := 0
	for i in a.size():
		if a[i].id == sel: k = (i + 1) % a.size()
	pick_unit(a[k])
	return true

func pick_unit(u: Dictionary) -> void:
	sel = u.id
	tile = u.at
	aiming = -1
	see(u.at)
	draw_hud()

func see(i: int) -> void:
	## Keeps a tile clear of the card and the buttons.
	var p := map.world.position + map.at(i) * map.world.scale.x
	var free_ := Rect2(50, 110, size.x - 160, size.y - 170) if _wide else Rect2(50, 110, size.x - 100, size.y - 460)
	if free_.has_point(p) and not (_wide and Rect2(0, size.y - 210, 370, 210).has_point(p)): return
	map.center(i, true, Vector2(60, -20) if _wide else Vector2(0, -110))

func pick_tile(i: int) -> void:
	sel = -1
	tile = i
	aiming = -1
	draw_hud()

func _targets(u: Dictionary) -> Dictionary:
	var out := {}
	for i in Hex.within(u.at, maxi(1, Rules.unit(u.k).rg), game.w, game.h):
		if game.vis[me][i] == 1 and Combat.can(game, u, i) == "": out[i] = 1
	return out

func _tap(i: int) -> void:
	if busy or game.s.over: return
	if sel >= 0 and game.U.has(sel) and game.U[sel].p == me:
		var u: Dictionary = game.U[sel]
		if map.targets.has(i):
			if prefs.confirm and aiming != i:
				aiming = i
				Kit.clear(toasts)
				see(i)
				draw_hud()
			else: attack(i)
			return
		if map.reach.has(i):
			if act({"do": "move", "u": u.id, "to": i}):
				if game.U.has(sel): pick_unit(game.U[sel])
			return
	if game.s.players[me].seen[i] == 0:
		pick_tile(-1)
		return
	## Tapping the same tile again steps through what is on it.
	var here := []
	for a in [game.mil_at[i], game.civ_at[i]]:
		if a >= 0 and (game.vis[me][i] == 1): here.append(a)
	if game.city_at[i] >= 0 and game.C[game.city_at[i]].p == me and tile != i: here = []
	if i == tile:
		var k := here.find(sel)
		if k + 1 < here.size(): return pick_unit(game.U[here[k + 1]])
		return pick_tile(i)
	if here.is_empty(): pick_tile(i)
	else: pick_unit(game.U[here[0]])

func attack(i: int) -> void:
	var id := sel
	aiming = -1
	if act({"do": "attack", "u": id, "to": i}):
		if game.U.has(id): pick_unit(game.U[id])
		else: pick_tile(-1)

func end_turn() -> void:
	if busy: return
	var p: Dictionary = game.s.players[me]
	if p.topic == "" and not Technology.open(game, me).is_empty() and not game.cities_of(me).is_empty():
		open("research")
		return toast("Choose something to research first.")
	for c in game.cities_of(me):
		if c.build == "" and not c.has("wealth"):
			open("city", c.id)
			return toast("%s has nothing to build." % c.n)
	busy = true
	sel = -1
	aiming = -1
	draw_hud()
	_show(game.apply({"do": "end"}).events, true)
	while not game.s.over and not game.s.players[game.s.cur].human:
		await get_tree().process_frame
		_show(AI.take_turn(game), false)
	busy = false
	if game.s.over:
		SaveStore.remove("autosave")
		open("over")
		return
	autosave()
	if not next_unit(): pick_tile(-1)

# --- Heads-up display
func draw_hud() -> void:
	Kit.clear(hud)
	if game == null: return
	map.reach = {}
	map.targets = {}
	map.chosen = tile
	map.aim = aiming
	var u: Dictionary = game.U.get(sel, {})
	if not u.is_empty() and u.p == me and not busy:
		map.chosen = u.at
		map.reach = Movement.reach(game, u)
		map.targets = _targets(u)
	map.refresh()
	var s := safe()
	var w := size.x
	var h := size.y
	var pad := 12.0
	var p: Dictionary = game.s.players[me]
	var b := Economy.budget(game, me)
	var bits := []
	for a in [["gold", str(p.gold), "%+d" % b.net_gold, Kit.RED if b.net_gold < 0 else Kit.MUTE], ["sci", str(b.sci), "a turn", Kit.MUTE], ["cul", str(p.cul), "%+d" % b.cul, Kit.MUTE]]:
		bits.append(Kit.row(4, [Kit.pic("icon_" + a[0], Vector2(18, 18), Kit.INK), Kit.label(a[1], 15, Kit.INK, Kit.bold), Kit.label(a[2], 15, a[3])]))
	var top := Button.new()
	top.tooltip_text = "Resources"
	for st in ["normal", "hover", "pressed", "focus"]: top.add_theme_stylebox_override(st, Kit.box(Kit.WHITE, 10))
	var line := Kit.row(12, bits)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.position = Vector2(12, 10)
	top.add_child(line)
	top.position = Vector2(pad + s.x, pad + s.y)
	top.pressed.connect(open.bind("resources"))
	hud.add_child(top)
	top.size = Vector2(line.get_combined_minimum_size().x + 24, 44)
	var menu := Kit.icon_button("menu", "Game menu", open.bind("menu"))
	menu.position = Vector2(w - 44 - pad - s.z, pad + s.y)
	menu.size = Vector2(44, 44)
	hud.add_child(menu)
	var links := [["sci", "Research", "research"], ["people", "Army", "army"], ["flag", "Diplomacy", "diplomacy"], ["cup", "Victory", "victory"]]
	var bw := 76.0 if _wide else 66.0
	for k in links.size():
		var l: Array = links[k]
		var btn := Kit.button("", "white", open.bind(l[2]))
		var alert: bool = (l[2] == "research" and p.topic == "" and not game.cities_of(me).is_empty() and not Technology.open(game, me).is_empty()) or (l[2] == "diplomacy" and game.s.offers.any(func(o): return o[1] == me))
		var v := Kit.col(0, [Kit.pic("icon_" + l[0], Vector2(20, 20), Kit.RED if alert else Kit.INK), Kit.label(l[1], 13, Kit.RED if alert else Kit.INK, Kit.bold)])
		v.get_child(1).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.set_anchors_preset(PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = MOUSE_FILTER_IGNORE
		btn.add_child(v)
		btn.size = Vector2(bw, 46)
		btn.position = Vector2(w - bw - pad - s.z, 66 + s.y + k * 51) if _wide else Vector2(pad + k * (bw + 5), h - 46 - pad - s.w)
		hud.add_child(btn)
	var e := HexButton.new()
	e.text = "Rivals\nmoving" if busy else "End\nturn %d" % game.s.turn
	e.disabled = busy
	e.size = Vector2(84, 90)
	e.position = Vector2(w - 84 - pad - s.z, h - 90 - pad - s.w)
	e.pressed.connect(end_turn)
	hud.add_child(e)
	var n := idle().size() if not busy else 0
	if n > 0:
		var nb := Kit.button("Next unit (%d)" % n, "white", next_unit)
		hud.add_child(nb)
		nb.size = nb.get_combined_minimum_size()
		nb.position = Vector2(w - 84 - pad - s.z - nb.size.x - 14, h - 44 - pad - s.w) if _wide else Vector2(w - pad - nb.size.x, h - 90 - pad - s.w - 52)
	var c := _card()
	if c != null:
		var cw := minf(330, w - 24) if _wide else w - 24
		## A column pinned to the bottom, so the card grows upward to fit its text.
		var hold := Kit.col(0, [c])
		hold.alignment = BoxContainer.ALIGNMENT_END
		hold.mouse_filter = MOUSE_FILTER_IGNORE
		hold.position = Vector2(pad + s.x, 60 + s.y)
		hold.size = Vector2(cw, h - 60 - s.y - pad - s.w - (0.0 if _wide else 104.0 if n == 0 else 156.0))
		hud.add_child(hold)

func _pc(v: Control) -> PanelContainer: return Kit.panel(Kit.WHITE, v)

func _title(t: String) -> Label: return Kit.label(t, 20, Kit.INK, Kit.disp)

func _card() -> Control:
	if busy: return null
	if aiming >= 0 and game.U.has(sel): return _attack_card(game.U[sel], aiming)
	if sel >= 0 and game.U.has(sel): return _unit_card(game.U[sel])
	if tile >= 0: return _tile_card(tile)
	return null

func _attack_card(u: Dictionary, to: int) -> Control:
	var pv := Combat.preview(game, u, to)
	var foe: String = game.C[pv.target].n if pv.city else Rules.unit(game.U[pv.target].k).n
	var v := Kit.col(6, [_title("%s attack %s" % [Rules.unit(u.k).n, foe])])
	if pv.has("capture"): v.add_child(Kit.label("They can't fight back. You drive them off.", 14, Kit.MUTE, null, true))
	else:
		var end := "%s left with %d" % [foe, pv.left]
		if pv.kills: end = "You take the city" if pv.city else "%s destroyed" % foe
		elif pv.city and pv.left <= 1: end = "Send foot or riders in to take it"
		v.add_child(Kit.row(16, [Kit.label("Deal %d, take %d" % [pv.deal, pv.take], 15, Kit.INK, Kit.bold), Kit.label(end, 14)]))
		var why: Array = pv.helps + pv.hurts
		if pv.take >= u.hp: why.push_front("This attack would destroy your unit")
		if not why.is_empty(): v.add_child(Kit.label(". ".join(why.slice(0, 3)) + ".", 14, Kit.MUTE, null, true))
	v.add_child(Kit.row(8, [Kit.grow(Kit.button("Attack", "red", attack.bind(to))), Kit.grow(Kit.button("Hold", "pale", func():
		aiming = -1
		draw_hud()))]))
	return _pc(v)

func _unit_card(u: Dictionary) -> Control:
	var ud := Rules.unit(u.k)
	var head := Kit.row(8, [Kit.pic("unit_" + MapView.GLYPH[u.k], Vector2(34, 36), Color(Rules.civ(game.s.players[u.p].civ).color)), Kit.grow(_title(ud.n)), Kit.label("%d health" % u.hp, 14, Kit.INK if u.hp > 50 else Kit.RED, Kit.bold)])
	var v := Kit.col(6, [head])
	if ud.atk > 0: v.add_child(Kit.label("Attack %d, defence %d%s%s" % [ud.atk, ud.def, ", range 2" if ud.rg > 1 else "", ", dug in" if u.fort == 1 else ""], 14))
	if u.p != me:
		v.add_child(Kit.label("%s. %s" % [civ_name(u.p), "At war with you" if game.at_war(me, u.p) else "At peace with you"], 14, Kit.MUTE))
		return _pc(v)
	v.add_child(Kit.label(ud.d, 14, Kit.MUTE, null, true))
	var acts := Kit.row(8)
	if u.k == "settler":
		var why := game.can_found(u)
		var b := Kit.button("Found city" if why == "" else why, "red", act_then.bind({"do": "found", "u": u.id}))
		b.disabled = why != ""
		acts.add_child(Kit.grow(b))
	if u.mp > 0 and u.hit == 0:
		var up := game.can_upgrade(u)
		if up == "": acts.add_child(Kit.grow(Kit.button("To %s, %d gold" % [Rules.unit(ud.up).n, game.upgrade_cost(u)], "pale", act_then.bind({"do": "upgrade", "u": u.id}))))
		acts.add_child(Kit.grow(Kit.button("Rest", "pale", func():
			if act({"do": "rest", "u": u.id}) and not next_unit(): pick_tile(-1))))
	else: v.add_child(Kit.label("Finished for this turn.", 14))
	if acts.get_child_count() > 0: v.add_child(acts)
	return _pc(v)

func act_then(c: Dictionary) -> void:
	if act(c):
		if c.do == "found":
			tile = game.C.values()[-1].at
			sel = -1
			open("city", game.city_at[tile])
			return
		draw_hud()

static func yields(y: Dictionary) -> HBoxContainer:
	var r := Kit.row(10)
	for k in Economy.Y:
		if y.get(k, 0) != 0: r.add_child(Kit.row(3, [Kit.pic("icon_" + k, Vector2(17, 17), Kit.INK), Kit.label(str(y[k]), 15, Kit.INK, Kit.bold)]))
	return r

func _tile_card(i: int) -> Control:
	var t: Dictionary = game.s.tiles[i]
	var cid: int = game.city_at[i]
	if cid >= 0:
		var c: Dictionary = game.C[cid]
		var v := Kit.col(6, [Kit.row(8, [Kit.grow(_title(c.n)), Kit.label("%d citizens" % c.pop if c.pop > 1 else "1 citizen", 14, Kit.INK, Kit.bold)])])
		if c.p != me:
			v.add_child(Kit.label("%s%s. City strength %d, health %d." % [civ_name(c.p), ", capital" if c.cap == c.p else "", Combat.city_strength(game, c) / 100, c.hp], 14, Kit.MUTE, null, true))
			return _pc(v)
		var y := Economy.city_yield(game, c)
		v.add_child(yields(y))
		v.add_child(Kit.label("Building %s" % name_of(c.build) if c.build != "" else "Nothing being built", 14, Kit.MUTE))
		v.add_child(Kit.button("Open city", "red", open.bind("city", cid)))
		return _pc(v)
	var nm: String = Rules.terrain(t.t).n + (", river" if t.v == 1 else "")
	var v := Kit.col(6, [_title(nm), yields(Economy.tile_yield(game, i, me))])
	var notes := []
	if Economy.res_visible(game, me, t.r): notes.append(String(Rules.d().resources[t.r].n))
	if t.k != "": notes.append(String(Rules.d().works[t.k].n))
	if Rules.terrain(t.t).def > 0: notes.append("+%d%% defence" % Rules.terrain(t.t).def)
	if t.x == 1: notes.append("Ruins to explore")
	if t.x == 2: notes.append("A landmark no one has reached")
	var o := game.owner_of(i)
	if o >= 0: notes.append("%s land" % civ_name(o))
	if not notes.is_empty(): v.add_child(Kit.label(". ".join(notes) + ".", 14, Kit.MUTE, null, true))
	var k := Economy.work_for(game, i, me)
	if k != "":
		var wk: Dictionary = Rules.d().works[k]
		var b := Kit.button("Build %s, %d gold" % [String(wk.n).to_lower(), wk.cost], "red", act_then.bind({"do": "improve", "t": i}))
		b.disabled = game.s.players[me].gold < wk.cost
		v.add_child(b)
	return _pc(v)

static func name_of(k: String) -> String: return Rules.d().units.get(k, Rules.d().buildings.get(k, {"n": ""})).n
