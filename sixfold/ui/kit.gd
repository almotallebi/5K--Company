class_name Kit
## Colours, type and shared controls.
const INK := Color("10285c")
const DEEP := Color("0b1d47")
const PANEL := Color("1b3a78")
const WHITE := Color("fbfdff")
const PALE := Color("e3edf8")
const SOFT := Color("c8d6ee")
const MUTE := Color("46597f")
const RED := Color("c93426")
const GREEN := Color("1b6b4c")
static var _art: Dictionary = {}
static var _tex := {}
static var body: Font
static var bold: Font
static var disp: Font

static func setup() -> Theme:
	_art = JSON.parse_string(FileAccess.get_file_as_string("res://data/art.json"))
	body = _face("res://fonts/Figtree.ttf", 500)
	bold = _face("res://fonts/Figtree.ttf", 700)
	disp = _face("res://fonts/ReemKufi.ttf", 600)
	disp.spacing_space = 4
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PopupPanel", box(WHITE))
	for k in ["normal", "hover", "focus", "pressed"]: t.set_stylebox(k, "LineEdit", box(WHITE, 10, 12, 8))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", RED)
	var thin := StyleBoxEmpty.new()
	thin.content_margin_left = 0
	thin.content_margin_right = 0
	return t

static func _face(path: String, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

static func tex(k: String, col := Color.WHITE, scale := 3.0) -> Texture2D:
	var id := "%s%s%.1f" % [k, col.to_html(false), scale]
	if not _tex.has(id):
		var img := Image.new()
		img.load_svg_from_string(String(_art[k]).replace("#COLOR", "#" + col.to_html(false)), scale)
		img.generate_mipmaps()
		_tex[id] = ImageTexture.create_from_image(img)
	return _tex[id]

static func box(c: Color, r := 12, px := 14, py := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s

static func label(t: String, size := 15, col := INK, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 1)
	if font != null: l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(t: String, kind := "red", cb := Callable()) -> Button:
	var b := Button.new()
	b.text = t
	var bg: Color = {"red": RED, "white": WHITE, "pale": PALE, "panel": PANEL, "line": Color(0, 0, 0, 0)}[kind]
	var fg: Color = WHITE if kind in ["red", "panel", "line"] else INK
	for st in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var s := box(bg, 10, 16, 8)
		if st == "pressed": s.bg_color = bg.darkened(0.15) if kind != "line" else Color(1, 1, 1, 0.15)
		if st == "disabled": s.bg_color = Color(bg, 0.4) if kind != "line" else bg
		if kind == "line":
			s.set_border_width_all(2)
			s.border_color = WHITE
		b.add_theme_stylebox_override(st, s)
	var f := box(Color(0, 0, 0, 0), 12)
	f.set_border_width_all(3)
	f.border_color = WHITE if kind != "white" and kind != "pale" else RED
	f.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", f)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.7))
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", 16)
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_NONE if OS.has_feature("mobile") else Control.FOCUS_ALL
	if cb.is_valid(): b.pressed.connect(cb)
	return b

static func icon_button(ic: String, tip: String, cb: Callable, kind := "white") -> Button:
	var b := button("", kind, cb)
	b.icon = tex("icon_" + ic, WHITE if kind in ["red", "panel", "line"] else INK)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st)
		s.content_margin_left = 10
		s.content_margin_right = 10
	return b

static func pic(k: String, size: Vector2, col := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(k, col)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = size
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func panel(col := WHITE, child: Control = null, r := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(col, r))
	if child != null: p.add_child(child)
	return p

static func col(gap := 8, kids: Array = []) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in kids: v.add_child(k)
	return v

static func row(gap := 8, kids: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for k in kids: h.add_child(k)
	return h

static func grow(c: Control, ratio := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c

static func bar(v: float, c: Color, h := 9, bg := PALE) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.value = clampf(v, 0, 100)
	b.custom_minimum_size = Vector2(30, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", box(bg, 5, 0, 0))
	b.add_theme_stylebox_override("fill", box(c, 5, 0, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func segments(opts: Array, on: int, cb: Callable) -> PanelContainer:
	var g := ButtonGroup.new()
	var r := row(2)
	for i in opts.size():
		var b := button(opts[i], "line")
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = i == on
		b.custom_minimum_size = Vector2(40, 40)
		b.add_theme_font_size_override("font_size", 15)
		for st in ["normal", "hover"]: b.add_theme_stylebox_override(st, box(Color(0, 0, 0, 0), 9, 8, 6))
		for st in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, box(WHITE, 9, 8, 6))
		b.add_theme_color_override("font_pressed_color", INK)
		b.add_theme_color_override("font_hover_pressed_color", INK)
		b.toggled.connect(func(v): if v: cb.call(i))
		r.add_child(grow(b))
	var p := panel(DEEP, r, 12)
	p.add_theme_stylebox_override("panel", box(DEEP, 12, 4, 4))
	return p

static func check(title: String, sub: String, on: bool, cb: Callable) -> Control:
	var c := CheckBox.new()
	c.button_pressed = on
	c.toggled.connect(cb)
	c.text = title + ("\n" + sub if sub != "" else "")
	c.add_theme_font_override("font", body)
	for st in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]: c.add_theme_color_override(st, INK)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]: c.add_theme_stylebox_override(st, box(Color(0, 0, 0, 0), 8, 2, 4))
	var on_img := '<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26"><rect x="1" y="1" width="24" height="24" rx="6" fill="#c93426"/><path d="M7 13l4 4l8-9" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	var off_img := '<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26"><rect x="2" y="2" width="22" height="22" rx="5" fill="#fff" stroke="#46597f" stroke-width="2"/></svg>'
	for a in [["checked", on_img], ["unchecked", off_img]]:
		var img := Image.new()
		img.load_svg_from_string(a[1], 3.0)
		var tx := ImageTexture.create_from_image(img)
		tx.set_size_override(Vector2i(26, 26))
		c.add_theme_icon_override(a[0], tx)
	c.add_theme_constant_override("h_separation", 12)
	c.custom_minimum_size.y = 46
	return c

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
