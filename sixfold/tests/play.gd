extends SceneTree
## Drives the real interface with taps and takes pictures.
## Usage: xvfb-run godot --path . -s tests/play.gd --resolution 1688x780 -- outdir [turns]
var m: Control
var out := ""
var shots := 0

func shot(n: String) -> void:
	## Drawing is off between pictures to save time. Needs --fixed-fps 60; remove if particles are added.
	await create_timer(0.6).timeout
	RenderingServer.render_loop_enabled = true
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, shots, n])
	shots += 1
	RenderingServer.render_loop_enabled = false

func tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p * root.get_final_transform().get_scale().x
		e.global_position = e.position
		root.push_input(e)
		await process_frame

func tap_tile(i: int) -> void:
	await tap(m.map.world.position + m.map.at(i) * m.map.world.scale.x)

func press(text: String) -> bool:
	for b in m.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text.begins_with(text) or b.tooltip_text == text or b.find_children("*", "Label", true, false).any(func(l): return l.text == text)):
			var par: Node = b.get_parent()
			while par != null:
				if par is ScrollContainer: par.ensure_control_visible(b)
				par = par.get_parent()
			await process_frame
			await process_frame
			await tap(b.get_global_rect().get_center())
			await process_frame
			return true
	print("MISSING BUTTON: " + text)
	return false

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var turns := int(a[1]) if a.size() > 1 else 25
	SaveStore.root = "user://play_saves_%s/" % out.get_file()
	for x in SaveStore.list(): SaveStore.remove(x.slot)
	m = load("res://ui/main.tscn").instantiate()
	root.add_child(m)
	m.prefs.helped = true
	m.setup.seed = 481516
	await shot("menu")
	await press("New game")
	await shot("civs")
	await press("Play as Ashari")
	await shot("world")
	await press("Create world")
	await shot("start")
	var g: Game = m.game
	if g == null:
		print("NO GAME STARTED")
		quit(1)
		return
	await press("Found city")
	print("cities after tapping Found city: ", g.cities_of(0).size())
	if m.page == "city":
		await shot("city_first")
		await press("Warriors")
	await press("Research")
	await press("Writing")
	await shot("research")
	await press("Learn")
	## Move a unit by tapping it and then a dot.
	var sc: Dictionary = g.units_of(0).filter(func(u): return u.k == "scout")[0]
	m.pick_unit(sc)
	await create_timer(0.4).timeout
	var from: int = sc.at
	var far := -1
	for i in m.map.reach:
		if m.map.on_screen(i): far = i
	await tap_tile(far)
	print("scout moved by tap: ", sc.at != from)
	await shot("moved")
	## Then play on: the player's decisions come from the rival planner, ends come from the button.
	for t in turns:
		if g.s.over: break
		if m.page != "": m.close()
		_plan(g)
		m.close()
		await press("End")
		while m.busy: await process_frame
		if t == turns / 2: await shot("mid")
	m.close()
	await shot("late")
	## Two fingers apart should zoom in.
	var z0: float = m.map.world.scale.x
	var k: float = root.get_final_transform().get_scale().x
	for i in 2:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.pressed = true
		t.position = Vector2(150 + i * 60, 180) * k
		root.push_input(t)
	var d := InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(290, 180) * k
	root.push_input(d)
	for i in 2:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = Vector2(150, 180) * k
		root.push_input(t)
	await process_frame
	print("pinch zooms: ", m.map.world.scale.x > z0 * 1.2)
	m.map.world.scale = Vector2.ONE * z0
	## A staged fight, to check the preview against the result through real taps.
	var me_u: Dictionary = {}
	var spot := -1
	for u in g.units_of(0):
		if Rules.unit(u.k).atk < 10 or g.afloat(u): continue
		for j in g.nb(u.at):
			if g.mil_at[j] < 0 and g.civ_at[j] < 0 and g.city_at[j] < 0 and not Rules.terrain(g.s.tiles[j].t).has("water"):
				me_u = u
				spot = j
	if spot >= 0 and not g.s.over:
		g.s.players[0].war[1] = 1
		g.s.players[1].war[0] = 1
		var foe := g.add_unit("rider", 1, spot)
		me_u.mp = 2
		me_u.hit = 0
		g.look(0)
		m.pick_unit(me_u)
		await create_timer(0.5).timeout
		await tap_tile(spot)
		var pv := Combat.preview(g, me_u, spot)
		await shot("attack")
		await press("Attack")
		await shot("struck")
		print("fight matched its preview: ", foe.hp == 100 - pv.deal and me_u.hp <= 100 - pv.take)
	if not g.cities_of(0).is_empty():
		m.open("city", g.cities_of(0)[0].id)
		await shot("city")
	for p in ["army", "diplomacy", "resources", "victory", "settings"]:
		m.open(p)
		await shot(p)
	m.open("saves")
	await press("Save this game")
	await shot("saves")
	m.open("help")
	await shot("help")
	var turn: int = g.s.turn
	m.open("saves")
	await press("Load")
	print("loaded turn matches: ", m.game.s.turn == turn, "; legal: ", m.game.legal() == "")
	if not m.game.s.over:
		m.game.s.over = true
		m.game.s.winner = 0
		m.game.s.how = "territory"
	m.open("over")
	await shot("over")
	for x in SaveStore.list(): SaveStore.remove(x.slot)
	quit()

func _plan(g: Game) -> void:
	var ai := AI.new()
	ai.g = g
	ai.me = 0
	ai.p = g.s.players[0]
	ai.mind = Rules.d().minds["expansionist"]
	ai.skill = 1
	ai._scan()
	ai._talk()
	ai._learn()
	ai._sites()
	for u in g.units_of(0).duplicate():
		if u.k == "settler" and g.U.has(u.id): ai._settle(u)
	ai._pick_target()
	var army := g.units_of(0).filter(func(u): return not Rules.unit(u.k).has("civil") and u.k != "scout")
	for u in army:
		if not g.s.over and g.U.has(u.id): ai._fight(u)
	ai._station(army)
	for u in g.units_of(0).duplicate():
		if g.U.has(u.id) and u.k == "scout": ai._explore(u)
	ai._cities()
	ai._spend()
