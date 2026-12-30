class_name TechTree
extends Control
## The research tree: topics in columns, with lines to what they need.
var m: Control
var look := ""
var _w := 160.0

func _spot(k: String) -> Rect2:
	var t := Rules.tech(k)
	var step := (custom_minimum_size.x - _w) / 3.0
	return Rect2(t.x * step, 24 + t.y * 57, _w, 50)

func fill() -> void:
	var known: Array = m.game.s.players[m.me].known
	var topic: String = m.game.s.players[m.me].topic
	for a in [["Ancient era", 0.0], ["Classical era", (custom_minimum_size.x - _w) / 3.0 * 2]]:
		var l := Kit.label(a[0], 14, Kit.SOFT, Kit.bold)
		l.position = Vector2(a[1], 0)
		add_child(l)
	for k in Rules.d().techs:
		var kind := "panel"
		if k == topic: kind = "red"
		elif Technology.can(m.game, m.me, k): kind = "white"
		var b := Kit.button(Rules.tech(k).n, kind, m.open.bind("research", k))
		if k in known:
			for st in ["normal", "hover", "pressed"]: b.get_theme_stylebox(st).bg_color = Kit.GREEN
			b.icon = Kit.tex("icon_check", Kit.WHITE) if Kit._art.has("icon_check") else null
		if k == look:
			for st in ["normal", "hover", "pressed"]:
				b.get_theme_stylebox(st).set_border_width_all(3)
				b.get_theme_stylebox(st).border_color = Color("5cc4d6")
		var r := _spot(k)
		b.position = r.position
		b.size = r.size
		add_child(b)

func _draw() -> void:
	for k in Rules.d().techs:
		for q in Rules.tech(k).req:
			var a := _spot(q)
			var b := _spot(k)
			var p := Vector2(a.end.x, a.get_center().y)
			var e := Vector2(b.position.x, b.get_center().y)
			var c := Curve2D.new()
			c.add_point(p, Vector2.ZERO, Vector2(24, 0))
			c.add_point(e, Vector2(-24, 0), Vector2.ZERO)
			draw_polyline(c.tessellate(), Color("6f8fc9"), 3, true)
