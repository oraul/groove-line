extends RefCounted
## Sound: every effect has a sample, the elevator music plays all its notes, and the mute choice holds.

const Score := preload("res://src/systems/audio/score.gd")
const CONFIG := "user://audio_test.cfg"
const NAMES := ["place", "build_done", "remove", "tap", "error", "milestone", "alert", "collapse", "arrive", "scan", "ship",
	"launch", "cheer", "storm", "thunder", "meteor", "radio", "discover", "event"]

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
	await _places(main)
	_factory()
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
	# In three loads: a piece of the phrase each for the first two, all of it with the last.
	var whole: Array = Score.build(1, Defs.elevator)
	var first: Array = Score.part_of(1, Defs.elevator, 0, 3)
	var second: Array = Score.part_of(1, Defs.elevator, 1, 3)
	check(first.size() + second.size() == whole.size() and Score.part_of(1, Defs.elevator, 2, 3) == whole, "the loads share the phrase (%d and %d of %d)" % [first.size(), second.size(), whole.size()])
	check(second[0]["t"] < 1.0, "the second load starts its music at once")
	# A small cabin does not cut off music under way.
	a.play_phrase(0)
	Sim.step(10)
	var waiting: int = a.notes_waiting()
	var some: String = Score.Instruments.ids()[0]
	a.play_own(some)
	a.play_first(some)
	check(a.notes_waiting() == waiting + Score.alone(some).size() + Score.flourish(some).size(), "notes of its own wait for their turn")
	Sim.step(260)
	check(a.notes_waiting() == 0, "and all are played")
	check(Score.flourish(some).size() == Score.flourish("nothing").size() + 1 and Score.flourish(some)[-1]["t"] > Score.flourish(some)[-2]["t"], "the tower answers the first of an instrument")
	a.play_phrase(99)
	a.play_phrase(-1)
	Sim.step(20)
	check(a.notes_waiting() == 0, "a shipment that does not exist is ignored")


## The layers follow what is on the screen.
func _places(main: Node) -> void:
	var beds: RefCounted = a.beds
	var view: WorldView = main.view
	for k in beds.LAYERS:
		check(a.sample(beds.LAYERS[k]["sample"]) != null, "layer %s has a sample" % k)
	World.seen.fill(1)
	view.set_zoom(0.8)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	for biome in 5:
		World.biome.fill(biome)
		Sim.step(80)
		for i in beds.BIOME:
			var heard: float = beds.level[beds.BIOME[i]]
			check(heard > 0.9 if i == biome else heard < 0.05, "biome %d: %s at %.2f" % [biome, beds.BIOME[i], heard])
	check(beds.level["wind"] > 0.5, "there is always some wind")
	World.biome.fill(0)
	check(beds.level["hum"] == 0.0 and beds.level["clatter"] == 0.0, "no machines, no hum")
	Defs.add_building("t_loud", {"class": "deco", "size": Vector2i(1, 1), "height": "low", "cost": {}, "build_time": 1.0})
	Defs.add_building("t_belt", {"class": "belt", "size": Vector2i(1, 1), "height": "low", "cost": {}, "build_time": 1.0, "params": {"speed": 1.0}})
	var made: Array = []
	for r in 60:
		var c := World.start_cell + Vector2i(r % 8 - 4, r / 8 + 4)
		if made.size() < 12 and World.can_place("t_loud", c)["ok"]:
			made.append(World.place("t_loud", c, 0, 0, true))
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	for b in made:
		b.data["working"] = true
	Sim.set_speed(1)
	Sim.step(40)
	var hum: float = beds.level["hum"]
	check(hum > 0.7, "working machines hum (%.2f)" % hum)
	view.set_zoom(0.3)
	Sim.step(40)
	check(beds.level["hum"] < hum * 0.6, "less from far above")
	view.set_zoom(0.8)
	var before: int = beds.breaths_started
	Sim.step(100)
	check(beds.breaths_started > before, "the layers go on")
	for b in made:
		World.remove(b)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	Sim.step(40)
	check(beds.level["hum"] == 0.0, "and it falls silent")


## The notes of the machines sit on the beat, in the scale, and there are never too many.
func _factory() -> void:
	var patter: RefCounted = a.patter
	var list: Array = []
	var groups := ["smelter", "constructor", "purifier", "bell_foundry", "drum_workshop", "luthier_bench", "brass_workshop", "electronics_studio"]
	for i in 40:
		var b := Building.new()
		b.id = 100000 + i
		b.def_id = "t_%d" % i
		b.def = {"class": "machine", "machine": groups[i % groups.size()]}
		b.data["prog"] = 0.0
		list.append(b)
	for b in list:
		var sound: Dictionary = patter.sound_of(b)
		check(not sound.is_empty() and a.sample(sound["inst"]) != null, "a %s has a sound" % b.def["machine"])
		for n in sound["notes"]:
			check([0, 2, 4, 7, 9].has(n % 12), "note %d is in the scale" % n)
	patter.clear()
	patter._grid = 0.0
	var dt := 0.01
	var now := 0.0
	var last := -1.0
	var most_in_step := 0
	var start: int = patter.played
	for i in 2000:
		now += dt
		# Every machine finishes something about twice a second, at odd moments.
		for k in list.size():
			var prog: float = list[k].data["prog"] + dt * (1.7 + k * 0.03)
			list[k].data["prog"] = prog if prog < 1.0 else 0.0
		var n: int = patter.played
		patter.advance(dt, list, 1.0)
		if patter.played > n:
			var off := fposmod(now + 0.000001, patter.STEP)
			check(off < dt + 0.0001, "a note starts on the beat (%.3f late)" % off)
			check(last < 0.0 or now - last > patter.STEP - dt * 1.5, "steps are apart")
			most_in_step = maxi(most_in_step, patter.played - n)
			last = now
	var heard: int = patter.played - start
	check(heard > 40 and heard <= int(20.0 * patter.RATE + patter.RUSH) + 1, "%d notes in twenty seconds" % heard)
	check(most_in_step <= patter.TOGETHER, "at most two together")
	start = patter.played
	for i in 200:
		patter.advance(dt, list, 1.0)
	check(patter.played - start <= 3, "machines that stand still are silent")
	a.set_factory_music(false)
	var cfg := ConfigFile.new()
	check(cfg.load(CONFIG) == OK and cfg.get_value("audio", "factory_music") == false and cfg.get_value("audio", "muted") == false, "the choice is stored beside the other")
	a.set_factory_music(true)
	patter.clear()


func _mute() -> void:
	a.play_phrase(4)
	Sim.step(20)
	a.set_muted(true)
	var notes: int = a.notes_started
	var effects: int = a.sfx_started
	Sim.step(50)
	a.play_phrase(2)
	a.sfx("tap")
	var places: int = a.beds.breaths_started + a.beds.specks_started + a.patter.played
	Sim.step(50)
	check(places == a.beds.breaths_started + a.beds.specks_started + a.patter.played, "the place is silent too")
	for k in a.beds.level:
		check(a.beds.level[k] == 0.0, "%s is off" % k)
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
