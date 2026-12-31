class_name Game
extends Node3D
## Runs the match: title, shop, setup, night scouting, battle and results, and builds the interface for each.

@onready var rig: CameraRig = $CameraRig
@onready var view: TableView = $TableView
@onready var air: Atmosphere = $Atmosphere
@onready var sound: Sound = $Sound
@onready var plan: Planner = $Planner
@onready var thumbs: Thumbs = $Thumbs
@onready var layer: CanvasLayer = $UI

const SPEEDS := [0.0, .25, 1.0, 2.0, 4.0, 8.0]
const SPEED_NAMES := ["Pause", "¼×", "1×", "2×", "4×", "8×"]
var root: Control
var screen: Control                ## the current screen's widgets
var tip: Label
var toast_t := 0.0
var lasting := ""                  ## a message that stays up until it is cleared
var link: Online                   ## set up in _ready; link.on while playing over the internet
var state := "title"
var vs_ai := false
var powers_on := true
var rounds := 3
var round_n := 0
var wins := [0, 0]
var map: BattleMap
var armies: Array[Army] = []
var sim: BattleSim
var seed_n := 0
var rng := RandomNumberGenerator.new()
var ai_mem := {}
var side := 0
var tab := "place"
var speed := 1.0
var speed_before := 1.0
var owed := 0.0
var aiming := {}                   ## {side, key} while a power waits for its target
var director := false
var heat := Vector3.ZERO
var cut_t := 0.0
var watched: BattleSim.Unit = null
var hud := {}
var feed: Array = []
var drag_btn := 0
var press := Vector2.ZERO
var low := false
var hint := false                  ## the message on show explains the tool in hand
var whistles: Array = [null, null]

func _ready() -> void:
	rng.randomize()
	link = Online.new()
	add_child(link)
	view.rig = rig
	view.sound = sound
	plan.view = view
	plan.rig = rig
	plan.sound = sound
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Look.theme()
	layer.add_child(root)
	tip = Look.label("", 20, Look.INK, Look.bold)
	tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tip.position.y = 104
	tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tip.add_theme_stylebox_override("normal", Look.flat(Color(Look.PANEL, .92), 8, 12))
	tip.z_index = 20
	tip.visible = false
	root.add_child(tip)
	plan.said.connect(say)
	plan.changed.connect(_refresh_dock)
	plan.picked.connect(_on_picked)
	thumbs.shoot(Defs.TROOPS + Defs.GUNS + Defs.STRUCTS.keys() + ["wire", "sandbag", "mine", "leaves", "hatch"])
	_title()
	view.fx.warm_up()
	var room := Online.invited()
	if room:
		link.join(room, Online.server())

func say(s: String) -> void:
	tip.text = s
	tip.visible = true
	hint = false
	tip.modulate.a = 1.0
	toast_t = 3.2
func _wipe() -> Control:
	if screen:
		screen.queue_free()
	hud = {}
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(screen)
	root.move_child(tip, -1)
	return screen
