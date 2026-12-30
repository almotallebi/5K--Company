class_name HexButton
extends Button
## The End turn button: one glazed tile.
func _init() -> void:
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]: add_theme_color_override(s, Kit.WHITE)
	add_theme_font_override("font", Kit.bold)
	add_theme_font_size_override("font_size", 16)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL

func _has_point(p: Vector2) -> bool: return p.distance_to(size / 2) < 46

func _draw() -> void:
	var c := size / 2
	var up := 2.0 if button_pressed else 0.0
	draw_colored_polygon(MapView.hex(c + Vector2(0, 4), 44), Kit.DEEP)
	draw_colored_polygon(MapView.hex(c + Vector2(0, up), 44), Kit.MUTE if disabled else Kit.RED)
	var h := MapView.hex(c + Vector2(0, up), 38)
	draw_polyline(PackedVector2Array([h[5].lerp(h[0], 0.15), h[0], h[0].lerp(h[1], 0.85)]), Color(1, 1, 1, 0.55), 2.5, true)
	if has_focus():
		var f := MapView.hex(c, 46)
		f.append(f[0])
		draw_polyline(f, Kit.WHITE, 3, true)
	var font := Kit.bold
	var lines := text.split("\n")
	for i in lines.size():
		var w := font.get_string_size(lines[i], 0, -1, 16).x
		draw_string(font, c + Vector2(-w / 2, -3 + i * 18 + up), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Kit.WHITE)
