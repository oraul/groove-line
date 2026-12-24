extends RefCounted
## Sound: every effect has a sample, the elevator music plays all its notes, and the mute choice holds.

const Score := preload("res://src/systems/audio/score.gd")
const CONFIG := "user://audio_test.cfg"
const NAMES := ["place", "build_done", "remove", "tap", "error", "milestone", "alert", "collapse", "arrive", "scan", "ship"]

var fails: int = 0
var a: Node


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	a = Sim.sys("audio")
	if a == null:
		printerr("  FAIL: audio system is not registered")
		return false
	a.config_path = CONFIG
	a.by_tick = true
	Sim.running = false
	a.set_muted(false)
	_effects()
	await _world_sounds(main)
	_music()
	_mute()
	_saving()
	DirAccess.remove_absolute(CONFIG)
	return fails == 0


func _effects() -> void:
	for n in NAMES:
		var s: AudioStream = a.stream_for(n)
		check(s != null and s.get_length() > 0.02, "%s has a sample" % n)
		Sim.step(60)
		var before: int = a.sfx_started
		a.sfx(n)
		check(a.sfx_started == before + 1 and a.last_sfx == n, "%s plays" % n)
		a.sfx(n)
		check(a.sfx_started == before + 1, "%s does not stack" % n)
	Sim.step(60)
	var all: int = a.sfx_started
	for n in NAMES:
		a.sfx(n)
	check(a.sfx_started - all <= a.SFX_VOICES, "a burst of effects is thinned out")
	a.sfx("no_such_sound")
	check(a.stream_for("no_such_sound") == null, "an unknown name is ignored")


func _world_sounds(main: Node) -> void:
	Defs.add_building("t_box", {"name": "Box", "class": "deco", "size": Vector2i(1, 1), "height": "low", "cost": {}, "build_time": 5.0})
	var before: int = a.sfx_started
	main.new_game(1)
	check(a.sfx_started == before, "a new game starts silently")
	Sim.step(60)
	# The camera needs a frame to know what it shows.
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	var spot := Vector2i(-1, -1)
	for r in 12:
		var c: Vector2i = World.start_cell + Vector2i(r - 6, 5)
		if World.can_place("t_box", c)["ok"]:
			spot = c
			break
	var b: Building = World.place("t_box", spot)
	check(b != null and not b.built, "a blueprint stands")
	if b == null:
		return
	check(a.last_sfx == "place", "placing makes a sound")
	Sim.step(5)
	World.building_changed.emit(b)
	check(a.last_sfx == "place", "a change to a blueprint is silent")
	World.finish(b)
	check(a.last_sfx == "build_done", "finishing makes a sound")
	Sim.step(10)
	var n: int = a.sfx_started
	World.building_changed.emit(b)
	check(a.sfx_started == n, "a finished building does not finish again")
	World.remove(b)
	check(a.last_sfx == "remove", "removing makes a sound")
	Sim.step(10)
	World.say("power", "Test.")
	check(a.last_sfx == "alert", "a warning makes a sound")
	Sim.step(10)
	var p := Sim.sys("progress")
	if p != null:
		p.milestone_bought.emit("t_none")
		check(a.last_sfx == "milestone", "a milestone makes a sound")
	Sim.step(20)
	n = a.sfx_started
	var saved: Variant = JSON.parse_string(JSON.stringify(World.save_dict()))
	check(World.load_dict(saved), "the game loads")
	check(a.sfx_started == n, "loading is silent")
	Sim.step(1)


func _music() -> void:
	check(Defs.elevator.size() == 7, "the elevator has seven shipments")
	var last := 0
	for i in 7:
		var notes: Array = Score.build(i, Defs.elevator)
		var beats := 0.0
		for n in Defs.elevator[i]["phrase"]:
			beats += float(n[1])
		check(is_equal_approx(beats, Score.PHRASE), "phrase %d is 16 beats" % i)
		check(notes.size() >= Defs.elevator[i]["phrase"].size(), "phrase %d has all its notes" % i)
		if i < 5:
			check(notes.size() > last, "shipment %d adds to the ones before" % i)
			last = notes.size()
		for n in notes:
			check(ResourceLoader.exists("res://assets/audio/%s.wav" % n["inst"]), "there is a sample for %s" % n["inst"])
			var base := int(Score.INSTRUMENTS[n["inst"]]["base"])
			check(base == 0 or absi(int(n["midi"]) - base) <= 12, "%s stays within an octave of its sample" % n["inst"])
		var before: int = a.notes_started
		a.play_phrase(i)
		Sim.step(30)
		check(a.notes_started > before and a.notes_waiting() > 0, "phrase %d is under way after three seconds" % i)
		Sim.step(230)
		check(a.notes_started - before == notes.size() and a.notes_waiting() == 0, "phrase %d plays its %d notes (%d)" % [i, notes.size(), a.notes_started - before])
	a.play_phrase(99)
	a.play_phrase(-1)
	Sim.step(20)
	check(a.notes_waiting() == 0, "a shipment that does not exist is ignored")


func _mute() -> void:
	a.play_phrase(4)
	Sim.step(20)
	a.set_muted(true)
	var notes: int = a.notes_started
	var effects: int = a.sfx_started
	Sim.step(50)
	a.play_phrase(2)
	a.sfx("tap")
	Sim.step(50)
	check(a.is_muted() and a.notes_started == notes and a.sfx_started == effects and a.notes_waiting() == 0, "nothing plays while muted")
	a.set_muted(false)
	a.play_phrase(2)
	Sim.step(50)
	check(a.notes_started > notes, "music plays again after muting")
	a.stop_music()


func _saving() -> void:
	a.set_muted(true)
	var d: Dictionary = JSON.parse_string(JSON.stringify(a.save_state()))
	a.load_state(d)
	check(a.is_muted(), "the choice survives saving and loading")
	var cfg := ConfigFile.new()
	check(cfg.load(CONFIG) == OK and cfg.get_value("audio", "muted") == true, "the choice is stored on the device")
	# An older save does not undo a choice made since.
	a.set_muted(false)
	a.load_state(d)
	check(not a.is_muted(), "the choice on the device wins over an older save")
	# Without a stored choice the save decides.
	DirAccess.remove_absolute(CONFIG)
	a.load_state(d)
	check(a.is_muted(), "a save brings the choice to a new device")
	# A system made afresh reads the stored choice.
	var again: Node = load("res://src/systems/audio.gd").new()
	again.config_path = CONFIG
	a.add_child(again)
	check(again.is_muted(), "the choice is read at the start")
	again.free()
	a.set_muted(false)
