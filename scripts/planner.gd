class_name Planner
extends Node
## Setup phase: placing, digging, building and giving orders for one army.
signal changed
signal picked
signal said(text: String)

const POINT_TOOLS := ["route"]
const ORDER_COLORS := [Color(.92, .92, .86, .5), Color(1.0, .8, .2, .95), Color(.3, .85, .9, .95), Color(.3, .85, .9, .95), Color(.78, .5, 1.0, .95), Color(.4, .95, .55, .95)]
var map: BattleMap
var view: TableView
var rig: CameraRig
var sound: Sound
var army: Army
var active := false
var orders_only := false
var tool_ := ""
var selection: Array[Dictionary] = []
var hand: TableView.Piece = null
var moving: Array = []              ## pieces being dragged: [piece, offset]
var undo: Array[Dictionary] = []
var touched := ""
var touch_t := 0
var mouse := Vector2.ZERO           ## on the ground
var over := false
var down := false
var press_px := Vector2.ZERO
var boxing := false
var last := Vector2.INF
var start := Vector2.INF
var box := Rect2()

func begin(a: Army, only_orders: bool) -> void:
	army = a
	orders_only = only_orders
	active = true
	undo.clear()
	selection.clear()
	down = false
	boxing = false
	moving.clear()
	set_tool("")
	map.set_stamps(map.old_stamps + a.stamps + a.intel.stamps)
	view.show_army(a, true)
	_rings()
func end() -> void:
	set_tool("")
	active = false
	selection.clear()
	view.dots.clear()
	view.terrain.set_shader_parameter("zone", 0.0)
	view.terrain.set_shader_parameter("brush", Vector4.ZERO)

## With sneaking soldiers picked, a click on the table sends them there, and leaves any snipers on Hold where they are. No button needed.
func aiming_sneak() -> bool:
	return active and tool_ == "" and selection.any(func(u: Dictionary) -> bool: return u.order == Defs.Order.SNEAK) and selection.all(func(u: Dictionary) -> bool: return Defs.UNITS[u.type].has("stealth"))

func set_tool(t: String) -> void:
	if hand:
		view.pieces.erase(hand)
		hand = null
	tool_ = t
	start = Vector2.INF
	if t.begins_with("place:"):
		hand = view.add_piece(t.substr(6), army.side, mouse)
		hand.lift_goal = 1.5
		hand.lift = 1.5
	var wide: bool = t in ["wire", "mine", "pit", "tunnel"]
	view.terrain.set_shader_parameter("zone", 0.0 if orders_only or not active else -Defs.dir_of(army.side))
	view.terrain.set_shader_parameter("zone_edge", 1.5 if wide else Defs.ZONE)
	changed.emit()

func snapshot() -> void:
	undo.append({money = army.money, reserve = army.reserve.duplicate(), hq = army.hq, units = army.units.duplicate(true), stamps = army.stamps.duplicate(), wire = army.wire.duplicate(true), bags = army.bags.duplicate(true), traps = army.traps.duplicate(true), tunnels = army.tunnels.duplicate(true), waves = army.waves.duplicate()})
	touched = ""
	if undo.size() > 60:
		undo.pop_front()
## A slider sends many small changes. This keeps one undo step for each drag.
func touch(what: String) -> void:
	var now := Time.get_ticks_msec()
	if touched != what or now - touch_t > 1500:
		snapshot()
	touched = what
	touch_t = now
func step_back() -> void:
	if undo.is_empty():
		return
	var s: Dictionary = undo.pop_back()
	for k: String in s:
		army.set(k, s[k])
	selection.clear()
	if tool_ in POINT_TOOLS or tool_ == "follow": # nobody is picked any more, so there is no one to give points to
		set_tool("")
	refresh()
	sound.click("dig", 1.3)
func refresh() -> void:
	map.set_stamps(map.old_stamps + army.stamps + army.intel.stamps)
	view.show_army(army)
	var t := tool_
	hand = null
	set_tool(t)
	_rings()
	picked.emit()
	changed.emit()

func _pay(c: int) -> bool:
	if army.money < c:
		said.emit("Not enough money. You have $%d left." % army.money)
		return false
	army.money -= c
	return true
func _half(p: Vector2) -> bool:
	return -p.x * Defs.dir_of(army.side) > 1.5
func _piece_of(o: Dictionary) -> TableView.Piece:
	for q in view.pieces:
		if q.plan and is_same(q.plan, o):
			return q
	return null

