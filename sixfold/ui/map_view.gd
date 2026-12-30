class_name MapView
extends Control
## The hex map: drawing, panning, pinch and wheel zoom, and taps. Holds no rules.
signal tapped(tile: int)
const R := 33.0
const DX := 57.2
const DY := 49.5
var g: Game
var me := 0
var world := Node2D.new()
var ground := Node2D.new()
var over := Node2D.new()
var reach := {}
var targets := {}
var chosen := -1
var aim := -1
var fresh := {}       # tile -> time it was revealed
var slide := {}       # unit id -> [from, start time]
var motion := true
var _press := Vector2.ZERO
var _down := false
var _drag := false
var _touch := {}
var _pinch := 0.0

func _ready() -> void:
	clip_contents = true
	add_child(world)
	world.add_child(ground)
	world.add_child(over)
	for n in [ground, over]: n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ground.draw.connect(_draw_ground)
	over.draw.connect(_draw_over)
	set_process(false)

func show_game(game: Game, pid: int) -> void:
	g = game
	me = pid
	fresh = {}
	slide = {}
	refresh()

func refresh() -> void:
	ground.queue_redraw()
	over.queue_redraw()

func at(i: int) -> Vector2:
	var r := i / g.w
	return Vector2((i % g.w) * DX + (r & 1) * DX / 2.0, r * DY)

func tile_at(p: Vector2) -> int:
	var q := (p - world.position) / world.scale.x
	var best := -1
	var bd := R * R
	var rr := int(roundf(q.y / DY))
	for r in range(maxi(0, rr - 1), mini(g.h, rr + 2)):
		var c := int(roundf((q.x - (r & 1) * DX / 2.0) / DX))
		if c < 0 or c >= g.w: continue
		var d := q.distance_squared_to(at(r * g.w + c))
		if d < bd:
			bd = d
			best = r * g.w + c
	return best

