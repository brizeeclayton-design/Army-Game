class_name Look
extends RefCounted
## Fonts, colours and small builders shared by every screen.

const INK := Color("f1f1e4")
const DIM := Color("b4b8a2")
const PANEL := Color("1b1f16")
const RAISED := Color("333b28")
const GOLD := Color("f2c230")
const BAD := Color("ff8a6b")
static var body: Font = preload("res://assets/fonts/BarlowSemiCondensed-Medium.ttf")
static var bold: Font = preload("res://assets/fonts/BarlowSemiCondensed-Bold.ttf")
static var stencil: Font = preload("res://assets/fonts/SairaStencilOne-Regular.ttf")

static func flat(c: Color, r := 6, pad := 10, lip := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	if lip:
		s.border_width_bottom = lip
		s.border_color = c.darkened(.35)
	return s
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", flat(Color(PANEL, .95), 10, 16))
	for k in [["normal", RAISED], ["hover", RAISED.lightened(.12)], ["pressed", GOLD], ["hover_pressed", GOLD.lightened(.1)], ["disabled", Color(RAISED, .35)]]:
		var s := flat(k[1], 6, 10, 3)
		s.content_margin_top = 7
		s.content_margin_bottom = 7
		t.set_stylebox(k[0], "Button", s)
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.set_border_width_all(2)
	f.border_color = INK
	f.set_corner_radius_all(6)
	t.set_stylebox("focus", "Button", f)
	t.set_font("font", "Button", bold)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(k, "Button", INK)
	for k in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", Color("211a05"))
	t.set_color("font_disabled_color", "Button", Color(INK, .35))
	t.set_stylebox("slider", "HSlider", flat(Color("454d38"), 4, 4))
	t.set_stylebox("grabber_area", "HSlider", flat(GOLD.darkened(.25), 4, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(GOLD, 4, 4))
	t.set_stylebox("panel", "TooltipPanel", flat(PANEL, 6, 10))
	t.set_font_size("font_size", "TooltipLabel", 16)
	return t
static func label(s: String, size := 18, c := INK, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 60
	return l
static func button(s: String, f: Callable, size := 18, toggle := false) -> Button:
	var b := Button.new()
	b.text = s
	b.add_theme_font_size_override("font_size", size)
	b.toggle_mode = toggle
	b.pressed.connect(f)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 40
	return b
static func primary(s: String, f: Callable, size := 24) -> Button:
	var b := button(s, f, size)
	b.custom_minimum_size.y = 56
	for k in [["normal", GOLD], ["hover", GOLD.lightened(.2)], ["pressed", GOLD.darkened(.2)], ["disabled", Color(GOLD, .25)]]:
		b.add_theme_stylebox_override(k[0], flat(k[1], 8, 12, 4))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color("211a05"))
	b.add_theme_font_override("font", stencil)
	return b
static func entry(text: String, hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.add_theme_font_size_override("font_size", 22)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("font_placeholder_color", DIM)
	e.add_theme_stylebox_override("normal", flat(Color("11140e"), 6, 10))
	e.custom_minimum_size.y = 44
	return e
static func col(gap := 8, kids := []) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	for k: Node in kids:
		b.add_child(k)
	return b
static func row(gap := 8, kids := []) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	for k: Node in kids:
		b.add_child(k)
	return b
static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c
static func panel(kid: Control, pad := 16, c := PANEL, a := .95) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(Color(c, a), 10, pad))
	p.add_child(kid)
	return p
static func clock(t: float) -> String:
	var s := maxi(0, ceili(t))
	return "%d:%02d" % [s / 60, s % 60]
## Breaks long text into lines, because tooltips don't wrap by themselves.
static func wrap(s: String, w := 52) -> String:
	var out := PackedStringArray()
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			if line and line.length() + word.length() >= w:
				out.append(line)
				line = word
			else:
				line += (" " if line else "") + word
		out.append(line)
	return "\n".join(out)
