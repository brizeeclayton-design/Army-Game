extends Node3D
var view: TableView
var rig: CameraRig
var sim: BattleSim
var map: BattleMap
var armies: Array[Army]
var mem := [{}, {}]
var rng := RandomNumberGenerator.new()
func setup(s: int) -> void:
	add_child(Room.new())
	var at := Atmosphere.new()
	add_child(at)
	at.grit = 1.0
	at.grit_goal = 1.0
	rig = CameraRig.new()
	add_child(rig)
	rig.home()
	view = TableView.new()
	view.rig = rig
	add_child(view)
	map = BattleMap.new(s)
	rng.seed = s
	armies = [Army.new(0, 900), Army.new(1, 900)]
	for a in armies:
		a.reserve = Computer.shop(900, rng)
		for k in a.reserve:
			a.money -= Defs.UNITS[k].cost * a.reserve[k]
		map.set_stamps(map.old_stamps)
		Computer.build(map, a, rng)
		Computer.place_troops(map, a, map.old_stamps + a.stamps, rng, true)
		Computer.give_plan(map, a, rng)
	Recon.run(map, armies, s)
	sim = BattleSim.new(map, armies, s)
	view.set_map(map)
	view.start_battle(sim)
	for i in 40:
		view.step(.05)
func advance(dt: float) -> void:
	sim.tick(dt)
	for i in 2:
		Computer.think(sim, i, mem[i], rng)
	view.consume(sim.events)
	sim.events.clear()
	view.step(dt)