func _pin(c: Control, preset: int, margin := 20) -> Control:
	if preset == Control.PRESET_CENTER or preset == Control.PRESET_CENTER_RIGHT:
		var hold := CenterContainer.new() # lets wrapped text settle before the panel is sized
		hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(hold)
		hold.add_child(c)
		if preset == Control.PRESET_CENTER:
			hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			hold.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			hold.offset_right = -margin
			hold.offset_left = -margin
			hold.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		return c
	screen.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if c.anchor_left == .5 else (Control.GROW_DIRECTION_BEGIN if c.anchor_left == 1.0 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH if c.anchor_top == .5 else (Control.GROW_DIRECTION_BEGIN if c.anchor_top == 1.0 else Control.GROW_DIRECTION_END)
	return c

# ---------------------------------------------------------------- title

func _title() -> void:
	if root.has_node("Menu"):
		root.get_node("Menu").queue_free()
	link.stop()
	state = "title"
	air.grit_goal = 0.0
	plan.end()
	sim = null
	view.sim = null
	rig.locked = true
	rig.dock = 0.0
	seed_n = rng.randi() % 1000000
	map = BattleMap.new(seed_n)
	plan.map = map
	view.set_map(map)
	_show_off()
	rig.title()
	_wipe()
	var c := Look.col(12)
	c.custom_minimum_size.x = 420
	c.add_child(Look.label("Trench Line", 76, Look.INK, Look.stencil))
	c.add_child(Look.label("Two plastic armies, one table, three minutes to win it.", 21, Look.INK))
	c.add_child(_gap(8))
	c.add_child(Look.primary("Two players", func() -> void: _start(false), 27)); c.add_child(Look.button("Play against the computer", func() -> void: _start(true), 21)); c.add_child(Look.button("Play online", link.menu, 21)); c.add_child(_gap(4))
	var r := Look.row(8)
	r.add_child(Look.grow(Look.label("Rounds", 19)))
	var group := ButtonGroup.new()
	for n in [1, 3, 5]: var b := Look.button("One" if n == 1 else "Best of %d" % n, func() -> void: rounds = n, 17, true); b.button_group = group; b.button_pressed = n == rounds; r.add_child(b)
	c.add_child(r)
	var p := Look.row(8)
	p.add_child(Look.grow(Look.label("Powers from above", 19)))
	var pb := Look.button("On" if powers_on else "Off", func() -> void: pass, 17, true); pb.button_pressed = powers_on; pb.toggled.connect(func(on: bool) -> void: powers_on = on; pb.text = "On" if on else "Off"); pb.tooltip_text = "Lets each player call down smoke and rallies while watching the battle.\nOff means you only watch."; p.add_child(pb); c.add_child(p)
	c.add_child(_volume("Volume", "Master"))
	c.add_child(_volume("Battle sounds", "Battle"))
	if not Online.web():
		c.add_child(_gap(4))
		c.add_child(Look.button("Quit game", _quit, 19))
	_pin(Look.panel(c, 26, Look.PANEL, .86), Control.PRESET_CENTER_RIGHT, 56)
func _volume(name_: String, bus: String, name_w := 130) -> Control:
	var r := Look.row(10)
	var n := Look.label(name_, 19)
	n.custom_minimum_size.x = name_w
	r.add_child(n)
	var s := HSlider.new()
	s.max_value = 100
	s.step = 5
	s.value = sound.levels[bus] * 100.0
	s.custom_minimum_size.x = 120
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_to_group("volume_" + bus)
	s.value_changed.connect(func(v: float) -> void:
		sound.set_level(bus, v / 100.0)
		for o: HSlider in get_tree().get_nodes_in_group("volume_" + bus):
			o.set_value_no_signal(v))
	s.drag_ended.connect(func(_c: bool) -> void: sound.sample(bus))
	r.add_child(s)
	return r
func _quit() -> void:
	get_tree().quit()
func _show_off() -> void: # a posed battle for the title picture
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for s in 2:
		var a := Army.new(s, 900)
		a.reserve = {rifle = 12, mg = 2, officer = 1, raider = 3, tank = 1, cavalry = 2}
		Computer.place_hq(map, a)
		Computer.place_troops(map, a, map.old_stamps, r)
		for u in a.units:
			view.add_piece(u.type, s, u.p, 2.0 + r.randf() * 6.0)
func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size.y = h
	return g

func _start(ai: bool) -> void:
	vs_ai = ai
	round_n = 0
	wins = [0, 0]
	sound.click("coin")
	_new_round()
func _new_round() -> void:
	round_n += 1
	var s := rng.randi() % 1000000
	var cash := rng.randi_range(22, 44) * 25
	if link.on:
		link.deal(s, cash, round_n)
	_deal(s, cash)
func _deal(s: int, cash: int) -> void:
	seed_n = s
	map = BattleMap.new(seed_n)
	plan.map = map
	sim = null
	view.sim = null
	view.set_map(map)
	air.grit_goal = 0.0
	armies = [Army.new(0, cash), Army.new(1, cash)]
	for a in armies:
		Computer.place_hq(map, a)
	rig.locked = false
	rig.home()
	_briefing(cash)
func _briefing(cash: int) -> void:
	state = "brief"
	_wipe()
	var c := Look.col(10)
	c.custom_minimum_size.x = 470
	c.add_child(Look.label("Round %d" % round_n, 46, Look.INK, Look.stencil))
	c.add_child(Look.label("%s. %s" % [map.biome.name, _lay_of_land()], 20, Look.DIM, null, true))
	if link.on:
		c.add_child(Look.label("You command the %s." % Defs.SIDES[link.me].name, 24, Defs.SIDES[link.me].ui, Look.bold))
	c.add_child(_gap(4))
	c.add_child(Look.label("Each army gets", 20))
	var m := Look.label("$0", 78, Look.GOLD, Look.stencil)
	c.add_child(m)
	create_tween().bind_node(m).tween_method(_count_up.bind(m), 0.0, float(cash), 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT); sound.click("coin")
	c.add_child(Look.label("Spend it on troops first. Whatever you keep pays for trenches, wire and guns.", 19, Look.INK, null, true)); c.add_child(_gap(4)); c.add_child(Look.primary("Start", func() -> void: _turn(0)))
	_pin(Look.panel(c, 26), Control.PRESET_CENTER)
func _lay_of_land() -> String:
	var bits := []
	for k in [[map.mountains.size(), "mountain"], [map.hills.size(), "hill"], [map.ponds.size(), "pond"]]:
		if k[0]:
			bits.append("%d %s%s" % [k[0], k[1], "" if k[0] == 1 else "s"])
	bits.append("%d trees" % map.trees.size())
	return ", ".join(bits) + " and old trenches from the last war."

# ---------------------------------------------------------------- turns

func _turn(s: int) -> void:
	side = link.me if link.on else s
	if link.on:
		_shop()
		return
	if s == 1 and vs_ai:
		_computer_turn()
		_night()
		return
	if vs_ai:
		_shop()
		return
	_hand_over("Pass to the %s player" % Defs.SIDES[s].short, "%s player, look away while they plan." % Defs.SIDES[1 - s].short, "I'm the %s player" % Defs.SIDES[s].short, _shop)
func _hand_over(head: String, sub: String, go: String, f: Callable) -> void:
	state = "pass"
	plan.end()
	view.clear_pieces()
	map.set_stamps(map.old_stamps)
	view.rebuild_props()
	_wipe()
	rig.home()
	rig.dock = 0.0
	var c := Look.col(14)
	c.custom_minimum_size.x = 480
	c.add_child(Look.label(head, 42, Defs.SIDES[side].ui, Look.stencil, true))
	c.add_child(Look.label(sub, 21, Look.INK, null, true))
	c.add_child(_gap(4))
	c.add_child(Look.primary(go, f))
	_pin(Look.panel(c, 28), Control.PRESET_CENTER)
func _computer_turn() -> void:
	var a := armies[1]
	a.reserve = Computer.shop(a.money, rng)
	for k: String in a.reserve:
		a.money -= Defs.UNITS[k].cost * a.reserve[k]
	map.set_stamps(map.old_stamps)
	Computer.build(map, a, rng)
	Computer.place_troops(map, a, map.old_stamps + a.stamps, rng, true)
	Computer.give_plan(map, a, rng)

func _dock(w: float) -> VBoxContainer:
	_wipe()
	var c := Look.col(10)
	var p := Look.panel(c, 16)
	p.custom_minimum_size.x = w
	screen.add_child(p)
	p.anchor_left = 1
	p.anchor_right = 1
	p.anchor_bottom = 1
	p.offset_left = -w - 14
	p.offset_right = -14
	p.offset_top = 14
	p.offset_bottom = -14
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rig.dock = w
	return c
func _header(c: VBoxContainer) -> void:
	var r := Look.row(8)
	r.add_child(Look.grow(Look.label(Defs.SIDES[side].name, 32, Defs.SIDES[side].ui, Look.stencil)))
	hud.money = Look.label("", 34, Look.GOLD, Look.stencil)
	r.add_child(hud.money)
	c.add_child(r)

# ---------------------------------------------------------------- shop

func _shop() -> void:
	state = "shop"
	plan.end()
	var a := armies[side]
	map.set_stamps(map.old_stamps + a.stamps)
	view.show_army(a)
	rig.home()
	var c := _dock(600)
	_header(c)
	c.add_child(Look.label("Hire your troops. Keep some money for digging and guns.", 18, Look.DIM))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.add_child(sc)
	var list := Look.col(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	hud.counts = {}
	var grid: GridContainer = null
	var g := ""
	for t: String in Defs.TROOPS:
		var d: Dictionary = Defs.UNITS[t]
		if d.group != g:
			g = d.group
			list.add_child(Look.label(g, 20, Look.INK, Look.bold))
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			list.add_child(grid)
		grid.add_child(_card(t, d))
	hud.info = Look.label("Point at a unit to see what it does.", 17, Look.INK, null, true)
	hud.info.custom_minimum_size.y = 128
	c.add_child(hud.info)
	var r := Look.row(8); r.add_child(Look.button("Recruit for me", _auto_shop)); r.add_child(Look.button("Start over", _sell_all)); var go := Look.primary("Set up", _setup); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(go); c.add_child(r); _refresh_shop()
func _card(t: String, d: Dictionary) -> Control:
	var r := Look.row(6)
	r.add_child(thumbs.rect(t, side, 70))
	var v := Look.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Look.label(d.name, 18, Look.INK, Look.bold))
	v.add_child(Look.label(d.role, 15, Look.DIM))
	var q := Look.row(4)
	q.add_child(Look.grow(Look.label("$%d" % d.cost, 18, Look.GOLD, Look.bold)))
	var minus := Look.button("−", func() -> void: _hire(t, -1), 20); var n := Look.label("0", 20, Look.INK, Look.bold); n.custom_minimum_size.x = 24; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var plus := Look.button("+", func() -> void: _hire(t, 5 if Input.is_key_pressed(KEY_SHIFT) else 1), 20)
	for b: Button in [minus, plus]:
		b.custom_minimum_size = Vector2(38, 36)
		q.add_child(b)
		if b == minus:
			q.add_child(n)
	v.add_child(q)
	r.add_child(v)
	var p := Look.panel(r, 7, Look.RAISED.darkened(.25), 1.0)
	p.custom_minimum_size.x = 276
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	hud.counts[t] = [n, minus, plus]
	p.mouse_entered.connect(func() -> void: hud.info.text = _about(d)); return p
## What a unit is for and how it fights, in words, for the shop and the setup buttons.
func _about(d: Dictionary) -> String:
	var s := "%s: %s. %s\nHealth %d" % [d.name, d.role.to_lower(), d.blurb, d.hp]
	if d.spd > 0.0:
		s += ", speed %s" % ("slow" if d.spd < 1.2 else ("fast" if d.spd > 2.0 else "steady"))
	return s + (", range %d." % int(d.rng) if d.rng > 2.0 else ".")
func _hire(t: String, n: int) -> void:
	var a := armies[side]
	var c: int = Defs.UNITS[t].cost
	for i in absi(n):
		if n > 0 and a.money >= c:
			a.money -= c
			a.reserve[t] = a.reserve.get(t, 0) + 1
		elif n < 0 and a.reserve.get(t, 0) > 0:
			a.money += c
			a.reserve[t] -= 1
	sound.click("tick", 1.3 if n > 0 else .9)
	_refresh_shop()
func _placed(t: String) -> int: return armies[side].units.filter(func(u: Dictionary) -> bool: return u.type == t).size()
func _refresh_shop() -> void:
	var a := armies[side]
	hud.money.text = "$%d" % a.money
	for t: String in hud.counts:
		var n: int = a.reserve.get(t, 0)
		hud.counts[t][0].text = str(n + _placed(t))
		hud.counts[t][1].disabled = n < 1
		hud.counts[t][2].disabled = a.money < Defs.UNITS[t].cost
func _auto_shop() -> void:
	var a := armies[side]
	var buy := Computer.shop(a.money, rng, .38)
	for t: String in buy:
		a.reserve[t] = a.reserve.get(t, 0) + buy[t]
		a.money -= buy[t] * Defs.UNITS[t].cost
	sound.click("coin")
	_refresh_shop()

# ---------------------------------------------------------------- setup

func _setup() -> void:
	var a := armies[side]
	if a.units.is_empty() and a.reserve.values().all(func(n: int) -> bool: return n < 1): say("Hire at least one soldier first."); return
	state = "setup"
	tab = "place"
	sound.click("coin")
	plan.begin(a, false)
	_build_dock()
func _set_tab(t: String) -> void:
	tab = t
	plan.set_tool("")
	_build_dock()
func _build_dock() -> void:
	var a := armies[side]
	var c := _dock(400)
	_header(c)
	hud.kind = "setup"
	if state == "report":
		_report_box(c)
	else:
		var r := Look.row(6)
		c.add_child(r)
		for k in [["place", "Place"], ["build", "Dig and build"], ["orders", "Orders"]]: var b := Look.button(k[1], func() -> void: _set_tab(k[0]), 19, true); b.button_pressed = tab == k[0]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(b)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c.add_child(sc)
	var box := Look.col(8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	hud.tools = {}
	match tab:
		"place":
			_tab_place(box, a)
		"build":
			_tab_build(box)
		"orders":
			_tab_orders(box, a)
	if state == "setup":
		var u := Look.row(6)
		u.add_child(Look.button("Undo", plan.step_back))
		u.add_child(Look.button("Buy more", _shop))
		var rest := Look.button("Place the rest", _place_rest)
		rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hud.rest = rest
		u.add_child(rest)
		c.add_child(u)
	c.add_child(Look.primary("Ready" if state == "setup" or side == 0 and not vs_ai and _needs_report(1) else "To battle", _ready_up))
	_refresh_dock()
func _tool_button(box: Container, key: String, thumb: String, name_: String, right: String, tipx: String) -> void:
	var b := Look.button("", func() -> void: plan.set_tool("" if plan.tool_ == key else key), 18, true); b.custom_minimum_size.y = 58; b.tooltip_text = Look.wrap(tipx); var r := Look.row(8); r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.offset_left = 6; r.offset_right = -12; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if thumb:
		r.add_child(thumbs.rect(thumb, side, 54))
	else:
		r.add_child(_gap(1))
	var n := Look.label(name_, 19, Look.INK, Look.bold)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(n)
	var q := Look.label(right, 19, Look.GOLD, Look.bold)
	q.size_flags_vertical = Control.SIZE_EXPAND_FILL
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(q)
	b.add_child(r)
	box.add_child(b)
	hud.tools[key] = [b, q, n]
func _tab_place(box: Container, a: Army) -> void:
	box.add_child(Look.label("Pick a miniature, then click your side of the table. Drag pieces to move them.", 17, Look.DIM, null, true))
	var any := false
	for t: String in Defs.TROOPS:
		if a.reserve.get(t, 0) > 0 or _placed(t):
			_tool_button(box, "place:" + t, t, Defs.UNITS[t].name, "", _about(Defs.UNITS[t]))
			any = true
	_tool_button(box, "place:hq", "hq", "Command post", "Move", Defs.STRUCTS.hq.blurb)
func _tab_build(box: Container) -> void:
	box.add_child(Look.label("Drag to dig trenches or lay wire. Click to place the rest.", 17, Look.DIM, null, true))
	for t: String in Defs.WORKS:
		var d: Dictionary = Defs.WORKS[t]
		_tool_button(box, t, {"tunnel": "hatch", "pit": "leaves", "wire": "wire", "sandbag": "sandbag", "mine": "mine"}.get(t, ""), d.name, "$%d%s" % [d.cost, d.per], d.blurb)
	for t: String in Defs.GUNS:
		var d := Defs.info(t)
		_tool_button(box, "place:" + t, t, d.name, "$%d" % d.cost, _about(d))
	_tool_button(box, "erase", "", "Remove", "Refund", "Click or drag over anything of yours to take it back.")
func _tab_orders(box: Container, a: Army) -> void:
	hud.picked = Look.label("", 20, Look.INK, Look.bold, true)
	box.add_child(hud.picked)
	var r := Look.row(6); r.add_child(Look.button("Whole army", func() -> void: plan.select_where(func(_u: Dictionary) -> bool: return true), 17)); r.add_child(Look.button("Same type", func() -> void: var types := plan.selection.map(func(u: Dictionary) -> String: return u.type); plan.select_where(func(u: Dictionary) -> bool: return u.type in types), 17)); r.add_child(Look.button("Scouts", func() -> void: plan.select_where(func(u: Dictionary) -> bool: return Defs.UNITS[u.type].has("stealth")), 17)); box.add_child(r)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	hud.orders = []
	var tips := ["Stay put and shoot.", "Go over the top at the whistle and head straight for the enemy.", "Swing round the left side of the table.", "Swing round the right side of the table.", "Walk a beat between the points you click. Patrols find enemy scouts and snipers from much farther away.", "Scouts and snipers only. Creep to the points you click. Scouts report what they see the night before the battle."]
	for i in 6: var b := Look.button(Defs.ORDER_NAMES[i], func() -> void: plan.give_order(i), 18, true); b.tooltip_text = tips[i]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(b); hud.orders.append(b)
	var w := Look.row(6)
	w.add_child(Look.grow(Look.label("Goes on the", 18)))
	hud.waves = []
	for i in 2: var b := Look.button(["1st whistle", "2nd whistle"][i], func() -> void: plan.set_wave(i + 1), 17, true); w.add_child(b); hud.waves.append(b)
	box.add_child(w); var pr := Look.row(6); hud.route = Look.button("Draw a route", func() -> void: plan.set_tool("" if plan.tool_ == "route" else "route"), 17, true); hud.route.tooltip_text = "Click points on the table for attackers to pass through before they turn on the enemy."; pr.add_child(hud.route); pr.add_child(Look.button("Clear points", _clear_points, 17)); box.add_child(pr)
	box.add_child(_gap(2))
	box.add_child(Look.label("Whistles", 20, Look.INK, Look.bold))
	for i in 2: whistles[i] = _time_row(box, ["First", "Second"][i], a.waves[i], 2, 170, _set_whistle.bind(i))
	if a.has_guns():
		box.add_child(_gap(2)); box.add_child(Look.label("Barrage", 20, Look.INK, Look.bold)); hud.barrage = Look.button("", func() -> void: plan.set_tool("barrage"), 18); hud.barrage.tooltip_text = "All your guns pound this spot for 32 seconds. After that they only fire at enemies your scouts or sneaking snipers can see."; box.add_child(hud.barrage); _time_row(box, "Opens at", a.barrage_t, 0, 148, func(v: float) -> void: a.barrage_t = v)
	_on_picked()
func _time_row(box: Container, name_: String, v: float, lo: float, hi: float, f: Callable) -> HSlider:
	var r := Look.row(10); var n := Look.label(name_, 18); n.custom_minimum_size.x = 70; r.add_child(n); var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 1; s.value = v; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.custom_minimum_size.y = 28; s.focus_mode = Control.FOCUS_NONE; r.add_child(s); var l := Look.label(Look.clock(v), 20, Look.GOLD, Look.bold); l.custom_minimum_size.x = 44; r.add_child(l); box.add_child(r); s.value_changed.connect(func(x: float) -> void: l.text = Look.clock(x); f.call(x))
	return s
func _on_picked() -> void:
	if state != "setup" and state != "report":
		return
	if tab != "orders":
		if plan.selection.size() > 0 and plan.tool_ == "" and not plan.down:
			_set_tab("orders")
		return
	if not hud.has("picked"):
		return
	var s := plan.selection
	var kinds := {}
	for u in s:
		kinds[u.type] = kinds.get(u.type, 0) + 1
	var bits := []
	for k: String in kinds:
		bits.append("%d %s" % [kinds[k], Defs.plural(k)] if kinds[k] > 1 else "1 " + Defs.UNITS[k].name.to_lower())
	hud.picked.text = "Click a soldier, or drag a box round several." if s.is_empty() else (Defs.UNITS[s[0].type].name if s.size() == 1 else ", ".join(bits))
	for i in 6: hud.orders[i].disabled = s.is_empty(); hud.orders[i].set_pressed_no_signal(s.size() > 0 and s.all(func(u: Dictionary) -> bool: return u.order == i))
	for i in 2: hud.waves[i].disabled = s.is_empty(); hud.waves[i].set_pressed_no_signal(s.size() > 0 and s.all(func(u: Dictionary) -> bool: return u.wave == i + 1 and u.order in [1, 2, 3]))
	hud.route.disabled = not s.any(func(u: Dictionary) -> bool: return u.order == Defs.Order.ATTACK)
	if plan.tool_ in Planner.POINT_TOOLS:
		say({"patrol": "Click the points of the patrol. Right-click when done.", "sneak": "Click where they should creep to. Right-click when done.", "route": "Click points to pass through. Right-click when done."}[plan.tool_])
		hint = true
func _refresh_dock() -> void:
	if hint and plan.tool_ == "":
		toast_t = minf(toast_t, .2)
	if state != "setup" and state != "report" or hud.get("kind") != "setup":
		return
	var a := armies[side]
	hud.money.text = "$%d" % a.money
	var left := 0
	for k: String in hud.tools:
		var t: Array = hud.tools[k]
		t[0].set_pressed_no_signal(plan.tool_ == k)
		var on: bool = plan.tool_ == k
		t[1].add_theme_color_override("font_color", Color("211a05") if on else Look.GOLD)
		t[2].add_theme_color_override("font_color", Color("211a05") if on else Look.INK)
		if k.begins_with("place:") and k.substr(6) in Defs.TROOPS:
			var n: int = a.reserve.get(k.substr(6), 0)
			t[1].text = "%d left" % n if n else "All placed"
			t[0].disabled = n < 1
			t[0].modulate.a = 1.0 if n else .5
	for n: int in a.reserve.values():
		left += n
	if hud.has("rest"):
		hud.rest.disabled = left < 1
	if hud.has("barrage"):
		hud.barrage.text = "Click the table to aim" if plan.tool_ == "barrage" else ("Pick a target" if a.barrage == Vector2.INF else "Change target")
	if hud.has("route"):
		hud.route.set_pressed_no_signal(plan.tool_ == "route")
func _place_rest() -> void:
	var a := armies[side]
	plan.snapshot()
	var made := Computer.place_troops(map, a, map.old_stamps + a.stamps, rng)
	for u in made:
		view.add_piece(u.type, side, u.p, 3.0 + randf() * 4.0).plan = u
	plan._rings()
	_refresh_dock()
	if a.reserve.values().any(func(n: int) -> bool: return n > 0): say("No room left for some of them.")
func _ready_up() -> void:
	var a := armies[side]
	if a.units.is_empty():
		say("Put at least one soldier on the table first.")
		return
	if state == "setup" and a.reserve.values().any(func(n: int) -> bool: return n > 0): _place_rest(); say("Your last troops took their places. Press Ready again to go on."); return
	sound.click("coin")
	plan.end()
	if link.on:
		if state == "report":
			_send_orders()
		else:
			link.sync("plan", a.pack(), _night_online, "They're still planning.")
		return
	if state == "report":
		if side == 0 and _needs_report(1):
			_report(1)
		else:
			_muster()
	elif side == 0:
		_turn(1)
	else:
		_night()

# ---------------------------------------------------------------- the night before

func _needs_report(s: int) -> bool:
	return not (vs_ai and s == 1) and not (link.on and s != link.me) and armies[s].intel.lines.size() > 0
func _night() -> void:
	for a in armies: a.units = a.units.filter(func(u: Dictionary) -> bool: return u.order != Defs.Order.PATROL or u.points.size() > 0 or true)
	map.set_stamps(map.old_stamps + armies[0].stamps + armies[1].stamps)
	Recon.run(map, armies, seed_n)
	if vs_ai:
		Computer.aim(armies[1], rng)
	if _needs_report(0):
		_report(0)
	elif _needs_report(1):
		_report(1)
	else:
		_muster()
func _night_online(theirs: Variant) -> void:
	if not link.take(theirs):
		return
	map.set_stamps(map.old_stamps + armies[0].stamps + armies[1].stamps)
	Recon.run(map, armies, seed_n)
	if _needs_report(link.me):
		_report(link.me)
	else:
		_send_orders()
func _send_orders() -> void: # the night may have changed things, and so may the player after reading the report
	link.sync("orders", armies[link.me].pack(), func(d: Variant) -> void:
		if link.take(d):
			_muster(), "They're reading their night report.")
func _report(s: int) -> void:
	side = s; var f := func() -> void: state = "report"; tab = "orders"; rig.home(); plan.begin(armies[s], true); _build_dock()
	if vs_ai or link.on:
		f.call()
	else:
		_hand_over("Night report for %s" % Defs.SIDES[s].short, "Your scouts are back with news. Only the %s player should look." % Defs.SIDES[s].short, "Read the report", f)
func _report_box(c: VBoxContainer) -> void:
	var v := Look.col(4)
	v.add_child(Look.label("Night report", 22, Look.INK, Look.stencil))
	for l: String in armies[side].intel.lines:
		v.add_child(Look.label(l, 17, Look.INK, null, true))
	v.add_child(Look.label("Pale pieces are what your scouts saw. You can change orders and the barrage, but not move anyone.", 16, Look.DIM, null, true))
	c.add_child(Look.panel(v, 12, Look.RAISED.darkened(.2), 1.0))
func _muster() -> void:
	state = "muster"
	plan.end()
	rig.dock = 0.0
	rig.home()
	sim = BattleSim.new(map, armies, seed_n)
	view.speed = 1.0
	view.start_battle(sim)
	air.grit_goal = .45
	_wipe()
	ai_mem = {}
	var c := Look.col(10)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := Look.label("Both armies are in place", 26, Look.INK, Look.bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	var b := Look.primary("Fight", _press_fight, 46)
	b.custom_minimum_size = Vector2(300, 92)
	c.add_child(b)
	_pin(Look.panel(c, 20), Control.PRESET_CENTER_BOTTOM, 40)

# ---------------------------------------------------------------- battle

func _press_fight() -> void:
	if link.on:
		link.sync("fight", null, func(_d: Variant) -> void: _fight(), "They haven't pressed Fight yet.")
	else:
		_fight()
func _fight() -> void:
	state = "battle"
	speed = 1.0
	owed = 0.0
	feed.clear()
	watched = null
	director = false
	aiming = {}
	air.grit_goal = 1.0
	sound.play("bugle", Vector3.ZERO, 6)
	rig.home()
	_wipe()
	hud.kind = "battle"
	var top := Look.row(18)
	var names := []
	for s in 2:
		var v := Look.col(0)
		v.custom_minimum_size.x = 210
		var n := Look.label(Defs.SIDES[s].name, 22, Defs.SIDES[s].ui, Look.stencil)
		var q := Look.label("", 17, Look.INK)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if s == 0 else HORIZONTAL_ALIGNMENT_LEFT
		q.horizontal_alignment = n.horizontal_alignment
		v.add_child(n)
		v.add_child(q)
		names.append(v)
		hud["tally%d" % s] = q
	hud.clock = Look.label("3:00", 46, Look.INK, Look.stencil)
	hud.clock.custom_minimum_size.x = 120
	hud.clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(names[0])
	top.add_child(hud.clock)
	top.add_child(names[1])
	_pin(Look.panel(top, 10, Look.PANEL, .82), Control.PRESET_CENTER_TOP, 12)
	var bar := Look.row(6)
	hud.speeds = []
	for i in SPEEDS.size(): var b := Look.button(SPEED_NAMES[i], func() -> void: _set_speed(SPEEDS[i]), 20, true); b.custom_minimum_size.x = 58; bar.add_child(b); hud.speeds.append(b)
	bar.add_child(VSeparator.new()); hud.director = Look.button("Follow the action", _toggle_director, 18, true); hud.director.tooltip_text = "The camera cuts to wherever the fighting is worst."; bar.add_child(hud.director); bar.add_child(Look.button("Whole table", func() -> void: director = false; hud.director.button_pressed = false; watched = null; rig.home(), 18)); bar.add_child(VSeparator.new()); bar.add_child(_volume("Volume", "Master", 0)); _pin(Look.panel(bar, 8, Look.PANEL, .82), Control.PRESET_CENTER_BOTTOM, 14)
	if powers_on:
		for s in 2:
			if _commands(s):
				_power_panel(s)
	hud.feed = Look.col(3)
	hud.feed.custom_minimum_size.x = 330
	hud.feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(hud.feed, Control.PRESET_TOP_LEFT, 16)
	hud.card = Look.label("", 18, Look.INK)
	var cp := Look.panel(hud.card, 12, Look.PANEL, .88)
	hud.card_box = cp
	cp.visible = false
	_pin(cp, Control.PRESET_TOP_RIGHT, 16)
	_show_speed(1.0)
	say("Click any soldier to follow them. Scroll to zoom, drag to look around.")
func _power_panel(s: int) -> void:
	var c := Look.col(6)
	c.custom_minimum_size.x = 168
	c.add_child(Look.label("%s's hand" % Defs.SIDES[s].short, 21, Defs.SIDES[s].ui, Look.stencil))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12
	bar.max_value = 100
	bar.add_theme_stylebox_override("fill", Look.flat(Defs.SIDES[s].ui, 4, 0))
	bar.add_theme_stylebox_override("background", Look.flat(Look.RAISED, 4, 0))
	c.add_child(bar)
	hud["favor%d" % s] = bar
	var list := []
	var i := 0
	for k: String in Defs.POWERS: var d: Dictionary = Defs.POWERS[k]; var b := Look.button("%s  %d" % [d.name, d.cost], func() -> void: _arm(s, k), 19, true); b.tooltip_text = "%s.\nCosts %d favour. Favour grows with time and kills. Key %d." % [d.blurb, d.cost, i + 1 + (5 if s and not link.on else 0)]; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; c.add_child(b); list.append([b, k]); i += 1
	hud["powers%d" % s] = list
	_pin(Look.panel(c, 12, Look.PANEL, .82), Control.PRESET_BOTTOM_LEFT if s == 0 else Control.PRESET_BOTTOM_RIGHT, 14)
func _arm(s: int, k: String) -> void:
	if sim.favor[s] < Defs.POWERS[k].cost:
		say("Not enough favour yet. It grows with time and kills.")
		aiming = {}
	elif aiming.get("side") == s and aiming.get("key") == k:
		aiming = {}
	else:
		aiming = {side = s, key = k}
		say("%s: click where it should land." % Defs.POWERS[k].name)
## Does someone at this screen command side s?
func _commands(s: int) -> bool:
	return s == link.me if link.on else not (vs_ai and s == 1)
func _set_speed(v: float) -> void:
	if link.on:
		link.ask(["speed", v]) # both players share one clock
	else:
		_show_speed(v)
func _show_speed(v: float) -> void:
	if v > 0.0:
		speed_before = v
	speed = v
	for i in SPEEDS.size():
		hud.speeds[i].set_pressed_no_signal(SPEEDS[i] == v)

func _process(dt: float) -> void:
	dt = minf(dt, .1)
	if lasting:
		if tip.text != lasting or not tip.visible:
			say(lasting)
		toast_t = 1.0
	if toast_t > 0.0:
		toast_t -= dt
		tip.modulate.a = clampf(toast_t * 2.0, 0, 1)
		if toast_t <= 0.0:
			tip.visible = false
	var mv := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down")) + Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if mv and state != "title" and not Input.is_key_pressed(KEY_CTRL):
		rig.move(mv * dt * rig.dist * .7)
		rig.follow = null
		director = false
	var turn := float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))
	if turn:
		rig.orbit(Vector2(turn * dt * 220.0, 0))
	if state == "title":
		rig.yaw = .2 + sin(Time.get_ticks_msec() * .00011) * .1
	if state == "battle":
		_run_battle(dt)
	else:
		view.step(dt)
	screen.queue_redraw()
	if state == "battle":
		_refresh_battle()

func _run_battle(dt: float) -> void:
	var game_dt := dt * speed
	if link.on:
		game_dt = link.run(dt)
	else:
		owed += game_dt
		var n := 0
		while owed >= Defs.TICK and n < 16 and not sim.over:
			owed -= Defs.TICK
			n += 1
			_tick()
		owed = minf(owed, .5)
	view.step(game_dt)
	heat *= exp(-game_dt * .35)
	if director:
		cut_t -= dt
		if cut_t <= 0.0 and heat.z > .5:
			cut_t = 4.5
			rig.focus = Vector3(heat.x / heat.z, 0, heat.y / heat.z)
			rig.dist = randf_range(34, 50)
			rig.pitch = randf_range(36, 52)
			rig.yaw = randf_range(-.4, .4)
	if sim.over:
		_end_battle()
func _tick() -> void:
	sim.tick(Defs.TICK)
	if vs_ai and powers_on:
		Computer.think(sim, 1, ai_mem, rng)
	_note(sim.events)
	view.consume(sim.events)
	sim.events.clear()
func _note(ev: Array[Dictionary]) -> void:
	for e in ev:
		match e.k:
			"boom":
				heat += Vector3(e.p.x, e.p.y, 1.0) * e.r * .4
			"die":
				heat += Vector3(e.u.p.x, e.u.p.y, 1.0) * 2.0
				if e.u.type == "officer" or e.u.armor or e.u.gun:
					_feed("%s lost their %s" % [Defs.SIDES[e.u.side].short, e.u.d.name.to_lower()], e.u.side)
				if e.src and e.src.kills in [5, 10, 15, 20]:
					_feed("%s has %d kills" % [e.src.name, e.src.kills], e.src.side)
			"whistle":
				_feed("%s: over the top!" % Defs.SIDES[e.side].name, e.side)
				rig.shake = .3
			"blind":
				_feed("%s guns have no one left to spot for them" % Defs.SIDES[e.s].short, e.s)
			"spotted":
				_feed("%s was spotted" % e.u.name, e.u.side)
			"ruin":
				_feed("%s's %s was destroyed" % [Defs.SIDES[e.s.side].short, e.s.d.name.to_lower()], e.s.side)
			"emerge":
				if e.u.id % 4 == 0:
					_feed("%s troops burst from a tunnel" % Defs.SIDES[e.u.side].short, e.u.side)
			"power":
				_feed("%s calls down %s" % [Defs.SIDES[e.side].short, Defs.POWERS[e.key].name.to_lower()], e.side)
func _feed(s: String, who: int) -> void:
	if not hud.has("feed"):
		return
	var l := Look.label(s, 18, Defs.SIDES[who].ui, Look.bold)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("outline_size", 6)
	hud.feed.add_child(l)
	var t := l.create_tween()
	t.tween_interval(6.0)
	t.tween_property(l, "modulate:a", 0.0, .8)
	t.tween_callback(l.queue_free)
	if hud.feed.get_child_count() > 9:
		hud.feed.get_child(0).queue_free()
func _refresh_battle() -> void:
	var news: bool = hud.get("told", -1.0) != sim.t # the numbers only change when the battle moves on
	hud.told = sim.t
	if news:
		hud.clock.text = Look.clock(Defs.BATTLE_TIME - sim.t)
	for s in 2:
		if news:
			var men := 0
			for u: BattleSim.Unit in sim.by_side[s]:
				if u.alive:
					men += 1
			hud["tally%d" % s].text = "%d standing, %d points" % [men, sim.score(s)]
		if hud.has("powers%d" % s):
			hud["favor%d" % s].value = sim.favor[s]
			for b: Array in hud["powers%d" % s]:
				b[0].modulate.a = 1.0 if sim.favor[s] >= Defs.POWERS[b[1]].cost else .45
				b[0].set_pressed_no_signal(aiming.get("side") == s and aiming.get("key") == b[1])
	hud.director.set_pressed_no_signal(director)
	var b4 := Vector4.ZERO
	if aiming:
		var h: Variant = map.ray_hit.callv(rig.ray(get_viewport().get_mouse_position()))
		if h != null:
			b4 = Vector4(h.x, h.y, Defs.POWERS[aiming.key].r, 1.0)
		view.terrain.set_shader_parameter("brush_color", Defs.SIDES[aiming.side].ui)
	view.terrain.set_shader_parameter("brush", b4)
	hud.card_box.visible = watched != null
	if watched:
		hud.card.text = "%s\n%s\n%s\nHealth %d of %d. Kills %d." % [watched.name, watched.d.name, _mood(watched), maxi(0, ceili(watched.hp)), int(watched.maxhp), watched.kills]
func _mood(u: BattleSim.Unit) -> String:
	if not u.alive:
		return "Fallen"
	if u.under:
		return "Crawling through a tunnel"
	if u.state == "rout":
		return "Running for their life"
	if u.hidden:
		return "Hidden from the enemy"
	if u.blessed > 0.0:
		return "Watched over from above"
	if u.supp > .6:
		return "Pinned down"
	return {"hold": "Holding the line", "advance": "Going over the top", "patrol": "On patrol", "to_tunnel": "Heading for the tunnel", "sneak": "Sneaking", "lurk": "Lying in wait"}.get(u.state, "Fighting")

func _end_battle() -> void:
	state = "over"
	rig.follow = null
	watched = null
	aiming = {}
	view.terrain.set_shader_parameter("brush", Vector4.ZERO)
	var w: int = sim.over.winner
	if w >= 0:
		wins[w] += 1
	_wipe()
	rig.focus = Vector3(sim.hq[1 - w].p.x * .6, 0, 0) if w >= 0 else Vector3.ZERO
	rig.dist = 70
	rig.pitch = 42
	get_tree().create_timer(1.6).timeout.connect(_result)
	if w >= 0:
		sound.play("bugle", Vector3.ZERO, 7)
		say("%s wins the round" % Defs.SIDES[w].name)
func _result() -> void:
	if state != "over":
		return
	tip.visible = false
	var w: int = sim.over.winner
	var need := rounds / 2 + 1
	var done: bool = maxi(wins[0], wins[1]) >= need or round_n >= rounds
	air.grit_goal = .5
	var c := Look.col(10)
	c.custom_minimum_size.x = 620
	var head := "A draw" if w < 0 else "%s wins the %s" % [Defs.SIDES[w].name, "war" if done and wins[w] > wins[1 - w] and rounds > 1 else "round"]
	c.add_child(Look.label(head, 44, Look.INK if w < 0 else Defs.SIDES[w].ui, Look.stencil, true))
	c.add_child(Look.label("%s at %s." % [sim.over.why, Look.clock(sim.t)], 20))
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 4)
	c.add_child(g)
	var alive := [0, 0]
	for s in 2:
		for u: BattleSim.Unit in sim.by_side[s]:
			if u.alive:
				alive[s] += 1
	for r in [["", Defs.SIDES[0].name, Defs.SIDES[1].name], ["Points", sim.over.score[0], sim.over.score[1]], ["Kills", sim.kills[0], sim.kills[1]], ["Still standing", alive[0], alive[1]], ["Rounds won", wins[0], wins[1]]]:
		for i in 3:
			var l := Look.label(str(r[i]), 21, Look.DIM if i == 0 else Defs.SIDES[i - 1].ui, Look.bold)
			l.custom_minimum_size.x = 170
			g.add_child(l)
	var top := sim.units.duplicate(); top.sort_custom(func(a: BattleSim.Unit, b: BattleSim.Unit) -> bool: return a.kills > b.kills)
	if top[0].kills > 0:
		c.add_child(_gap(4))
		c.add_child(Look.label("Heroes of the round", 21, Look.INK, Look.bold))
		var hr := Look.row(10)
		c.add_child(hr)
		for i in mini(3, top.size()):
			var u: BattleSim.Unit = top[i]
			if u.kills < 1:
				continue
			var v := Look.col(0)
			v.add_child(thumbs.rect(u.type, u.side, 92))
			v.add_child(Look.label(u.name, 17, Defs.SIDES[u.side].ui, Look.bold, true))
			v.add_child(Look.label("%d kills%s" % [u.kills, "" if u.alive else ", fell in action"], 16, Look.INK, null, true))
			v.custom_minimum_size.x = 185
			hr.add_child(Look.panel(v, 8, Look.RAISED.darkened(.25), 1.0))
	c.add_child(_gap(4)); var row := Look.row(8); row.add_child(Look.button("Main menu", _title, 20)); var go := Look.primary("Play again" if done else "Next round", _next.bind(done)); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(go); c.add_child(row); _pin(Look.panel(c, 26), Control.PRESET_CENTER)

