extends RefCounted
## The first of each instrument: told once, counted, kept in the save, and polite with the camera.

var fails: int = 0
var f: Node
var fx: Node
var told: Array = []
var at: Vector2i


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("  FAIL: ", what)


func run(main: Node) -> bool:
	f = Sim.sys("firsts")
	fx = Sim.sys("fx")
	if f == null or fx == null:
		printerr("  FAIL: the firsts or fx system is not registered")
		return false
	Sim.running = false
	fx.config_path = "user://firsts_test.cfg"
	fx.reduce_motion = false
	var audio := Sim.sys("audio")
	audio.config_path = "user://firsts_audio.cfg"
	audio.by_tick = true
	audio.set_muted(false)
	f.first_made.connect(func(id: String, _b: Building) -> void: told.append(id))
	Defs.add_item("t_raw", {"name": "Raw", "shape": "ore", "color": Color.RED})
	Defs.add_item("t_plate", {"name": "Test plate", "shape": "plate", "color": Color.GRAY})
	Defs.add_item("t_kazoo", {"name": "Kazoo", "shape": "instrument", "color": Color.GREEN})
	Defs.add_item("t_gong", {"name": "Gong", "shape": "plate", "color": Color.GOLD})
	Defs.add_item("t_band", {"name": "Band", "shape": "drum_kit", "color": Color.BLUE})
	for e in [["t_plate", "t_mill"], ["t_kazoo", "t_mill"], ["t_band", "t_mill"], ["t_gong", "t_bench"]]:
		Defs.add_recipe(e[0], {"machine": e[1], "in": {"t_raw": 1}, "out": {e[0]: 1}, "time": 1.0})
	Defs.add_building("t_mill", {"class": "machine", "machine": "t_mill", "category": "production"})
	Defs.add_building("t_bench", {"class": "machine", "machine": "t_bench", "category": "instruments"})
	check(["t_kazoo", "t_gong", "t_band"].all(f.is_instrument), "shapes and benches make an instrument, without a list")
	check(not f.is_instrument("t_plate") and not f.is_instrument("t_raw"), "other goods are none")

	_start(main)
	await _frames(main, 3)
	_once(main, audio)
	await _saved(main)
	await _camera(main)
	await _page(main)
	_shipping()
	_older(main)
	fx.forced = false
	for file in ["user://firsts_test.cfg", "user://firsts_audio.cfg"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	return fails == 0


func _start(main: Node) -> void:
	main.new_game(1)
	World.seen.fill(1)
	World.terrain.fill(World.T.GROUND)
	World.decor.clear()
	World.deposits.clear()
	for id in ["t_plate", "t_kazoo", "t_band", "t_gong"]:
		World.unlocked_recipes[id] = true
	at = World.start_cell + Vector2i(6, 6)
	told.clear()


func _frames(main: Node, n: int) -> void:
	for i in n:
		await main.get_tree().process_frame


## A machine on `cell` finishes one `item`.
func _make(item: String, cell: Vector2i) -> void:
	var b := World.object_at(cell)
	if b == null:
		b = World.place("t_bench" if item == "t_gong" else "t_mill", cell, 0, 0, true)
	Sim.step(1)
	Sim.sys("machines").set_recipe(b, item)
	World.insert(b, "t_raw", 1)
	Sim.step(12)


func _lines(text: String) -> int:
	return Sim.sys("events").lines.filter(func(l: Dictionary) -> bool: return String(l["text"]).contains(text)).size()


func _once(main: Node, audio: Node) -> void:
	var crew := Sim.sys("crew")
	var a: Object = crew.astronauts[0]
	a.put_at(World.idx(at + Vector2i(2, 0)))
	fx.forced = true
	Sim.step(1)
	var boosts: int = Sim.sys("finds").mood_boosts.size()
	_make("t_plate", at)
	check(told.is_empty() and _lines("First") == 0 and f.day_of("t_plate") == 0, "a plate is no event")
	main.view.set_focus(Vector2(World.start_cell))
	var notes: int = audio.notes_started
	_make("t_kazoo", at)
	check(told == ["t_kazoo"] and _lines("First kazoo") == 1, "the first kazoo is told")
	check(f.day_of("t_kazoo") == 1 and f.made("t_kazoo") == 1, "with its day")
	check(Sim.sys("finds").mood_boosts.size() > boosts, "somebody near is glad")
	check(fx._stage != null and fx._stage._title.text == "First kazoo" and fx._stage._line.text == "Built by the crew on day 1.", "the banner says so")
	Sim.step(30)
	var place: Vector2 = (Iso.to_screen(Vector2(at)) - Iso.to_screen(main.view.focus)) * main.view.zoom
	check(place.distance_to(Vector2(0, f.BELOW)) < 60.0, "the camera went there, with the machine under the banner: %s" % place)
	check(audio.notes_started == notes + 4, "four notes (%d)" % (audio.notes_started - notes))
	_make("t_kazoo", at)
	Sim.step(100)
	check(told == ["t_kazoo"] and f.made("t_kazoo") == 2 and _lines("First kazoo") == 1, "the second one is only counted")
	_make("t_gong", at + Vector2i(3, 3))
	check(told == ["t_kazoo", "t_gong"], "the next kind is told")


func _saved(main: Node) -> void:
	var text := JSON.stringify(World.save_dict())
	main.new_game(2)
	check(f.day_of("t_kazoo") == 0 and f.made("t_kazoo") == 0, "a new colony starts from nothing")
	check(World.load_dict(JSON.parse_string(text)), "it loads")
	main.view.reload()
	check(f.made("t_kazoo") == 2 and f.day_of("t_kazoo") == 1 and f.day_of("t_gong") == 1, "the record is back")
	told.clear()
	_make("t_kazoo", at)
	check(told.is_empty() and f.made("t_kazoo") == 3, "and nothing is first twice")
	await _frames(main, 1)


func _camera(main: Node) -> void:
	var view: WorldView = main.view
	# A tool in hand.
	_start(main)
	await _frames(main, 2)
	var home := Vector2(World.start_cell) - Vector2(4, 4)
	view.set_focus(home)
	main.hud.start_tool("t_mill")
	check(main.hud.tool != null, "a tool is in hand")
	home = view.focus
	_make("t_kazoo", at)
	Sim.step(40)
	check(told == ["t_kazoo"] and view.focus == home, "the camera stays while a tool is in hand")
	main.hud.end_tool()
	# A show.
	_start(main)
	await _frames(main, 2)
	var e := World.place("elevator", World.start_cell + Vector2i(12, -8), 0, 0, true)
	Sim.step(2)
	fx.ceremony.start(0, e)
	Sim.step(20)
	_make("t_kazoo", at)
	Sim.step(10)
	check(fx.busy() and told == ["t_kazoo"] and f._shows.size() == 1, "it waits for the show")
	check(view.focus.distance_to(e.centre()) < 14.0 and fx._stage._title.text != "First kazoo", "which keeps the camera and the banner")
	fx.ceremony.skip()
	Sim.step(60)
	check(f._shows.is_empty() and fx._stage._title.text == "First kazoo", "and has its turn after it")
	# Less motion.
	_start(main)
	await _frames(main, 2)
	fx.reduce_motion = true
	view.set_focus(home)
	home = view.focus
	_make("t_kazoo", at)
	Sim.step(40)
	check(view.focus == home and fx._stage._title.text == "First kazoo", "no camera move with less motion")
	fx.reduce_motion = false


func _page(main: Node) -> void:
	var layer: Object = main.hud.get_meta("story") if main.hud.has_meta("story") else null
	check(layer != null, "the journal is there")
	if layer == null:
		return
	layer.open_journal("instruments")
	await _frames(main, 2)
	var list: Control = main.hud.sheet._list
	var counts: Dictionary = list.get_meta("counts", {})
	check(counts.keys() == ["t_kazoo"] and counts["t_kazoo"].text == "Made 1", "the page shows what was made")
	_make("t_kazoo", at)
	_make("t_band", at + Vector2i(3, 0))
	main.hud.refresh()
	counts = list.get_meta("counts", {})
	check(counts.size() == 2 and counts["t_kazoo"].text == "Made 2", "and lights up the next kind")
	main.hud.close_sheet()


func _shipping() -> void:
	var before := Defs.elevator
	Defs.elevator = [{"name": "A", "cost": {}, "ship": {"t_kazoo": 4, "t_plate": 9}, "phrase": []}]
	f._on_shipment(0)
	check(f.shipped("t_kazoo") == 4 and f.shipped("t_plate") == 0, "shipped instruments are counted")
	Defs.elevator = [{"name": "A", "cost": {}, "ship": {"t_kazoo": 7}, "cabins": 3, "phrase": []}]
	var progress := Sim.sys("progress")
	progress.cabin_sent.emit(0, 0, 3)
	check(f.shipped("t_kazoo") == 6, "each cabin counts when it goes up")
	progress.cabin_sent.emit(0, 1, 3)
	progress.shipment_sent.emit(0)
	check(f.shipped("t_kazoo") == 11, "and all of them make the shipment (%d)" % f.shipped("t_kazoo"))
	progress.small_sent.emit("bell", 2)
	check(f.shipped("bell") == 2, "small requests count as well")
	Defs.elevator = before


func _older(main: Node) -> void:
	preload("res://tests/play/depot.gd").put()
	World.stock_add("t_gong", 3)
	var d: Dictionary = JSON.parse_string(JSON.stringify(World.save_dict()))
	d["systems"].erase("firsts")
	main.new_game(3)
	check(World.load_dict(d), "a colony from before loads")
	check(f.day_of("t_gong") == f.UNKNOWN and f.made("t_gong") == 3, "what lies in storage was made before")
	told.clear()
	_make("t_gong", at + Vector2i(6, 0))
	check(told.is_empty(), "so it is not celebrated")
