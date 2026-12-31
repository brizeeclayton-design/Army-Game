class_name Sound
extends Node3D
## Small pool of positional voices, so a barrage doesn't open a hundred players.

var voices: Array[AudioStreamPlayer3D] = []
var next := 0
var last := {}
var streams := {}
var ui: AudioStreamPlayer
var levels := {Master = .8, Battle = .8}
const SAVE := "user://settings.cfg"
const GAP := {"rifle": 60, "mg": 70, "boom": 90, "pop": 80, "clack": 60, "flame": 500, "cannon": 60}

func _ready() -> void:
	_buses()
	for n in ["rifle", "mg", "boom", "pop", "clack", "cannon", "whistle", "flame", "bugle", "coin", "dig", "tick"]:
		streams[n] = load("res://assets/sfx/%s.wav" % n)
		if OS.has_feature("web"): # hand it to the browser now, so the first shot doesn't wait for it
			AudioServer.register_stream_as_sample(streams[n])
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 55
		p.max_distance = 400
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = .7
		p.bus = "Battle"
		add_child(p)
		voices.append(p)
	ui = AudioStreamPlayer.new()
	ui.volume_db = -8
	add_child(ui)
## One bus for battle noise under the master volume, with a limiter so a big fight can't distort.
func _buses() -> void:
	if AudioServer.get_bus_index("Battle") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Battle")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -2.0
		AudioServer.add_bus_effect(0, lim)
	var f := ConfigFile.new()
	f.load(SAVE)
	for k: String in levels:
		set_level(k, clampf(float(f.get_value("sound", k, levels[k])), 0.0, 1.0), false)
func set_level(bus: String, v: float, keep := true) -> void:
	levels[bus] = v
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, .00001))) # squared, so the slider sounds even
	AudioServer.set_bus_mute(i, v <= 0.0)
	if keep:
		var f := ConfigFile.new()
		f.load(SAVE) # the server address is in there too
		for k: String in levels:
			f.set_value("sound", k, levels[k])
		f.save(SAVE)
func toggle_mute() -> bool:
	var off := not AudioServer.is_bus_mute(0)
	if not off and levels.Master <= 0.0:
		set_level("Master", .5)
	AudioServer.set_bus_mute(0, off)
	return off
func play(n: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - last.get(n, -999) < GAP.get(n, 0):
		return
	last[n] = now
	var p := voices[next]
	next = (next + 1) % voices.size()
	p.stream = streams[n]
	p.position = at
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
func click(n := "tick", pitch := 1.0) -> void:
	ui.stream = streams[n]
	ui.pitch_scale = pitch
	ui.play()
## Lets the player hear the level they just picked.
func sample(bus: String) -> void:
	if bus == "Battle":
		play("rifle", Vector3.ZERO)
	else:
		click("coin")