func _next(done: bool) -> void:
	if link.on:
		link.sync("next", null, func(_d: Variant) -> void:
			if link.me == 0:
				_go_on(done), "They're still looking at the results.")
	else:
		_go_on(done)
func _go_on(done: bool) -> void:
	if done:
		_start(vs_ai)
	else:
		_new_round()

# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed and state != "title":
			rig.zoom(.9)
			return
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed and state != "title":
			rig.zoom(1.11)
			return
		if e.pressed:
			drag_btn = e.button_index
			press = e.position
		elif e.button_index == drag_btn:
			drag_btn = 0
		if e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed and press.distance_to(e.position) > 8.0:
			return
	if e is InputEventMouseMotion and drag_btn:
		if state == "title":
			return
		if drag_btn == MOUSE_BUTTON_MIDDLE or drag_btn == MOUSE_BUTTON_RIGHT and e.shift_pressed:
			rig.orbit(e.relative)
			return
		if drag_btn == MOUSE_BUTTON_RIGHT or drag_btn == MOUSE_BUTTON_LEFT and not plan.active and press.distance_to(e.position) > 5.0:
			rig.pan(e.relative)
			director = false
			return
	if e is InputEventMagnifyGesture:
		rig.zoom(1.0 / e.factor)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif e.keycode == KEY_M:
			say("Sound off" if sound.toggle_mute() else "Sound on")
		elif e.keycode == KEY_G:
			_set_quality(not low)
		elif e.keycode == KEY_ESCAPE and not plan.tool_:
			_menu()
	if plan.active:
		plan.input(e)
	elif state == "battle":
		_battle_input(e)