func can_drop(p: Vector2) -> bool:
	if tool_.begins_with("place:"):
		var t := tool_.substr(6)
		var d := Defs.info(t)
		if t == "hq":
			return army.is_free(map, p, 1.5, "hq") and not map.in_trench(p)
		return army.is_free(map, p, d.r) and not (map.in_trench(p) and (d.r > .8 or Defs.STRUCTS.has(t)))
	match tool_:
		"trench":
			return army.in_zone(p, .3) and map.can_dig(p)
		"wire", "mine", "pit":
			return _half(p) and map.in_bounds(p) and map.is_open(p) and not map.in_trench(p)
		"sandbag":
			return army.in_zone(p) and map.in_bounds(p) and map.is_open(p) and not map.in_trench(p)
		"tunnel":
			if start == Vector2.INF:
				return army.in_zone(p) and map.can_dig(p)
			var l := start.distance_to(p)
			return l > 4.0 and l <= Defs.TUNNEL_MAX and map.can_dig(p) and p.x * Defs.dir_of(army.side) < Defs.ZONE - 1.0
		"route", "barrage":
			return map.in_bounds(p, 1.0)
	return true

func input(e: InputEvent) -> void: ## mouse events that the interface didn't take
	if e is InputEventMouseMotion:
		var h: Variant = map.ray_hit.callv(rig.ray(e.position))
		over = h != null
		if h != null:
			mouse = h
		if down:
			_drag(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var h: Variant = map.ray_hit.callv(rig.ray(e.position))
		if h != null:
			mouse = h
		if e.pressed and h != null:
			down = true
			press_px = e.position
			_press(e)
		elif not e.pressed and down:
			down = false
			_release(e)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed and tool_:
		set_tool("")
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed and selection:
		selection.clear()
		_rings()
		picked.emit()
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_Z and e.is_command_or_control_pressed():
			step_back()
		elif e.keycode == KEY_ESCAPE or e.keycode == KEY_ENTER:
			set_tool("")
		elif e.keycode == KEY_A and e.is_command_or_control_pressed(): select_where(func(_u: Dictionary) -> bool: return true)
		elif e.keycode == KEY_DELETE and not orders_only:
			remove_selected()

func _press(e: InputEventMouseButton) -> void:
	last = Vector2.INF
	if tool_ == "": # pick something up, or start a selection box
		var q := view.piece_at(mouse)
		if q and q.side == army.side:
			if q.plan.has("order"):
				var in_sel := selection.any(func(u: Dictionary) -> bool: return is_same(u, q.plan))
				if e.double_click: select_where(func(u: Dictionary) -> bool: return u.type == q.type)
				elif e.shift_pressed:
					if in_sel: selection = selection.filter(func(u: Dictionary) -> bool: return not is_same(u, q.plan))
					else:
						selection.append(q.plan)
				elif not in_sel:
					selection = [q.plan]
				_rings()
				picked.emit()
				sound.click("clack", 1.1)
			if not orders_only and not e.shift_pressed:
				moving.clear()
				if q.plan.has("order") and selection.size() > 1:
					for u in selection:
						moving.append([_piece_of(u), u.p - mouse])
				else:
					moving.append([q, (army.hq if q.type == "hq" else q.plan.p) - mouse])
		else:
			boxing = true
			box = Rect2(press_px, Vector2.ZERO)
		return
	if tool_ in POINT_TOOLS:
		_add_point(mouse)
		return
	if tool_ == "follow":
		_pick_leader(view.piece_at(mouse))
		return
	if tool_ == "barrage":
		army.barrage = mouse
		sound.click("cannon", 1.4)
		set_tool("")
		return
	if tool_ == "erase":
		snapshot()
		_erase(mouse)
		return
	if tool_.begins_with("place:"):
		_drop()
		return
	if tool_ == "mine" or tool_ == "pit":
		if can_drop(mouse) and army.traps.all(func(k: Dictionary) -> bool: return k.p.distance_to(mouse) > 1.0):
			snapshot()
			if _pay(Defs.WORKS[tool_].cost):
				army.traps.append({type = tool_, p = mouse})
				view.rebuild_props(army)
				sound.click("dig")
				changed.emit()
		else:
			said.emit("That spot is taken, blocked, or past the middle of the field.")
		return
	snapshot()
	if tool_ == "tunnel":
		if can_drop(mouse):
			start = mouse
		else:
			said.emit("Start the tunnel on open ground on your own side.")
			undo.pop_back()
		return
	_stroke()

func _drag(px: Vector2) -> void:
	if boxing:
		box = Rect2(press_px, px - press_px).abs()
		return
	if moving:
		if px.distance_to(press_px) < 6.0 and moving[0][0].lift_goal == 0.0:
			return
		for m: Array in moving:
			m[0].lift_goal = 1.4
			m[0].goal = view.at((mouse + m[1]).clamp(Vector2(-35, -21), Vector2(35, 21)))
		return
	if tool_ == "erase":
		_erase(mouse)
	elif tool_ in ["trench", "wire", "sandbag"]:
		_stroke()

func _stroke() -> void: # lay pieces evenly along the drag
	var gap := .55 if tool_ == "trench" else 1.05
	if last == Vector2.INF:
		last = mouse
		_lay(mouse, PI * .5 if tool_ == "trench" else 0.0)
		return
	while last.distance_to(mouse) >= gap:
		var d := (mouse - last).normalized()
		last += d * gap
		_lay(last, atan2(d.x, d.y))
func _lay(p: Vector2, a: float) -> void:
	if not can_drop(p):
		return
	match tool_:
		"trench":
			if map.sample(map.trench, p) > .9:
				return
			if _pay(1):
				army.stamps.append(p)
				map.stamp(p)
				if Engine.get_frames_drawn() % 3 == 0:
					sound.click("dig", randf_range(.8, 1.2))
			for q in view.pieces:
				q.goal = view.at(Vector2(q.goal.x, q.goal.z))
		"wire", "sandbag":
			var list := army.wire if tool_ == "wire" else army.bags
			for w in list:
				if w.p.distance_to(p) < .8:
					return
			if _pay(Defs.WORKS[tool_].cost):
				list.append({p = p, a = a})
				view.rebuild_props(army)
				sound.click("tick", .7)
	changed.emit()

func _release(e: InputEventMouseButton) -> void:
	if boxing:
		boxing = false
		if box.size.length() < 8.0:
			if aiming_sneak():
				box = Rect2()
				_send_sneaks(mouse, e.shift_pressed)
				return
			selection.clear()
		else:
			if not e.shift_pressed:
				selection.clear()
			for q in view.pieces:
				if q.plan.has("order") and box.has_point(rig.cam.unproject_position(q.p + Vector3(0, .6, 0))) and not selection.any(func(u: Dictionary) -> bool: return is_same(u, q.plan)): selection.append(q.plan)
		box = Rect2()
		_rings()
		picked.emit()
		return
	if moving:
		if moving[0][0].lift_goal > 0.0:
			_land()
			moving.clear()
		else: # only a click, so show their orders
			moving.clear()
			picked.emit()
		return
	if tool_ == "tunnel" and start != Vector2.INF:
		var n := ceili(start.distance_to(mouse) / 2.0) * 3
		if can_drop(mouse) and _pay(n):
			army.tunnels.append({a = start, b = mouse, cost = n})
			view.rebuild_props(army)
			sound.click("dig", .7)
		else:
			said.emit("A tunnel runs from your side into no man's land, up to %d paces." % int(Defs.TUNNEL_MAX))
			undo.pop_back()
		start = Vector2.INF
		changed.emit()

func _land() -> void:
	snapshot()
	var ok := true
	var ids: Array = []
	for m: Array in moving:
		ids.append(m[0].plan)
	var spots: Array[Vector2] = []
	var lifted: Array = []
	var old_units := army.units
	army.units = army.units.filter(func(u: Dictionary) -> bool: return not ids.any(func(o: Dictionary) -> bool: return is_same(o, u)))
	for m: Array in moving:
		var t: String = m[0].type
		var d := Defs.info(t)
		var want: Vector2 = mouse + m[1]
		var flat: bool = d.r > .8 or Defs.STRUCTS.has(t)
		var p := Vector2.INF
		if t == "hq":
			p = want if army.is_free(map, want, 1.5, "hq") and not map.in_trench(want) else Vector2.INF
		else:
			var test := func(q: Vector2) -> bool: return q.distance_to(want) < 2.5 and not (flat and map.in_trench(q)) and spots.all(func(o: Vector2) -> bool: return o.distance_to(q) > d.r * 2.0)
			p = army.find_spot(map, want, d.r, test)
		if p == Vector2.INF:
			ok = false
		spots.append(p)
	army.units = old_units
	for i in moving.size():
		var q: TableView.Piece = moving[i][0]
		if ok:
			if q.type == "hq":
				army.hq = spots[i]
			else:
				q.plan.p = spots[i]
		q.lift_goal = 0.0
		q.goal = view.at(army.hq if q.type == "hq" else q.plan.p)
		q.v.y = -1.0
	if not ok:
		said.emit("They won't fit there. Try open ground on your side.")
		undo.pop_back()
	sound.click("clack", .9)
	changed.emit()

func _drop() -> void:
	var t := tool_.substr(6)
	if not can_drop(mouse):
		said.emit("It can't stand there. Look for open ground on your side." if t in Defs.TROOPS else "Guns and the command post need flat, open ground on your side.")
		return
	snapshot()
	if t == "hq": # there is only ever one, so this moves it
		army.hq = mouse
		for q in view.pieces:
			if q.plan.has("hq"):
				q.goal = view.at(mouse)
				q.p = hand.p
				q.lift = hand.p.y - q.goal.y
				q.v.y = -2.0
		set_tool("")
		sound.click("clack", .9)
		return
	var o := {}
	if t in Defs.TROOPS:
		if army.reserve.get(t, 0) < 1:
			set_tool("")
			return
		army.reserve[t] -= 1
		o = army.add_unit(t, mouse)
	elif _pay(Defs.info(t).cost):
		o = army.add_unit(t, mouse)
	else:
		undo.pop_back()
		return
	var q := view.add_piece(t, army.side, mouse)
	q.p = hand.p
	q.lift = hand.p.y - q.goal.y
	q.plan = o
	q.v.y = -2.0
	_rings()
	changed.emit()
	if t in Defs.TROOPS and army.reserve.get(t, 0) < 1:
		set_tool("")

func _erase(p: Vector2) -> void:
	var q := view.piece_at(p, .1)
	if q and q.side == army.side and q.type != "hq":
		_take(q.plan, q)
		return
	var n := army.stamps.size(); army.stamps = army.stamps.filter(func(s: Vector2) -> bool: return s.distance_to(p) > .8)
	if army.stamps.size() < n:
		army.money += n - army.stamps.size()
		map.set_stamps(map.old_stamps + army.stamps + army.intel.stamps)
		changed.emit()
	for k: Array in [[army.wire, 3], [army.bags, 2], [army.traps, 6]]:
		for i in range(k[0].size() - 1, -1, -1):
			if k[0][i].p.distance_to(p) < .8:
				k[0].remove_at(i)
				army.money += k[1]
				view.rebuild_props(army)
				changed.emit()
	for i in range(army.tunnels.size() - 1, -1, -1):
		if minf(army.tunnels[i].a.distance_to(p), army.tunnels[i].b.distance_to(p)) < 1.0:
			army.money += army.tunnels[i].cost
			army.tunnels.remove_at(i)
			view.rebuild_props(army)
			changed.emit()
func _take(o: Dictionary, q: TableView.Piece) -> void:
	view.pieces.erase(q); selection = selection.filter(func(u: Dictionary) -> bool: return not is_same(u, o))
	if o.type in Defs.TROOPS:
		army.reserve[o.type] = army.reserve.get(o.type, 0) + 1
	else:
		army.money += Defs.info(o.type).cost
	army.units = army.units.filter(func(u: Dictionary) -> bool: return not is_same(u, o)); army.fix_follows(); picked.emit(); changed.emit()
func remove_selected() -> void:
	if selection.is_empty():
		return
	snapshot()
	for u: Dictionary in selection.duplicate():
		_take(u, _piece_of(u))

func select_where(f: Callable) -> void: selection.assign(army.units.filter(func(u: Dictionary) -> bool: return not u.type in Defs.GUNS and f.call(u))); _rings(); picked.emit()
func _pick_leader(q: TableView.Piece) -> void:
	if not q or q.side != army.side or not q.plan.has("order"):
		said.emit("Click one of your soldiers for them to follow.")
		return
	var lead: Dictionary = q.plan
	var who := selection.filter(func(u: Dictionary) -> bool: return not is_same(u, lead) and army.can_follow(u, lead))
	if who.is_empty():
		said.emit("They can't follow that one. Pick a soldier or tank that isn't sneaking, guarding or following them.")
		return
	snapshot()
	for u: Dictionary in who:
		if army.can_follow(u, lead): # checked again, as each one changes who follows whom
			u.order = Defs.Order.FOLLOW
			u.follow = lead.id
			u.points = []
	army.fix_follows()
	sound.click("tick", 1.2)
	_rings()
	set_tool("")
	picked.emit()
func set_gap(v: float) -> void:
	touch("gap")
	for u in selection:
		if u.order == Defs.Order.FOLLOW:
			u.gap = v
func give_order(o: int) -> void:
	if o == Defs.Order.FOLLOW: # needs someone to follow first
		if selection.all(func(u: Dictionary) -> bool: return u.type in Defs.GUNS or u.type == "guard"):
			said.emit("Guns and guards stay where they are.")
			set_tool("")
		else:
			set_tool("" if tool_ == "follow" else "follow")
		picked.emit()
		return
	var skipped := 0
	var n := 0
	var same := true
	snapshot()
	for u in selection:
		if u.type in Defs.GUNS or u.type == "guard" and o != Defs.Order.HOLD or o == Defs.Order.SNEAK and not Defs.UNITS[u.type].has("stealth"):
			skipped += 1
			continue
		if u.order != o or o != Defs.Order.SNEAK and u.points or o == Defs.Order.SNEAK and u.points.is_empty():
			same = false
		if o != Defs.Order.SNEAK:
			u.points = []
		elif u.order != o or u.points.is_empty(): # somewhere to go until the player picks a spot
			u.points = [map.nearest_open(Army.sneak_to(u.p))]
		u.order = o
		n += 1
	army.fix_follows()
	if n == 0 or same: # nothing to undo
		undo.pop_back()
	if skipped:
		said.emit("Only scouts and snipers can sneak." if o == Defs.Order.SNEAK else ("Guards stay at their post." if selection.any(func(u: Dictionary) -> bool: return u.type == "guard") else "Guns follow the barrage plan instead."))
	elif n:
		sound.click("tick", 1.2)
	_rings()
	set_tool("")
	picked.emit()
## Everyone in the selection who can be given a start time. If they are all on Hold, they are the ones meant.
func goers() -> Array[Dictionary]:
	var out := selection.filter(func(u: Dictionary) -> bool: return u.order in Defs.GOING)
	if out.is_empty():
		out = selection.filter(func(u: Dictionary) -> bool: return u.order == Defs.Order.HOLD and not u.type in Defs.GUNS and u.type != "guard")
	return out
func set_wave(w: int) -> void: # 1 or 2: with that whistle. 0: at their own time
	var who := goers()
	if who.is_empty():
		said.emit("Followers go when their leader goes." if selection.any(func(u: Dictionary) -> bool: return u.order == Defs.Order.FOLLOW) else ("Sneaking soldiers set off as soon as the battle starts." if selection.any(func(u: Dictionary) -> bool: return u.order == Defs.Order.SNEAK) else "Guns and guards stay where they are."))
		picked.emit()
		return
	snapshot()
	for u in who:
		if u.order == Defs.Order.HOLD:
			u.order = Defs.Order.ATTACK
		if w == 0 and u.wave > 0:
			u.at = army.waves[u.wave - 1]
		u.wave = w
	sound.click("tick", 1.2)
	army.fix_follows()
	_rings()
	picked.emit()
func set_at(v: float) -> void:
	touch("at")
	for u in goers():
		if u.wave == 0:
			u.at = v
func _add_point(p: Vector2) -> void:
	if not map.in_bounds(p, 1.0):
		return
	var mid := Vector2.ZERO; var who := selection.filter(func(u: Dictionary) -> bool: return u.order == Defs.Order.ATTACK)
	if who.is_empty():
		return
	snapshot()
	for u: Dictionary in who:
		mid += u.p / who.size()
	for u: Dictionary in who:
		u.points.append(map.nearest_open(p + (u.p - mid) * .7))
	sound.click("tick", 1.4)
	picked.emit()

func _send_sneaks(p: Vector2, more: bool) -> void: # more: add another stop after the ones they have
	if not map.in_bounds(p, 1.0):
		said.emit("Click somewhere on the table.")
		return
	snapshot()
	var mid := Vector2.ZERO
	var who := selection.filter(func(u: Dictionary) -> bool: return u.order == Defs.Order.SNEAK)
	for u: Dictionary in who:
		mid += u.p / who.size()
	for u: Dictionary in who:
		var to := map.nearest_open(p + (u.p - mid) * .35)
		u.points = u.points + [to] if more else [to]
	sound.click("tick", 1.4)
	picked.emit()

func _rings() -> void:
	for q in view.pieces:
		if not q.plan.has("order"):
			continue
		var sel := selection.any(func(u: Dictionary) -> bool: return is_same(u, q.plan)); var c: Color = ORDER_COLORS[q.plan.order]
		if q.plan.wave == 2 and q.plan.order in Defs.GOING:
			c = c.lerp(Color(1.0, .35, .1), .6)
		q.ring = Color(c, 1.0) if sel else Color(c, c.a * .55)
		q.dashed = sel
		q.lift_goal = 0.0

func _process(_dt: float) -> void:
	if not active:
		return
	if hand:
		hand.goal = view.at(mouse.clamp(Vector2(-35.5, -21.5), Vector2(35.5, 21.5)))
		hand.hide = not over
	var b := Vector4.ZERO
	var good := can_drop(mouse)
	if tool_ and over:
		b = Vector4(mouse.x, mouse.y, Defs.info(tool_.substr(6)).r * 1.4 if hand else (4.0 if tool_ == "barrage" else .75), 1.0)
	if aiming_sneak() and over and not down and not view.piece_at(mouse):
		b = Vector4(mouse.x, mouse.y, 1.0, 1.0)
	view.terrain.set_shader_parameter("brush", b)
	view.terrain.set_shader_parameter("brush_color", Color(1, .75, .2) if good else Color(1, .15, .08))
	_lines()

func _line(a: Vector2, b: Vector2, c: Color, r := .13, gap := .75) -> void:
	var l := a.distance_to(b)
	var n := int(l / gap)
	var off := fmod(Time.get_ticks_msec() * .0011, 1.0)
	for i in n:
		if view.dots.size() < 950:
			view.dots.append({p = a.lerp(b, (i + off) / maxf(1.0, n)), r = r, col = c, kind = 2.0})
func _lines() -> void:
	view.dots.clear()
	var dir := Defs.dir_of(army.side)
	if tool_ == "tunnel" and start != Vector2.INF:
		_line(start, mouse, Color(1, .8, .4) if can_drop(mouse) else Color(1, .3, .2), .2, .5)
	for q in view.pieces: # what each guard covers
		if q.type == "guard" and q.side == army.side and not q.ghost and not q.hide:
			view.circle(Vector2(q.goal.x, q.goal.z), Defs.UNITS.guard.guard, Color(.45, .85, 1.0, .85))
	for k in army.tunnels:
		_line(k.a, k.b, Color(.95, .75, .4, .7), .12, .8)
	if army.barrage != Vector2.INF and army.has_guns():
		view.dots.append({p = army.barrage, r = 4.0, col = Color(1, .28, .12, .9), kind = 3.0})
		view.dots.append({p = army.barrage, r = .3, col = Color(1, .28, .12, .9), kind = 2.0})
	for u in army.units:
		var sel := selection.any(func(o: Dictionary) -> bool: return is_same(o, u)); var c: Color = ORDER_COLORS[u.order]; c.a = 1.0 if sel else .32; var r := .15 if sel else .09
		var at: Vector2 = u.get("start", u.p)
		if u.points.size() > 0:
			for p: Vector2 in u.points:
				_line(at, p, c, r)
				at = p
			view.dots.append({p = at, r = .9 if sel else .45, col = c, kind = 1.0})
			if u.order == Defs.Order.ATTACK and sel:
				_line(at, at + Vector2(dir * 5.0, 0), c, r)
		elif u.order == Defs.Order.ATTACK and sel:
			_line(at, at + Vector2(dir * 9.0, 0), c, r)
		elif u.order in [Defs.Order.FLANK_LEFT, Defs.Order.FLANK_RIGHT] and sel:
			var z := -17.5 if (u.order == Defs.Order.FLANK_LEFT) == (army.side == 0) else 17.5
			_line(at, Vector2(-dir * 7.0, z), c, r)
			_line(Vector2(-dir * 7.0, z), Vector2(dir * 16.0, z * .92), c, r)
		elif u.order == Defs.Order.FOLLOW:
			var l := army.by_id(u.follow)
			if l:
				_line(at, l.get("start", l.p), c, r, .6)
	for path: Dictionary in army.intel.paths:
		var pts: Array = path.pts
		for i in range(0, pts.size(), 2):
			if view.dots.size() < 1000:
				view.dots.append({p = pts[i], r = .12, col = Color(.78, .5, 1.0, .8) if path.ok else Color(1, .3, .2, .8), kind = 2.0})