func center(i: int, smooth := true, shift := Vector2.ZERO) -> void:
	var to := _clamp(size / 2.0 + shift - at(i) * world.scale.x)
	if smooth and motion: create_tween().tween_property(world, "position", to, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else: world.position = to

func on_screen(i: int) -> bool:
	return Rect2(Vector2(60, 60), size - Vector2(120, 140)).has_point(world.position + at(i) * world.scale.x)

func _clamp(p: Vector2) -> Vector2:
	var ext := Vector2(g.w * DX, g.h * DY) * world.scale.x
	var out := p
	for a in 2: out[a] = clampf(p[a], minf(size[a] * 0.5 - ext[a], 0.0) , size[a] * 0.5)
	return out

func zoom(f: float, about: Vector2) -> void:
	if g == null: return
	var z := clampf(world.scale.x * f, 0.45, 2.2)
	var k := z / world.scale.x
	world.position = about + (world.position - about) * k
	world.scale = Vector2(z, z)
	world.position = _clamp(world.position)

func _input(e: InputEvent) -> void:
	## Two fingers zoom. One finger arrives below as a mouse event.
	if g == null or not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		if e.pressed: _touch[e.index] = e.position
		else: _touch.erase(e.index)
		if _touch.size() == 2:
			_drag = true
			_pinch = _touch.values()[0].distance_to(_touch.values()[1])
	elif e is InputEventScreenDrag and _touch.has(e.index):
		_touch[e.index] = e.position
		if _touch.size() == 2:
			var a: Vector2 = _touch.values()[0]
			var b: Vector2 = _touch.values()[1]
			var d := a.distance_to(b)
			if _pinch > 0 and d > 0: zoom(d / _pinch, (a + b) / 2.0)
			_pinch = d
			get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if g == null: return
	if e is InputEventMagnifyGesture: zoom(e.factor, e.position)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom(1.1, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom(1.0 / 1.1, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_down = true
				_drag = _touch.size() > 1
			else:
				if _down and not _drag:
					var t := tile_at(e.position)
					if t >= 0: tapped.emit(t)
				_down = false
	elif e is InputEventMouseMotion and _down and _touch.size() < 2:
		if not _drag and e.position.distance_to(_press) > 10: _drag = true
		if _drag: world.position = _clamp(world.position + e.relative)

func reveal(tiles: Array) -> void:
	if not motion: return
	for i in tiles: fresh[i] = Time.get_ticks_msec()
	set_process(true)

func slide_unit(id: int, from: int) -> void:
	if not motion: return
	slide[id] = [from, Time.get_ticks_msec()]
	set_process(true)

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	for i in fresh.keys():
		if now - fresh[i] > 420: fresh.erase(i)
	for i in slide.keys():
		if now - slide[i][1] > 180: slide.erase(i)
	refresh()
	if fresh.is_empty() and slide.is_empty(): set_process(false)

func pop(i: int, text: String, col: Color) -> void:
	var l := Kit.label(text, 20, Kit.WHITE, Kit.bold)
	l.add_theme_stylebox_override("normal", Kit.box(col, 8, 8, 2))
	l.position = world.position + at(i) * world.scale.x + Vector2(-20, -52)
	add_child(l)
	var t := create_tween()
	if motion: t.tween_property(l, "position:y", l.position.y - 18, 0.7)
	else: t.tween_interval(0.7)
	t.tween_property(l, "modulate:a", 0.0, 0.25)
	t.tween_callback(l.queue_free)

static func hex(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 6: out.append(c + Vector2(sin(PI / 3 * i), -cos(PI / 3 * i)) * r)
	return out

func _draw_ground() -> void:
	if g == null: return
	var seen: Array = g.s.players[me].seen
	var vis: PackedByteArray = g.vis[me]
	var now := Time.get_ticks_msec()
	var blank := Kit.tex("tile_unknown")
	## Rows are drawn top to bottom so each tile's edge sits under the next row.
	for i in g.s.tiles.size():
		var p := at(i)
		var rect := Rect2(p - Vector2(30, 36), Vector2(60, 76))
		if seen[i] == 0:
			ground.draw_texture_rect(blank, rect, false)
			continue
		var t: Dictionary = g.s.tiles[i]
		ground.draw_texture_rect(Kit.tex("tile_%s_%d" % [t.t, (i * 7 + i / g.w * 3) % 3]), rect, false)
	for i in g.s.tiles.size():
		if seen[i] == 0 or g.s.tiles[i].v == 0: continue
		var p := at(i)
		var links := 0
		for j in g.nb(i):
			if seen[j] == 1 and (g.s.tiles[j].v == 1 or Rules.terrain(g.s.tiles[j].t).has("water")):
				if g.s.tiles[j].v == 0 and links > 1: continue
				links += 1
				var m := (p + at(j)) / 2.0
				ground.draw_line(p, m, Kit.INK, 11, true)
		ground.draw_circle(p, 5.5, Kit.INK)
	for i in g.s.tiles.size():
		if seen[i] == 0 or g.s.tiles[i].v == 0: continue
		var p := at(i)
		var links := 0
		for j in g.nb(i):
			if seen[j] == 1 and (g.s.tiles[j].v == 1 or Rules.terrain(g.s.tiles[j].t).has("water")):
				if g.s.tiles[j].v == 0 and links > 1: continue
				links += 1
				ground.draw_line(p, (p + at(j)) / 2.0, Color("8fdbe4"), 7, true)
		ground.draw_circle(p, 3.5, Color("8fdbe4"))
	for i in g.s.tiles.size():
		if seen[i] == 0: continue
		var t: Dictionary = g.s.tiles[i]
		var p := at(i)
		if t.k != "" : ground.draw_texture_rect(Kit.tex("work_" + t.k), Rect2(p + Vector2(-18, -8), Vector2(36, 36)), false)
		if t.x == 1: ground.draw_texture_rect(Kit.tex("ruin"), Rect2(p - Vector2(19, 20), Vector2(38, 38)), false)
		elif t.x == 2: ground.draw_texture_rect(Kit.tex("mark"), Rect2(p - Vector2(19, 20), Vector2(38, 38)), false)
		if Economy.res_visible(g, me, t.r): ground.draw_texture_rect(Kit.tex("res_" + t.r), Rect2(p + Vector2(3, -28), Vector2(21, 21)), false)
		if vis[i] == 0: ground.draw_colored_polygon(hex(p, R), Color(0.063, 0.157, 0.361, 0.42))
		if fresh.has(i):
			var a: float = 1.0 - clampf((now - fresh[i]) / 420.0, 0, 1)
			ground.draw_texture_rect(blank, Rect2(p - Vector2(30, 36), Vector2(60, 76)), false, Color(1, 1, 1, a))

func _draw_over() -> void:
	if g == null: return
	var seen: Array = g.s.players[me].seen
	var vis: PackedByteArray = g.vis[me]
	for i in g.s.tiles.size():
		var o := g.owner_of(i)
		if seen[i] == 0 or o < 0: continue
		var p := at(i)
		var pts := hex(p, 29.5)
		var c: int = i % g.w
		var r: int = i / g.w
		var od: int = r & 1
		var ns := [[c + od, r - 1], [c + 1, r], [c + od, r + 1], [c + od - 1, r + 1], [c - 1, r], [c + od - 1, r - 1]]
		var cl := Color(Rules.civ(g.s.players[o].civ).color)
		for k in 6:
			var n: Array = ns[k]
			if n[0] >= 0 and n[0] < g.w and n[1] >= 0 and n[1] < g.h and g.owner_of(n[1] * g.w + n[0]) == o: continue
			## Your border is solid. Others are dashed, so colour is never the only sign.
			if o == me: over.draw_line(pts[k], pts[(k + 1) % 6], cl, 4.5, true)
			else: over.draw_dashed_line(pts[k], pts[(k + 1) % 6], cl, 4.5, 8.0, true, true)
	for i in reach:
		over.draw_circle(at(i), 8.5, Kit.INK)
		over.draw_circle(at(i), 6.5, Color.WHITE)
	for i in targets: _ring(i, Kit.RED, 5)
	if chosen >= 0: _ring(chosen, Color.WHITE, 4)
	if aim >= 0: _ring(aim, Color.WHITE, 3)
	var now := Time.get_ticks_msec()
	for c in g.s.cities:
		if seen[c.at] == 0: continue
		var p := at(c.at)
		over.draw_texture_rect(Kit.tex("city_%d" % STYLE[g.s.players[c.p].civ], Color(Rules.civ(g.s.players[c.p].civ).color)), Rect2(p + Vector2(-29, -28), Vector2(58, 46)), false)
	for u in g.s.units:
		if vis[u.at] == 0 and u.p != me: continue
		var p := at(u.at)
		if slide.has(u.id): p = at(slide[u.id][0]).lerp(p, smoothstep(0.0, 1.0, (now - slide[u.id][1]) / 180.0))
		var civil: bool = Rules.unit(u.k).has("civil")
		var sz := Vector2(44, 46)
		if g.city_at[u.at] >= 0:
			sz *= 0.62
			p += Vector2(20 if not civil else -20, -14)
		elif civil and g.mil_at[u.at] >= 0:
			sz *= 0.62
			p += Vector2(-18, 14)
		var tint := Color.WHITE if u.p != me or g.s.cur != me or u.mp > 0 else Color(0.72, 0.76, 0.86)
		over.draw_texture_rect(Kit.tex("unit_" + GLYPH[u.k], Color(Rules.civ(g.s.players[u.p].civ).color)), Rect2(p - sz / 2, sz), false, tint)
		if g.afloat(u): over.draw_arc(p + Vector2(0, 14), 17, 0.25, PI - 0.25, 12, Color.WHITE, 3, true)
		if u.hp < 100: _health(p + Vector2(0, 21 * sz.x / 44.0), u.hp, 28)
	var f := Kit.bold
	for c in g.s.cities:
		if seen[c.at] == 0: continue
		var p := at(c.at) + Vector2(0, 19)
		var cl := Color(Rules.civ(g.s.players[c.p].civ).color)
		var tw := f.get_string_size(c.n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var bw := tw + 33
		var sb := Kit.box(Kit.WHITE, 6, 0, 0)
		sb.set_border_width_all(2)
		sb.border_color = cl
		over.draw_style_box(sb, Rect2(p.x - bw / 2, p.y, bw, 20))
		over.draw_circle(Vector2(p.x - bw / 2 + 12, p.y + 10), 8.5, cl)
		var ps := str(c.pop)
		over.draw_string(f, Vector2(p.x - bw / 2 + 12 - f.get_string_size(ps, 0, -1, 12).x / 2, p.y + 14.5), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		over.draw_string(f, Vector2(p.x - bw / 2 + 25, p.y + 14.5), c.n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Kit.INK)
		if c.hp < 100: _health(p + Vector2(0, 24), c.hp, bw - 8)

const STYLE := {"ashari": 0, "veyra": 1, "korrum": 2, "drask": 4, "illun": 5}
const GLYPH := {"settler": "settler", "scout": "scout", "warrior": "club", "spearman": "spear", "archer": "bow", "rider": "horse", "swordsman": "sword", "catapult": "siege", "galley": "boat"}

func _ring(i: int, c: Color, w: float) -> void:
	var h := hex(at(i), 28)
	h.append(h[0])
	over.draw_polyline(h, c, w, true)

func _health(p: Vector2, hp: int, w: float) -> void:
	over.draw_style_box(Kit.box(Kit.DEEP, 3, 0, 0), Rect2(p.x - w / 2, p.y, w, 6))
	over.draw_style_box(Kit.box(Color("7be0a6") if hp > 50 else Color("ff8a70"), 2, 0, 0), Rect2(p.x - w / 2 + 1, p.y + 1, maxf(2, (w - 2) * hp / 100.0), 4))
