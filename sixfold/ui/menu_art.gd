class_name MenuArt
extends Control
## A small glazed world behind the main menu.
const ROWS := ["ooccgffmmgg", "ocgpgffmgdd", "occggpgfgdd", "ooccgggppgd", "oooccggfpgg", "ooooccgffgc", "oooooccggcc", "ooooooccoco"]
const T := {"o": "ocean", "c": "coast", "g": "grass", "p": "fertile", "f": "forest", "m": "mountain", "d": "desert"}

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var wide := size.x >= size.y
	var at := Vector2(size.x * 0.45, 20) if wide else Vector2(-60, 10)
	var k := 1.3 if wide else 1.05
	var spots := {}
	for r in ROWS.size():
		for c in ROWS[r].length():
			var p := at + Vector2(c * MapView.DX + (r & 1) * MapView.DX / 2, r * MapView.DY) * k
			spots[Vector2i(c, r)] = p
			draw_texture_rect(Kit.tex("tile_%s_%d" % [T[ROWS[r][c]], (c * 7 + r * 3) % 3]), Rect2(p - Vector2(30, 36) * k, Vector2(60, 76) * k), false)
	for a in [["city_0", Vector2i(3, 1), "c93426"], ["city_4", Vector2i(9, 1), "a85a12"], ["city_1", Vector2i(5, 4), "6d3fa0"]]:
		if not spots.has(a[1]): continue
		draw_texture_rect(Kit.tex(a[0], Color(a[2])), Rect2(spots[a[1]] - Vector2(40, 36) * k, Vector2(80, 64) * k), false)
	for a in [["unit_bow", Vector2i(4, 2), "c93426"], ["unit_horse", Vector2i(8, 2), "a85a12"], ["unit_boat", Vector2i(4, 5), "6d3fa0"]]:
		draw_texture_rect(Kit.tex(a[0], Color(a[2])), Rect2(spots[a[1]] - Vector2(24, 26) * k, Vector2(48, 50) * k), false)
	if not wide: draw_rect(Rect2(0, size.y * 0.5, size.x, size.y * 0.5), Kit.INK)
	else: draw_rect(Rect2(0, 0, size.x * 0.42, size.y), Kit.INK)
