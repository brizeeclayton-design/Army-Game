extends SceneTree
## Headless batch of computer-versus-computer battles:
## godot --headless --path . -s tests/balance.gd -- 20 (add a second number to skip that many)
func _init() -> void:
	var args := OS.get_cmdline_user_args(); var count := int(args[0]) if args else 20; var skip := int(args[1]) if args.size() > 1 else 0
	var wins := {}; var why := {}; var how := {}; var quiet := 0; var kill_by := {}; var night := {}; var lines := []; var worst := 0; var total := 0
	for i in count:
		var t0 := Time.get_ticks_msec(); var map := BattleMap.new((i + skip) * 1013 + 5); var tm := Time.get_ticks_msec() - t0
		var rng := RandomNumberGenerator.new(); rng.seed = i + skip + 99; var cash := rng.randi_range(16, 34) * 25
		var armies: Array[Army] = [Army.new(0, cash), Army.new(1, cash)]
		for a in armies:
			a.reserve = Computer.shop(cash, rng)
			for k in a.reserve: a.money -= Defs.UNITS[k].cost * a.reserve[k]
			map.set_stamps(map.old_stamps); Computer.build(map, a, rng); Computer.place_troops(map, a, map.old_stamps + a.stamps, rng, true); Computer.give_plan(map, a, rng)
			assert(a.money >= 0)
		Recon.run(map, armies, i + skip)
		for a in armies:
			Computer.aim(a, rng)
			for p in a.intel.paths: var k := "dead" if p.dead else ("home" if not p.ok else "through"); night[k] = night.get(k, 0) + 1
		var sim := BattleSim.new(map, armies, i + skip); var n0 := [sim.by_side[0].size(), sim.by_side[1].size()]
		t0 = Time.get_ticks_msec(); var ticks := 0
		while not sim.over:
			var a := Time.get_ticks_usec(); sim.tick(Defs.TICK); worst = maxi(worst, Time.get_ticks_usec() - a); ticks += 1
			for e in sim.events:
				if e.k == "blind": quiet += 1
				if e.k == "die":
					how[e.how] = how.get(e.how, 0) + 1
					if e.src: kill_by[e.src.type] = kill_by.get(e.src.type, 0) + 1
			sim.events.clear()
		var ms := Time.get_ticks_msec() - t0; total += ms
		wins[sim.over.winner] = wins.get(sim.over.winner, 0) + 1; why[sim.over.why] = why.get(sim.over.why, 0) + 1
		lines.append("%s $%d %s->%s,%s score %s t=%d map %dms, %.2f ms/tick" % [map.biome.name, cash, n0, sim.by_side[0].filter(func(u): return u.alive).size(), sim.by_side[1].filter(func(u): return u.alive).size(), sim.over.score, sim.t, tm, float(ms) / ticks])
	print("wins ", wins, "\nwhy ", why, "\nhow ", how, "\nkills by ", kill_by, "\nnight ", night, "\narmies whose guns lost every spotter ", quiet, "\nworst tick us ", worst)
	print("\n".join(lines)); quit()