func _battle_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_SPACE:
			_set_speed(speed_before if speed == 0.0 else 0.0)
		elif e.keycode == KEY_BRACKETLEFT or e.keycode == KEY_BRACKETRIGHT:
			_set_speed(SPEEDS[clampi(SPEEDS.find(speed) + (1 if e.keycode == KEY_BRACKETRIGHT else -1), 1, 5)])
		elif e.keycode >= KEY_0 and e.keycode <= KEY_9 and powers_on:
			var n: int = (e.keycode - KEY_0 + 9) % 10
			var s := link.me if link.on else n / 5
			var i := n % 5
			if i < Defs.POWERS.size() and _commands(s) and (n < 5 or not link.on):
				_arm(s, Defs.POWERS.keys()[i])
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed:
		aiming = {}
		watched = null
		rig.follow = null
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and press.distance_to(e.position) < 6.0:
		var h: Variant = map.ray_hit.callv(rig.ray(e.position))
		if h == null:
			return
		if aiming:
			if link.on:
				link.ask(["power", aiming.key, float(h.x), float(h.y)])
			else:
				sim.power(aiming.side, aiming.key, h)
			aiming = {}
			return
		var q := view.piece_at(h, .7)
		if q and q.ref is BattleSim.Unit:
			watched = q.ref
			rig.follow = q.ref
			director = false
			rig.dist = minf(rig.dist, 34.0)
			rig.pitch = 40
			sound.click("clack")
		else:
			watched = null
			rig.follow = null
func _set_quality(l: bool) -> void:
	low = l
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_4X
	air.lens.set_shader_parameter("strength", 0.0 if low else 1.0)
	air.key.shadow_blur = .5 if low else 1.4
	get_viewport().scaling_3d_scale = .75 if low else 1.0
	say("Fast graphics" if low else "Full graphics")
func _menu() -> void:
	if root.has_node("Menu"):
		_resume()
		return
	if state == "title":
		return
	if state == "battle" and speed > 0.0 and not link.on:
		_set_speed(0.0)
	var c := Look.col(8); c.custom_minimum_size.x = 340; var p := Look.panel(c, 22); p.name = "Menu"; p.z_index = 30; var shut := func() -> void: p.queue_free()
	c.add_child(Look.label("Menu" if link.on else "Paused", 34, Look.INK, Look.stencil)); c.add_child(Look.primary("Carry on", _resume)); c.add_child(_volume("Volume", "Master")); c.add_child(_volume("Battle sounds", "Battle")); c.add_child(Look.button("Sound on or off (M)", func() -> void: sound.toggle_mute())); c.add_child(Look.button("Fast or full graphics (G)", func() -> void: _set_quality(not low))); c.add_child(Look.button("Screen shake on or off", func() -> void: view.shake_scale = 0.0 if view.shake_scale > 0 else 1.0; say("Shake on" if view.shake_scale > 0 else "Shake off"))); c.add_child(Look.button("Quit to the main menu", func() -> void: shut.call(); _title()))
	if not Online.web():
		c.add_child(Look.button("Quit game", _quit))
	root.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

func _set_whistle(v: float, i: int) -> void:
	var a := armies[side]
	a.waves[i] = v
	if i == 0 and a.waves[1] < v + 5.0:
		whistles[1].value = v + 5.0
	elif i == 1 and a.waves[0] > v - 5.0:
		whistles[0].value = maxf(2.0, v - 5.0)

func _sell_all() -> void:
	var a := armies[side]
	for k: String in a.reserve.keys():
		_hire(k, -a.reserve[k])

func _toggle_director() -> void:
	director = not director
	cut_t = 0.0
	rig.follow = null
	watched = null
	if not director:
		rig.home()

func _clear_points() -> void:
	plan.snapshot()
	for u in plan.selection:
		u.points = []
	plan.picked.emit()

func _resume() -> void:
	root.get_node("Menu").queue_free()
	if state == "battle" and not link.on:
		_set_speed(speed_before)

func _count_up(v: float, m: Label) -> void:
	if is_instance_valid(m):
		m.text = "$%d" % (roundi(v / 25.0) * 25)
